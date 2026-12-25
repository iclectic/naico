import 'dart:math';

import 'speed_config.dart';

/// Rounds to the nearest microsecond, so repeated steps do not drift.
double _tidy(double ms) => (ms * 1000).round() / 1000;

/// Slack for comparing display times that went through arithmetic.
const _epsilonMs = 1e-6;

/// Everything needed to carry a staircase on later: within a session after
/// an interruption, or into the next session.
///
/// Serialises to JSON; store [toJson] and rebuild with
/// [SpeedStaircaseState.fromJson]. States saved by older versions, which
/// counted display time in 60 Hz frames, still load.
class SpeedStaircaseState {
  /// Creates a state. [reversals] is copied and cannot be changed
  /// afterwards. Use [SpeedStaircaseState.initial] for someone with no
  /// history.
  SpeedStaircaseState({
    required this.stage,
    required this.displayMs,
    this.correctRun = 0,
    this.lastDirection = 0,
    List<double> reversals = const [],
    this.advanceReversals = 0,
    this.ceilingErrors = 0,
    this.trialCount = 0,
  }) : reversals = List.unmodifiable(reversals);

  /// The starting state for someone with no history.
  factory SpeedStaircaseState.initial([
    SpeedConfig config = const SpeedConfig(),
  ]) => SpeedStaircaseState(stage: 1, displayMs: config.startMs);

  /// Current stage, from 1.
  final int stage;

  /// Display time, in milliseconds, for the next trial.
  final double displayMs;

  /// Correct answers in a row since the last step.
  final int correctRun;

  /// Direction of the last step: -1 shorter, 1 longer, 0 none yet.
  final int lastDirection;

  /// Display time, in milliseconds, at each reversal in the current stage,
  /// oldest first.
  final List<double> reversals;

  /// Reversals at or below [SpeedConfig.advanceAtOrBelowMs] in the current
  /// stage.
  final int advanceReversals;

  /// Wrong answers in a row at the ceiling.
  final int ceilingErrors;

  /// Valid trials recorded so far, across all stages and sessions.
  final int trialCount;

  /// Mean display time, in milliseconds, at the last
  /// [SpeedConfig.thresholdReversals] reversals of the current stage. Null
  /// before the first reversal.
  double? thresholdEstimate(SpeedConfig config) {
    if (reversals.isEmpty) return null;
    final last = reversals.skip(
      max(0, reversals.length - config.thresholdReversals),
    );
    return last.reduce((a, b) => a + b) / last.length;
  }

  /// The state to start the next session from: same stage, display time a
  /// little above the last threshold estimate (or the last display time,
  /// with no estimate yet), and a fresh set of reversals.
  SpeedStaircaseState forNextSession([
    SpeedConfig config = const SpeedConfig(),
  ]) {
    final base = thresholdEstimate(config) ?? displayMs;
    return SpeedStaircaseState(
      stage: stage.clamp(1, config.stageCount),
      displayMs: _tidy(
        (base + config.resumeMarginMs).clamp(config.minMs, config.maxMs),
      ),
      trialCount: trialCount,
    );
  }

  /// The state as a JSON-encodable map, with times in milliseconds.
  Map<String, Object?> toJson() => {
    'stage': stage,
    'displayMs': displayMs,
    'correctRun': correctRun,
    'lastDirection': lastDirection,
    'reversalsMs': reversals,
    'advanceReversals': advanceReversals,
    'ceilingErrors': ceilingErrors,
    'trialCount': trialCount,
  };

  /// Reads a state saved with [toJson], or by an older version that saved
  /// `displayFrames` and `reversals` in 60 Hz frames.
  factory SpeedStaircaseState.fromJson(Map<String, Object?> json) {
    double frames(Object? f) => _tidy((f! as num) * msPer60HzFrame);
    final ms = json['displayMs'] as num?;
    final reversalsMs = json['reversalsMs'] as List<Object?>?;
    final oldReversals = json['reversals'] as List<Object?>?;
    return SpeedStaircaseState(
      stage: json['stage']! as int,
      displayMs: ms?.toDouble() ?? frames(json['displayFrames']),
      correctRun: json['correctRun'] as int? ?? 0,
      lastDirection: json['lastDirection'] as int? ?? 0,
      reversals: [
        if (reversalsMs != null)
          for (final r in reversalsMs) (r! as num).toDouble()
        else if (oldReversals != null)
          for (final r in oldReversals) frames(r),
      ],
      advanceReversals: json['advanceReversals'] as int? ?? 0,
      ceilingErrors: json['ceilingErrors'] as int? ?? 0,
      trialCount: json['trialCount'] as int? ?? 0,
    );
  }
}

/// What changed after one answer.
enum SpeedStaircaseChange {
  /// Nothing changed yet: a correct answer that did not complete a run.
  none,

  /// A step towards a shorter display time. At the floor the time stays
  /// at [SpeedConfig.minMs].
  shorter,

  /// A step towards a longer display time. At the ceiling the time stays
  /// at [SpeedConfig.maxMs].
  longer,

  /// Moved on to the next stage, which starts at [SpeedConfig.startMs].
  stageUp,

  /// Moved back one stage, which starts at [SpeedConfig.startMs].
  stageDown,
}

/// Adaptive "3-down 1-up" staircase on display time, with stages.
///
/// Pure Dart: no Flutter, no clock. Feed it one result per valid trial with
/// [record]; read [displayMs] and [stage] for the next trial. Display time
/// is in milliseconds; the task turns it into whole frames of the screen it
/// runs on. See [SpeedConfig] for the rules and their defaults.
class SpeedStaircase {
  /// Creates a staircase, carrying on from [state] if given or else
  /// starting from [SpeedStaircaseState.initial].
  ///
  /// Throws an [ArgumentError] if [config] is invalid (see
  /// [SpeedConfig.validate]). The stage and display time in [state] are
  /// kept within the ranges [config] allows.
  SpeedStaircase({
    this.config = const SpeedConfig(),
    SpeedStaircaseState? state,
  }) {
    config.validate();
    final s = state ?? SpeedStaircaseState.initial(config);
    _stage = s.stage.clamp(1, config.stageCount);
    _ms = s.displayMs.clamp(config.minMs, config.maxMs);
    _correctRun = s.correctRun;
    _lastDirection = s.lastDirection.sign;
    _reversals.addAll(s.reversals);
    _advanceReversals = s.advanceReversals;
    _ceilingErrors = s.ceilingErrors;
    _trialCount = s.trialCount;
  }

  /// The rules this staircase follows.
  final SpeedConfig config;

  late int _stage;
  late double _ms;
  late int _correctRun;
  late int _lastDirection;
  final _reversals = <double>[];
  late int _advanceReversals;
  late int _ceilingErrors;
  late int _trialCount;

  /// Current stage, from 1 to [SpeedConfig.stageCount].
  int get stage => _stage;

  /// The settings for the current [stage].
  SpeedStage get stageConfig => config.stages[_stage - 1];

  /// Display time, in milliseconds, for the next trial.
  double get displayMs => _ms;

  /// Display time, in milliseconds, at each reversal in the current stage,
  /// oldest first. The list cannot be changed.
  List<double> get reversals => List.unmodifiable(_reversals);

  /// Valid trials recorded so far, across all stages and sessions.
  int get trialCount => _trialCount;

  /// See [SpeedStaircaseState.thresholdEstimate]; in milliseconds.
  double? get thresholdEstimate => state.thresholdEstimate(config);

  double get _step => _reversals.length < config.largeStepReversals
      ? config.initialStepMs
      : config.stepMs;

  bool get _readyToAdvance =>
      _advanceReversals >= config.reversalsToAdvance &&
      _stage < config.stageCount;

  /// A snapshot of the staircase, for saving or for carrying on later.
  SpeedStaircaseState get state => SpeedStaircaseState(
    stage: _stage,
    displayMs: _ms,
    correctRun: _correctRun,
    lastDirection: _lastDirection,
    reversals: _reversals,
    advanceReversals: _advanceReversals,
    ceilingErrors: _ceilingErrors,
    trialCount: _trialCount,
  );

  /// Records one valid trial and updates the display time (and maybe the
  /// stage) for the next one. Do not call this for trials discarded
  /// because of dropped frames or an interruption.
  ///
  /// The stage only ever moves on after a correct answer, so nobody is sent
  /// to a harder stage straight after a mistake.
  SpeedStaircaseChange record({required bool correct}) {
    _trialCount++;
    if (correct) {
      _ceilingErrors = 0;
      _correctRun++;
      var change = SpeedStaircaseChange.none;
      if (_correctRun >= config.correctToStepDown) {
        _correctRun = 0;
        _move(-1);
        change = SpeedStaircaseChange.shorter;
      }
      if (_readyToAdvance) {
        _changeStage(_stage + 1);
        return SpeedStaircaseChange.stageUp;
      }
      return change;
    }
    _correctRun = 0;
    _ceilingErrors = _ms >= config.maxMs - _epsilonMs ? _ceilingErrors + 1 : 0;
    _move(1);
    if (_ceilingErrors >= config.errorsAtCeilingToStepBack && _stage > 1) {
      _changeStage(_stage - 1);
      return SpeedStaircaseChange.stageDown;
    }
    return SpeedStaircaseChange.longer;
  }

  void _move(int direction) {
    if (_lastDirection != 0 && direction != _lastDirection) {
      _reversals.add(_ms);
      if (_ms <= config.advanceAtOrBelowMs + _epsilonMs) _advanceReversals++;
    }
    _lastDirection = direction;
    _ms = _tidy((_ms + direction * _step).clamp(config.minMs, config.maxMs));
  }

  void _changeStage(int stage) {
    _stage = stage;
    _ms = config.startMs;
    _correctRun = 0;
    _lastDirection = 0;
    _reversals.clear();
    _advanceReversals = 0;
    _ceilingErrors = 0;
  }
}

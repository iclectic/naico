import 'dart:math';

import 'speed_config.dart';

/// Everything needed to carry a staircase on later: within a session after
/// an interruption, or into the next session.
///
/// Serialises to JSON; store [toJson] and rebuild with
/// [SpeedStaircaseState.fromJson].
class SpeedStaircaseState {
  SpeedStaircaseState({
    required this.stage,
    required this.displayFrames,
    this.correctRun = 0,
    this.lastDirection = 0,
    List<int> reversals = const [],
    this.advanceReversals = 0,
    this.ceilingErrors = 0,
    this.trialCount = 0,
  }) : reversals = List.unmodifiable(reversals);

  /// The starting state for someone with no history.
  factory SpeedStaircaseState.initial([
    SpeedConfig config = const SpeedConfig(),
  ]) => SpeedStaircaseState(stage: 1, displayFrames: config.startFrames);

  /// Current stage, from 1.
  final int stage;

  /// Display time, in frames, for the next trial.
  final int displayFrames;

  /// Correct answers in a row since the last step.
  final int correctRun;

  /// Direction of the last step: -1 shorter, 1 longer, 0 none yet.
  final int lastDirection;

  /// Display time at each reversal in the current stage, oldest first.
  final List<int> reversals;

  /// Reversals at or below [SpeedConfig.advanceAtOrBelowFrames] in the
  /// current stage.
  final int advanceReversals;

  /// Wrong answers in a row at the ceiling.
  final int ceilingErrors;

  /// Valid trials recorded so far, across all stages and sessions.
  final int trialCount;

  /// Mean display time, in frames, at the last [SpeedConfig.thresholdReversals]
  /// reversals of the current stage. Null before the first reversal.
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
    final base = thresholdEstimate(config)?.round() ?? displayFrames;
    return SpeedStaircaseState(
      stage: stage.clamp(1, config.stageCount),
      displayFrames: (base + config.resumeMarginFrames).clamp(
        config.minFrames,
        config.maxFrames,
      ),
      trialCount: trialCount,
    );
  }

  Map<String, Object?> toJson() => {
    'stage': stage,
    'displayFrames': displayFrames,
    'correctRun': correctRun,
    'lastDirection': lastDirection,
    'reversals': reversals,
    'advanceReversals': advanceReversals,
    'ceilingErrors': ceilingErrors,
    'trialCount': trialCount,
  };

  factory SpeedStaircaseState.fromJson(Map<String, Object?> json) =>
      SpeedStaircaseState(
        stage: json['stage']! as int,
        displayFrames: json['displayFrames']! as int,
        correctRun: json['correctRun'] as int? ?? 0,
        lastDirection: json['lastDirection'] as int? ?? 0,
        reversals: [
          for (final r in json['reversals'] as List<Object?>? ?? const [])
            r! as int,
        ],
        advanceReversals: json['advanceReversals'] as int? ?? 0,
        ceilingErrors: json['ceilingErrors'] as int? ?? 0,
        trialCount: json['trialCount'] as int? ?? 0,
      );
}

/// What changed after one answer.
enum SpeedStaircaseChange { none, shorter, longer, stageUp, stageDown }

/// Adaptive "3-down 1-up" staircase on display time, with stages.
///
/// Pure Dart: no Flutter, no clock. Feed it one result per valid trial with
/// [record]; read [displayFrames] and [stage] for the next trial. See
/// [SpeedConfig] for the rules and their defaults.
class SpeedStaircase {
  SpeedStaircase({
    this.config = const SpeedConfig(),
    SpeedStaircaseState? state,
  }) {
    config.validate();
    final s = state ?? SpeedStaircaseState.initial(config);
    _stage = s.stage.clamp(1, config.stageCount);
    _frames = s.displayFrames.clamp(config.minFrames, config.maxFrames);
    _correctRun = s.correctRun;
    _lastDirection = s.lastDirection.sign;
    _reversals.addAll(s.reversals);
    _advanceReversals = s.advanceReversals;
    _ceilingErrors = s.ceilingErrors;
    _trialCount = s.trialCount;
  }

  final SpeedConfig config;

  late int _stage;
  late int _frames;
  late int _correctRun;
  late int _lastDirection;
  final _reversals = <int>[];
  late int _advanceReversals;
  late int _ceilingErrors;
  late int _trialCount;

  int get stage => _stage;
  SpeedStage get stageConfig => config.stages[_stage - 1];
  int get displayFrames => _frames;
  List<int> get reversals => List.unmodifiable(_reversals);
  int get trialCount => _trialCount;

  double? get thresholdEstimate => state.thresholdEstimate(config);

  int get _step => _reversals.length < config.largeStepReversals
      ? config.initialStepFrames
      : config.stepFrames;

  SpeedStaircaseState get state => SpeedStaircaseState(
    stage: _stage,
    displayFrames: _frames,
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
  SpeedStaircaseChange record({required bool correct}) {
    _trialCount++;
    if (correct) {
      _ceilingErrors = 0;
      _correctRun++;
      if (_correctRun < config.correctToStepDown) {
        return SpeedStaircaseChange.none;
      }
      _correctRun = 0;
      _move(-1);
      if (_advanceReversals >= config.reversalsToAdvance &&
          _stage < config.stageCount) {
        _changeStage(_stage + 1);
        return SpeedStaircaseChange.stageUp;
      }
      return SpeedStaircaseChange.shorter;
    }
    _correctRun = 0;
    _ceilingErrors = _frames >= config.maxFrames ? _ceilingErrors + 1 : 0;
    _move(1);
    if (_ceilingErrors >= config.errorsAtCeilingToStepBack && _stage > 1) {
      _changeStage(_stage - 1);
      return SpeedStaircaseChange.stageDown;
    }
    if (_advanceReversals >= config.reversalsToAdvance &&
        _stage < config.stageCount) {
      _changeStage(_stage + 1);
      return SpeedStaircaseChange.stageUp;
    }
    return SpeedStaircaseChange.longer;
  }

  void _move(int direction) {
    if (_lastDirection != 0 && direction != _lastDirection) {
      _reversals.add(_frames);
      if (_frames <= config.advanceAtOrBelowFrames) _advanceReversals++;
    }
    _lastDirection = direction;
    _frames = (_frames + direction * _step).clamp(
      config.minFrames,
      config.maxFrames,
    );
  }

  void _changeStage(int stage) {
    _stage = stage;
    _frames = config.startFrames;
    _correctRun = 0;
    _lastDirection = 0;
    _reversals.clear();
    _advanceReversals = 0;
    _ceilingErrors = 0;
  }
}

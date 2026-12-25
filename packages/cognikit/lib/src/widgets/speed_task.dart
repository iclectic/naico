import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../speed/speed_config.dart';
import '../speed/speed_trial.dart';
import '../speed/staircase.dart';
import 'fit_or_scroll.dart';
import 'task_intro.dart';
import 'trial_interruption.dart';

/// Timing details of the latest presentation, for a developer screen.
class SpeedTaskDebug {
  /// Creates a report. Made by [SpeedTask] for its [SpeedTask.onDebug]
  /// callback.
  const SpeedTaskDebug({
    required this.stage,
    required this.displayMs,
    required this.displayFrames,
    required this.measuredFrames,
    required this.measuredDuration,
    required this.droppedFrames,
    required this.frameInterval,
    required this.thresholdEstimate,
    required this.validTrials,
    required this.repeatedTrials,
    this.lateRaster = false,
  });

  /// Stage of the presentation, from 1.
  final int stage;

  /// How long, in milliseconds, the pictures were meant to be shown for.
  final double displayMs;

  /// Whole frames that time came to at [frameInterval].
  final int displayFrames;

  /// Frames they were shown for, estimated from frame timestamps.
  final int measuredFrames;

  /// Time from the first picture frame to the first mask frame.
  final Duration measuredDuration;

  /// Whether a frame took too long, so the presentation will be repeated.
  final bool droppedFrames;

  /// Whether the platform reported a picture frame drawn late. Frame
  /// timings arrive in batches, so this may only become known after the
  /// debug report for a presentation; see [SpeedTask].
  final bool lateRaster;

  /// The frame interval measured on the device before the presentation.
  final Duration frameInterval;

  /// Current staircase threshold estimate, in milliseconds, if there is
  /// one.
  final double? thresholdEstimate;

  /// Scored trials so far this session.
  final int validTrials;

  /// Presentations repeated so far this session because of dropped frames.
  final int repeatedTrials;

  @override
  String toString() =>
      'stage $stage, ${displayMs.toStringAsFixed(1)} ms = $displayFrames '
      'frames (measured $measuredFrames, '
      '${(measuredDuration.inMicroseconds / 1000).toStringAsFixed(1)} ms), '
      'dropped $droppedFrames, interval '
      '${(frameInterval.inMicroseconds / 1000).toStringAsFixed(2)} ms, '
      'threshold ${thresholdEstimate?.toStringAsFixed(1) ?? '-'} ms';
}

/// Where [SpeedTask] learns which frame is being drawn and how long frames
/// took to reach the screen.
///
/// The default, [PlatformSpeedFrameTimings], uses the engine's frame
/// numbers and [SchedulerBinding.addTimingsCallback]. Tests pass a fake.
abstract class SpeedFrameTimings {
  /// Allows subclasses to have const constructors.
  const SpeedFrameTimings();

  /// The number of the frame being drawn, matching [FrameTiming.frameNumber],
  /// or null if unknown. Read after the frame's build (in a post-frame
  /// callback).
  int? get currentFrameNumber;

  /// Starts calling [callback] with batches of [FrameTiming]s as they
  /// arrive.
  void addListener(TimingsCallback callback);

  /// Stops calling a [callback] added with [addListener].
  void removeListener(TimingsCallback callback);
}

/// Frame numbers and timings from the Flutter engine.
class PlatformSpeedFrameTimings extends SpeedFrameTimings {
  /// Creates the engine-backed source. It holds no state.
  const PlatformSpeedFrameTimings();

  @override
  int? get currentFrameNumber {
    final n =
        SchedulerBinding.instance.platformDispatcher.frameData.frameNumber;
    return n >= 0 ? n : null;
  }

  @override
  void addListener(TimingsCallback callback) =>
      SchedulerBinding.instance.addTimingsCallback(callback);

  @override
  void removeListener(TimingsCallback callback) =>
      SchedulerBinding.instance.removeTimingsCallback(callback);
}

/// Speed and divided-attention practice.
///
/// A picture is shown briefly in the middle of the screen (and, from stage
/// 2, a dot somewhere around a ring), then covered by a mask. The person
/// then says, with no time limit, which picture was in the middle and where
/// the dot was. The display time adapts with a [SpeedStaircase] so that
/// about four answers in five are right.
///
/// Timing works like this:
///
/// * While the person looks at the focus cross, a [Ticker] runs and the
///   time between frames is measured; the median of the latest gaps is the
///   frame interval for the next presentation. The screen's reported
///   refresh rate is only a fallback, because phones often run slower (in
///   low power mode, when warm) or faster than they report.
/// * The display time, set in milliseconds, becomes the nearest whole
///   number of those frames (at least one), and the picture is counted on
///   and off by frames.
/// * If a frame arrives late while the picture is showing, the presentation
///   was longer than intended: it is shown again and not scored.
/// * Where the platform reports [FrameTiming]s, a picture frame that
///   finished drawing more than [SpeedConfig.lateRasterFactor] frame
///   intervals after its vsync also counts as late. Timings arrive in
///   batches, so this is checked when the mask ends and again when the
///   answer is given; the untimed questions never wait for it. Timings that
///   have not arrived by the answer are not checked.
///
/// These checks are done in the app; nothing can confirm when light
/// actually left the screen, so the timing is frame-counted, not exact.
///
/// Leaving the app during a trial discards that trial. If no trial could be
/// scored (frames kept dropping), [onEndedEarly] is called instead of
/// [onComplete].
class SpeedTask extends StatefulWidget {
  /// Creates the task. [trialCount] must be at least 1.
  const SpeedTask({
    super.key,
    required this.onComplete,
    this.onEndedEarly,
    this.trialCount = 20,
    this.config = const SpeedConfig(),
    this.initialState,
    this.onStaircaseChanged,
    this.random,
    this.reduceMotion = false,
    this.focusDelay = const Duration(milliseconds: 500),
    this.feedbackDuration = const Duration(milliseconds: 900),
    this.frameInterval,
    this.frameTimings = const PlatformSpeedFrameTimings(),
    this.maxRepeats = 10,
    this.onDebug,
    this.introNote,
  }) : assert(trialCount > 0, 'trialCount must be at least 1');

  /// The task id its sessions are saved under.
  static const taskId = 'speed';

  /// Shown when the session ends without a single scored trial.
  static const endedEarlyMessage =
      'The screen was too busy to time the pictures properly, so nothing '
      'was saved. Please try again later.';

  /// Called once with the scored trials, if there is at least one. Each
  /// trial's condition is `stage_<n>`; its [Trial.data] holds the
  /// [SpeedTrial] details.
  final ValueChanged<TaskSession> onComplete;

  /// An extra paragraph for the start screen, such as a note about the
  /// device.
  final String? introNote;

  /// Called instead of [onComplete] when the session ends with no scored
  /// trials, because presentations kept being repeated. Nothing should be
  /// saved. Without it, the task shows [endedEarlyMessage] itself.
  final VoidCallback? onEndedEarly;

  /// Scored trials per session. Repeated presentations do not count.
  final int trialCount;

  /// The timing and staircase settings. The staircase throws an
  /// [ArgumentError] if they are invalid; see [SpeedConfig.validate].
  final SpeedConfig config;

  /// Where the staircase starts. Pass a saved state's
  /// [SpeedStaircaseState.forNextSession] to start a new session near the
  /// last threshold, or null for a first session.
  final SpeedStaircaseState? initialState;

  /// Called with the staircase state after every scored trial. Save it to
  /// carry the level on.
  final ValueChanged<SpeedStaircaseState>? onStaircaseChanged;

  /// The source of randomness for the pictures and dot positions; a new
  /// [Random] if null.
  final Random? random;

  /// A gentler presentation with no flash: the field keeps one calm colour
  /// throughout, the picture fades in over its first frames and fades out
  /// under a plain card instead of the patterned mask. The fades make the
  /// display time a little less exact.
  final bool reduceMotion;

  /// How long the focus cross is shown, after it is tapped, before the
  /// pictures appear. The frame interval is measured during this time, so
  /// keep it to a few hundred milliseconds.
  final Duration focusDelay;

  /// How long feedback is shown after each answer.
  final Duration feedbackDuration;

  /// Fixed time between frames, instead of measuring it. For tests.
  final Duration? frameInterval;

  /// Source of frame numbers and timings, for the late-drawing check.
  final SpeedFrameTimings frameTimings;

  /// Presentations that may be repeated because of dropped frames before
  /// the session ends early with the trials scored so far.
  final int maxRepeats;

  /// Called after every presentation with its timing, for a developer
  /// screen.
  final ValueChanged<SpeedTaskDebug>? onDebug;

  @override
  State<SpeedTask> createState() => _SpeedTaskState();
}

enum _Phase {
  intro,
  ready,
  focusing,
  stimulus,
  mask,
  repeat,
  pictureQuestion,
  positionQuestion,
  feedback,
  paused,
  ended,
}

/// Frame gaps kept for measuring the frame interval.
const _maxGapSamples = 30;

/// Fewer gaps than this and the reported refresh rate is used instead.
const _minGapSamples = 8;

/// Longest fade-in of the picture with reduce motion on.
const _fadeInMs = 50.0;

/// Fade-out of the picture under the card with reduce motion on.
const _fadeOutMs = 100.0;

class _SpeedTaskState extends State<SpeedTask>
    with
        WidgetsBindingObserver,
        TrialInterruption<SpeedTask>,
        SingleTickerProviderStateMixin<SpeedTask> {
  late final Random _random = widget.random ?? Random();
  late final SpeedStaircase _staircase = SpeedStaircase(
    config: widget.config,
    state: widget.initialState,
  );
  late final Ticker _ticker = createTicker(_onTick);
  late final SpeedFrameTimings _frameTimings = widget.frameTimings;
  final _scored = <SpeedTrial>[];

  /// Recent gaps between frames, in microseconds, newest last.
  final _gaps = ListQueue<int>();

  /// Tick times from the first picture frame to the first mask frame.
  final _stimulusTicks = <Duration>[];

  /// Frame numbers that showed the pictures, and the first mask frame.
  final _watchedFrames = <int>{};
  final _timings = <int, FrameTiming>{};

  late DateTime _startedAt;
  Duration _interval = const Duration(microseconds: 16667);
  Duration? _lastTick;
  SpeedTrial? _current;
  _Phase _phase = _Phase.intro;
  String _message = '';
  Timer? _timer;
  int _phaseFrame = 0;
  int _maskFrames = 1;
  int _repeats = 0;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _frameTimings.addListener(_onTimings);
  }

  @override
  bool get trialsRunning =>
      _phase != _Phase.intro && _phase != _Phase.ended && !_completed;

  @override
  void interruptTrial() {
    // The unfinished trial is dropped: neither scored nor fed to the
    // staircase. The pictures will have faded from memory by the return.
    _timer?.cancel();
    _ticker.stop();
    setState(() {
      _current = null;
      _phase = _Phase.paused;
      _message = 'Paused';
    });
  }

  @override
  void resumeTrial() => _next();

  void _start() {
    _startedAt = DateTime.now();
    _next();
  }

  /// The time between frames for the next presentation: measured, or the
  /// reported refresh rate if there are too few measurements.
  Duration _frameInterval() {
    if (widget.frameInterval case final interval?) return interval;
    if (_gaps.length >= _minGapSamples) {
      final sorted = _gaps.toList()..sort();
      final mid = sorted.length ~/ 2;
      final median = sorted.length.isOdd
          ? sorted[mid]
          : (sorted[mid - 1] + sorted[mid]) ~/ 2;
      return Duration(microseconds: median);
    }
    final rate = View.maybeOf(context)?.display.refreshRate ?? 0;
    final hz = rate > 1 ? rate : 60.0;
    return Duration(microseconds: (1e6 / hz).round());
  }

  void _next() {
    if (_scored.length >= widget.trialCount) {
      _finish();
      return;
    }
    setState(() {
      _current = SpeedTrial.generate(
        stage: _staircase.stage,
        stageConfig: _staircase.stageConfig,
        displayMs: _staircase.displayMs,
        random: _random,
      );
      _phase = _Phase.ready;
    });
  }

  void _onFocusTap() {
    if (_phase != _Phase.ready) return;
    setState(() => _phase = _Phase.focusing);
    // Frames run from now, so the gaps between them can be measured while
    // the person looks at the cross.
    _lastTick = null;
    _ticker
      ..stop()
      ..start();
  }

  void _onTick(Duration elapsed) {
    final trial = _current;
    if (trial == null) {
      _ticker.stop();
      return;
    }
    if (_lastTick case final last?) {
      _gaps.add((elapsed - last).inMicroseconds);
      while (_gaps.length > _maxGapSamples) {
        _gaps.removeFirst();
      }
    }
    _lastTick = elapsed;
    switch (_phase) {
      case _Phase.focusing:
        if (elapsed >= widget.focusDelay) _present(trial, elapsed);
      case _Phase.stimulus:
        final before = _pictureOpacity;
        _phaseFrame++;
        _stimulusTicks.add(elapsed);
        _watchThisFrame();
        if (_phaseFrame >= trial.displayFrames!) {
          _showMask(trial);
        } else if (_pictureOpacity != before) {
          // Next step of the fade-in. Once it is done, nothing on screen
          // changes until the mask, so nothing is rebuilt.
          setState(() {});
        }
      case _Phase.mask:
        final before = _cardOpacity;
        _phaseFrame++;
        if (_phaseFrame >= _maskFrames) {
          _ticker.stop();
          if (trial.droppedFrames || _drawnLate(trial)) {
            _repeatPresentation(trial);
          } else {
            setState(() => _phase = _Phase.pictureQuestion);
          }
        } else if (widget.reduceMotion && _cardOpacity != before) {
          setState(() {}); // Next step of the fade-out.
        }
      default:
        _ticker.stop();
    }
  }

  /// Shows the pictures from this frame on.
  void _present(SpeedTrial trial, Duration elapsed) {
    _interval = _frameInterval();
    trial
      ..frameInterval = _interval
      ..displayFrames = SpeedConfig.framesFor(trial.displayMs, _interval);
    _maskFrames = SpeedConfig.framesFor(widget.config.maskMs, _interval);
    _stimulusTicks
      ..clear()
      ..add(elapsed);
    _watchedFrames.clear();
    _timings.clear();
    _watchThisFrame();
    _phaseFrame = 0;
    // This frame is the first to draw the pictures.
    setState(() => _phase = _Phase.stimulus);
  }

  /// Notes the number of the frame being drawn, once it is known.
  void _watchThisFrame() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_frameTimings.currentFrameNumber case final n?) {
        _watchedFrames.add(n);
      }
    });
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      if (_watchedFrames.contains(t.frameNumber)) _timings[t.frameNumber] = t;
    }
  }

  /// Whether the platform reported a picture frame that finished drawing
  /// too long after its vsync. Marks [trial] if so.
  bool _drawnLate(SpeedTrial trial) {
    final limit = _interval.inMicroseconds * widget.config.lateRasterFactor;
    for (final t in _timings.values) {
      // From vsync start to raster finish.
      final span = t.totalSpan.inMicroseconds;
      if (span > limit) {
        trial
          ..lateRaster = true
          ..droppedFrames = true;
        return true;
      }
    }
    return false;
  }

  /// This frame replaces the pictures with the mask: the pictures were on
  /// screen from the first stimulus tick until now.
  void _showMask(SpeedTrial trial) {
    final limit = _interval * widget.config.droppedFrameFactor;
    var dropped = false;
    for (var i = 1; i < _stimulusTicks.length; i++) {
      if (_stimulusTicks[i] - _stimulusTicks[i - 1] > limit) dropped = true;
    }
    final shown = _stimulusTicks.last - _stimulusTicks.first;
    trial
      ..measuredDuration = shown
      ..measuredFrames = (shown.inMicroseconds / _interval.inMicroseconds)
          .round()
      ..droppedFrames = dropped;
    widget.onDebug?.call(
      SpeedTaskDebug(
        stage: trial.stage,
        displayMs: trial.displayMs,
        displayFrames: trial.displayFrames!,
        measuredFrames: trial.measuredFrames!,
        measuredDuration: shown,
        droppedFrames: dropped,
        frameInterval: _interval,
        thresholdEstimate: _staircase.thresholdEstimate,
        validTrials: _scored.length,
        repeatedTrials: _repeats + (dropped ? 1 : 0),
      ),
    );
    _phaseFrame = 0;
    setState(() => _phase = _Phase.mask);
  }

  void _repeatPresentation(SpeedTrial trial) {
    _repeats++;
    if (_repeats > widget.maxRepeats) {
      _finish();
      return;
    }
    setState(() {
      _phase = _Phase.repeat;
      _message = 'That one did not show properly. Let’s look again.';
    });
    _timer = Timer(widget.feedbackDuration, () {
      setState(() {
        _current = trial.fresh();
        _phase = _Phase.ready;
      });
    });
  }

  void _answerPicture(SpeedPicture picture) {
    final trial = _current;
    if (_phase != _Phase.pictureQuestion || trial == null) return;
    trial.centreAnswer = picture;
    if (trial.outerPosition != null) {
      setState(() => _phase = _Phase.positionQuestion);
    } else {
      _score(trial);
    }
  }

  void _answerPosition(int position) {
    final trial = _current;
    if (_phase != _Phase.positionQuestion || trial == null) return;
    trial.positionAnswer = position;
    _score(trial);
  }

  void _score(SpeedTrial trial) {
    // Late frame timings may have arrived while the person was answering.
    if (_drawnLate(trial)) {
      _repeatPresentation(trial);
      return;
    }
    _scored.add(trial);
    final change = _staircase.record(correct: trial.correct);
    widget.onStaircaseChanged?.call(_staircase.state);
    setState(() {
      _phase = _Phase.feedback;
      _message = switch ((trial.correct, change)) {
        (true, SpeedStaircaseChange.stageUp) => 'Correct. On to the next step!',
        (true, _) => 'Correct',
        (false, SpeedStaircaseChange.stageDown) =>
          'Not this time. Let’s go back a step.',
        (false, _) => 'Not this time',
      };
    });
    _timer = Timer(widget.feedbackDuration, _next);
  }

  void _finish() {
    if (_completed) return;
    _completed = true;
    _ticker.stop();
    if (_scored.isEmpty) {
      setState(() {
        _current = null;
        _phase = _Phase.ended;
        _message = SpeedTask.endedEarlyMessage;
      });
      widget.onEndedEarly?.call();
      return;
    }
    widget.onComplete(
      TaskSession(
        taskId: SpeedTask.taskId,
        domain: CognitiveDomain.processingSpeed,
        startedAt: _startedAt,
        trials: [for (final t in _scored) t.toTrial()],
      ),
    );
  }

  @override
  void dispose() {
    _frameTimings.removeListener(_onTimings);
    _timer?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  /// Opacity of the picture with reduce motion on: it fades in over its
  /// first frames and out under the card.
  double get _pictureOpacity {
    if (!widget.reduceMotion) return 1;
    final trial = _current;
    if (trial == null) return 1;
    if (_phase == _Phase.stimulus) {
      final frames = trial.displayFrames ?? 1;
      final ramp = min(
        SpeedConfig.framesFor(_fadeInMs, _interval),
        (frames + 1) ~/ 2,
      ).clamp(1, frames);
      return min(1, (_phaseFrame + 1) / ramp);
    }
    return 1 - _cardOpacity;
  }

  /// Opacity of the plain card that covers the picture with reduce motion.
  double get _cardOpacity {
    final ramp = min(
      SpeedConfig.framesFor(_fadeOutMs, _interval),
      _maskFrames,
    ).clamp(1, _maskFrames);
    return min(1, (_phaseFrame + 1) / ramp);
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.intro) {
      final comfort = widget.reduceMotion
          ? 'Reduce motion is on, so the pictures fade in and out gently '
                'instead of flashing.'
          : 'If flashing images bother you, turn on Reduce motion in '
                'Settings, or use the back arrow to leave this exercise.';
      return TaskIntro(
        title: 'Quick Look',
        icon: Icons.center_focus_strong,
        instructions:
            'Look at the cross in the middle. A picture will flash up '
            'briefly, sometimes with a dot around the edge. Afterwards, '
            'take your time to say what you saw.\n\n$comfort'
            '${widget.introNote == null ? '' : '\n\n${widget.introNote}'}',
        onStart: _start,
      );
    }
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TaskProgress(
            current: (_scored.length + 1).clamp(1, widget.trialCount),
            total: widget.trialCount,
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: switch (_phase) {
              _Phase.ready || _Phase.focusing => _focusView(theme),
              _Phase.stimulus => _field(
                _StimulusLayer(
                  trial: _current!,
                  reduceMotion: widget.reduceMotion,
                  opacity: _pictureOpacity,
                ),
              ),
              _Phase.mask => _field(
                widget.reduceMotion
                    ? _GentleMask(trial: _current!, cardOpacity: _cardOpacity)
                    : const _Mask(),
              ),
              _Phase.pictureQuestion => _pictureQuestion(theme),
              _Phase.positionQuestion => _positionQuestion(theme),
              _ => Center(
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    _message,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            },
          ),
        ),
      ],
    );
  }

  /// A square area, as large as fits, where pictures and answers appear.
  Widget _field(Widget child) =>
      Center(child: AspectRatio(aspectRatio: 1, child: child));

  Widget _focusView(ThemeData theme) => FitOrScroll(
    child: Column(
      children: [
        Text(
          _phase == _Phase.ready
              ? 'Look at the cross, then tap it to begin.'
              : 'Keep looking at the cross…',
          style: theme.textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Expanded(
          // The square with the cross can shrink, but stays an easy target.
          child: ShrinkableHeight(
            minHeight: 160,
            child: _field(
              Semantics(
                button: true,
                label: 'Start this picture',
                excludeSemantics: true,
                child: GestureDetector(
                  key: const ValueKey('speed-focus'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _onFocusTap,
                  child: _FieldBackground(
                    reduceMotion: widget.reduceMotion,
                    child: Center(
                      child: Icon(
                        Icons.add,
                        size: 64,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _pictureQuestion(ThemeData theme) {
    final trial = _current!;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Which picture was in the middle?',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final option in trial.options)
                  FilledButton.tonal(
                    key: ValueKey('speed-option-${option.id}'),
                    onPressed: () => _answerPicture(option),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(150, 120),
                      padding: const EdgeInsets.all(12),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(option.icon, size: 56),
                        const SizedBox(height: 8),
                        Text(option.label, style: theme.textTheme.titleMedium),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _positionQuestion(ThemeData theme) => Column(
    children: [
      Text(
        'Where was the dot?',
        style: theme.textTheme.headlineSmall,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 8),
      Expanded(
        child: _field(
          LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.biggest.shortestSide;
              const size = 64.0;
              return Stack(
                children: [
                  for (var i = 0; i < 8; i++)
                    Positioned(
                      left: _ringOffset(i, side).dx - size / 2,
                      top: _ringOffset(i, side).dy - size / 2,
                      width: size,
                      height: size,
                      child: Semantics(
                        button: true,
                        label: speedPositionNames[i],
                        excludeSemantics: true,
                        child: Tooltip(
                          message: speedPositionNames[i],
                          child: OutlinedButton(
                            key: ValueKey('speed-position-$i'),
                            onPressed: () => _answerPosition(i),
                            style: OutlinedButton.styleFrom(
                              shape: const CircleBorder(),
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(size, size),
                              side: BorderSide(
                                color: theme.colorScheme.primary,
                                width: 2,
                              ),
                            ),
                            child: const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ],
  );
}

/// Ring radius as a share of the field's side.
const _ringRadius = 0.38;

/// Centre of ring position [i] (0 = top, clockwise) in a square field.
Offset _ringOffset(int i, double side) {
  final angle = -pi / 2 + i * pi / 4;
  final c = side / 2;
  final r = side * _ringRadius;
  return Offset(c + r * cos(angle), c + r * sin(angle));
}

class _FieldBackground extends StatelessWidget {
  const _FieldBackground({required this.reduceMotion, required this.child});

  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: reduceMotion ? scheme.surfaceContainerHighest : scheme.surface,
        border: Border.all(color: scheme.outlineVariant, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    );
  }
}

class _StimulusLayer extends StatelessWidget {
  const _StimulusLayer({
    required this.trial,
    required this.reduceMotion,
    this.opacity = 1,
  });

  final SpeedTrial trial;
  final bool reduceMotion;

  /// Opacity of the picture and dot; the field behind them stays put.
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = reduceMotion ? scheme.onSurfaceVariant : scheme.onSurface;
    return _FieldBackground(
      reduceMotion: reduceMotion,
      child: Semantics(
        // Screen readers cannot follow a picture shown for a fraction of a
        // second; the questions afterwards carry full labels.
        excludeSemantics: true,
        child: Opacity(
          key: const ValueKey('speed-picture-opacity'),
          opacity: opacity.clamp(0, 1),
          child: CustomPaint(
            painter: _RingPainter(
              position: trial.outerPosition,
              distractors: trial.distractors,
              dotColour: scheme.primary,
              shapeColour: ink,
            ),
            child: Center(
              child: Icon(
                trial.centre.icon,
                key: const ValueKey('speed-centre'),
                size: 88,
                color: ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.position,
    required this.distractors,
    required this.dotColour,
    required this.shapeColour,
  });

  final int? position;
  final bool distractors;
  final Color dotColour;
  final Color shapeColour;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final dotRadius = side * 0.045;
    if (distractors) {
      final outline = Paint()
        ..color = shapeColour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      // Outline triangles at the other seven places and between all eight.
      for (var i = 0; i < 16; i++) {
        if (i.isEven && i ~/ 2 == position) continue;
        final angle = -pi / 2 + i * pi / 8;
        final c = Offset(
          side / 2 + side * _ringRadius * cos(angle),
          side / 2 + side * _ringRadius * sin(angle),
        );
        final r = dotRadius * 1.1;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx, c.dy - r)
            ..lineTo(c.dx + r * 0.87, c.dy + r * 0.5)
            ..lineTo(c.dx - r * 0.87, c.dy + r * 0.5)
            ..close(),
          outline,
        );
      }
    }
    if (position case final p?) {
      canvas.drawCircle(
        _ringOffset(p, side),
        dotRadius,
        Paint()..color = dotColour,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.position != position ||
      old.distractors != distractors ||
      old.dotColour != dotColour ||
      old.shapeColour != shapeColour;
}

/// Covers the field after the pictures. One fixed pattern, never animated.
class _Mask extends StatelessWidget {
  const _Mask();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      key: const ValueKey('speed-mask'),
      label: 'Picture hidden',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: CustomPaint(
          painter: _MaskPainter(
            background: scheme.surface,
            ink: scheme.onSurface,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

/// The mask with reduce motion on: the field keeps its calm colour, the
/// picture fades out and a plain card fades in over the middle. Nothing
/// changes the brightness of the whole field at once.
class _GentleMask extends StatelessWidget {
  const _GentleMask({required this.trial, required this.cardOpacity});

  final SpeedTrial trial;
  final double cardOpacity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      key: const ValueKey('speed-mask'),
      label: 'Picture hidden',
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (cardOpacity < 1)
            _StimulusLayer(
              trial: trial,
              reduceMotion: true,
              opacity: 1 - cardOpacity,
            )
          else
            const _FieldBackground(
              reduceMotion: true,
              child: SizedBox.expand(),
            ),
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 0.5,
              child: Opacity(
                opacity: cardOpacity.clamp(0, 1),
                child: DecoratedBox(
                  key: const ValueKey('speed-mask-card'),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MaskPainter extends CustomPainter {
  const _MaskPainter({required this.background, required this.ink});

  final Color background;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    // A fixed seed: the same pattern every time, so nothing flickers.
    final random = Random(7);
    final paint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const cells = 10;
    final cell = size.shortestSide / cells;
    for (var y = 0; y < cells; y++) {
      for (var x = 0; x < cells; x++) {
        final c = Offset((x + 0.5) * cell, (y + 0.5) * cell);
        final a = random.nextDouble() * pi;
        final d = Offset(cos(a), sin(a)) * cell * 0.4;
        canvas.drawLine(c - d, c + d, paint);
        if (random.nextBool()) {
          canvas.drawCircle(c, cell * 0.18, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_MaskPainter old) =>
      old.background != background || old.ink != ink;
}

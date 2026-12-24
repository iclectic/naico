import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../speed/speed_config.dart';
import '../speed/speed_trial.dart';
import '../speed/staircase.dart';
import 'task_intro.dart';
import 'trial_interruption.dart';

/// Timing details of the latest presentation, for a developer screen.
class SpeedTaskDebug {
  const SpeedTaskDebug({
    required this.stage,
    required this.displayFrames,
    required this.measuredFrames,
    required this.measuredDuration,
    required this.droppedFrames,
    required this.frameInterval,
    required this.thresholdEstimate,
    required this.validTrials,
    required this.repeatedTrials,
  });

  /// Stage of the presentation, from 1.
  final int stage;

  /// Frames the pictures were meant to be shown for.
  final int displayFrames;

  /// Frames they were shown for, estimated from frame timestamps.
  final int measuredFrames;

  /// Time from the first picture frame to the first mask frame.
  final Duration measuredDuration;

  /// Whether a frame took too long, so the presentation will be repeated.
  final bool droppedFrames;

  /// The frame interval the timing checks expect.
  final Duration frameInterval;

  /// Current staircase threshold estimate, in frames, if there is one.
  final double? thresholdEstimate;

  /// Scored trials so far this session.
  final int validTrials;

  /// Presentations repeated so far this session because of dropped frames.
  final int repeatedTrials;

  @override
  String toString() =>
      'stage $stage, frames $displayFrames (measured $measuredFrames, '
      '${(measuredDuration.inMicroseconds / 1000).toStringAsFixed(1)} ms), '
      'dropped $droppedFrames, interval '
      '${(frameInterval.inMicroseconds / 1000).toStringAsFixed(2)} ms, '
      'threshold ${thresholdEstimate?.toStringAsFixed(1) ?? '-'}';
}

/// Speed and divided-attention practice.
///
/// A picture is shown briefly in the middle of the screen (and, from stage
/// 2, a dot somewhere around a ring), then covered by a mask. The person
/// then says, with no time limit, which picture was in the middle and where
/// the dot was. The display time adapts with a [SpeedStaircase] so that
/// about four answers in five are right.
///
/// The display time is counted in screen frames with a [Ticker]. If a frame
/// arrives late while the pictures are showing, the presentation was longer
/// than intended: it is shown again and not scored.
///
/// Leaving the app during a trial discards that trial.
class SpeedTask extends StatefulWidget {
  const SpeedTask({
    super.key,
    required this.onComplete,
    this.trialCount = 20,
    this.config = const SpeedConfig(),
    this.initialState,
    this.onStaircaseChanged,
    this.random,
    this.reduceMotion = false,
    this.focusDelay = const Duration(milliseconds: 500),
    this.feedbackDuration = const Duration(milliseconds: 900),
    this.frameInterval,
    this.maxRepeats = 10,
    this.onDebug,
  }) : assert(trialCount > 0, 'trialCount must be at least 1');

  static const taskId = 'speed';

  /// Called once with the scored trials. Each trial's condition is
  /// `stage_<n>`; its [Trial.data] holds the [SpeedTrial] details.
  final ValueChanged<TaskSession> onComplete;

  /// Scored trials per session. Repeated presentations do not count.
  final int trialCount;

  final SpeedConfig config;

  /// Where the staircase starts. Pass a saved state's
  /// [SpeedStaircaseState.forNextSession] to start a new session near the
  /// last threshold, or null for a first session.
  final SpeedStaircaseState? initialState;

  /// Called with the staircase state after every scored trial. Save it to
  /// carry the level on.
  final ValueChanged<SpeedStaircaseState>? onStaircaseChanged;

  final Random? random;

  /// Calmer presentation: softer colours and a plain grey card instead of
  /// the patterned mask.
  final bool reduceMotion;

  /// Pause between tapping the focus cross and the pictures appearing.
  final Duration focusDelay;

  /// How long feedback is shown after each answer.
  final Duration feedbackDuration;

  /// Expected time between frames. Defaults to the display's refresh rate,
  /// or 60 Hz if that is unknown.
  final Duration? frameInterval;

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
}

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
  final _scored = <SpeedTrial>[];
  final _ticks = <Duration>[];
  late DateTime _startedAt;
  late Duration _interval;
  SpeedTrial? _current;
  _Phase _phase = _Phase.intro;
  String _message = '';
  Timer? _timer;
  int _maskStartTick = 0;
  int _repeats = 0;
  bool _completed = false;

  @override
  bool get trialsRunning => _phase != _Phase.intro && !_completed;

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

  Duration _expectedInterval() {
    if (widget.frameInterval case final interval?) return interval;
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
        displayFrames: _staircase.displayFrames,
        random: _random,
      );
      _phase = _Phase.ready;
    });
  }

  void _onFocusTap() {
    if (_phase != _Phase.ready) return;
    setState(() => _phase = _Phase.focusing);
    _timer = Timer(widget.focusDelay, _present);
  }

  void _present() {
    _interval = _expectedInterval();
    _ticks.clear();
    _ticker.stop();
    setState(() => _phase = _Phase.stimulus);
    // The first tick comes in the same frame that first draws the pictures.
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final trial = _current;
    if (trial == null) {
      _ticker.stop();
      return;
    }
    _ticks.add(elapsed);
    final frame = _ticks.length - 1;
    if (_phase == _Phase.stimulus && frame >= trial.displayFrames) {
      // This frame replaces the pictures with the mask: the pictures were
      // on screen from the first tick until now.
      final limit = _interval * widget.config.droppedFrameFactor;
      var dropped = false;
      for (var i = 1; i < _ticks.length; i++) {
        if (_ticks[i] - _ticks[i - 1] > limit) dropped = true;
      }
      trial
        ..measuredDuration = elapsed
        ..measuredFrames = (elapsed.inMicroseconds / _interval.inMicroseconds)
            .round()
        ..droppedFrames = dropped;
      _maskStartTick = frame;
      widget.onDebug?.call(
        SpeedTaskDebug(
          stage: trial.stage,
          displayFrames: trial.displayFrames,
          measuredFrames: trial.measuredFrames!,
          measuredDuration: elapsed,
          droppedFrames: dropped,
          frameInterval: _interval,
          thresholdEstimate: _staircase.thresholdEstimate,
          validTrials: _scored.length,
          repeatedTrials: _repeats + (dropped ? 1 : 0),
        ),
      );
      setState(() => _phase = _Phase.mask);
    } else if (_phase == _Phase.mask &&
        frame - _maskStartTick >= widget.config.maskFrames) {
      _ticker.stop();
      if (trial.droppedFrames) {
        _repeatPresentation(trial);
      } else {
        setState(() => _phase = _Phase.pictureQuestion);
      }
    }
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
    _timer?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.intro) {
      return TaskIntro(
        title: 'Quick Look',
        icon: Icons.center_focus_strong,
        instructions:
            'Look at the cross in the middle. A picture will flash up '
            'briefly, sometimes with a dot around the edge. Afterwards, '
            'take your time to say what you saw.',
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
                ),
              ),
              _Phase.mask => _field(_Mask(reduceMotion: widget.reduceMotion)),
              _Phase.pictureQuestion => _pictureQuestion(theme),
              _Phase.positionQuestion => _positionQuestion(theme),
              _ => Center(
                child: Semantics(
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

  Widget _focusView(ThemeData theme) => Column(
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
    ],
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
  const _StimulusLayer({required this.trial, required this.reduceMotion});

  final SpeedTrial trial;
  final bool reduceMotion;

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

/// Covers the field after the pictures. One fixed pattern, never animated;
/// a plain grey card when [reduceMotion] is on.
class _Mask extends StatelessWidget {
  const _Mask({required this.reduceMotion});

  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      key: const ValueKey('speed-mask'),
      label: 'Picture hidden',
      child: reduceMotion
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.grey.shade500,
                borderRadius: BorderRadius.circular(16),
              ),
            )
          : ClipRRect(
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

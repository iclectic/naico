import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../plain_duration.dart';
import 'task_intro.dart';
import 'trial_interruption.dart';

/// Simple reaction time: tap anywhere as soon as the circle appears.
///
/// Practice for reaction speed. The whole screen is the tap target, so it works
/// for people with limited dexterity.
class ReactionTimeTask extends StatefulWidget {
  /// Creates the task. [trialCount] must be at least 1.
  const ReactionTimeTask({
    super.key,
    required this.onComplete,
    this.trialCount = 8,
    this.random,
    this.responseWindow = const Duration(seconds: 3),
    this.reduceMotion = false,
  }) : assert(trialCount > 0, 'trialCount must be at least 1');

  /// The task id its sessions are saved under.
  static const taskId = 'reaction_time';

  /// Shown, and announced to screen readers, for about a second after a
  /// tap before the circle appears.
  static const tooSoonMessage = 'Too soon. Wait for the circle.';

  /// Called once, with the whole session, after the last trial.
  ///
  /// A tap in time is a correct [Trial] with its reaction time. A tap
  /// before the circle appears is incorrect with condition `false_start`,
  /// and no tap within [responseWindow] is incorrect with no condition.
  final ValueChanged<TaskSession> onComplete;

  /// How many trials make up the session, at least 1.
  final int trialCount;

  /// The source of randomness for the wait before each circle, which is
  /// between 1.5 and 3.5 seconds; a new [Random] if null.
  final Random? random;

  /// How long the circle waits for a tap before the trial counts as
  /// missed.
  final Duration responseWindow;

  /// Whether to leave out moving effects, for players who find motion
  /// uncomfortable or distracting. The task has no animation at present, so
  /// this changes nothing yet; any animation added later must be skipped
  /// when it is true.
  final bool reduceMotion;

  @override
  State<ReactionTimeTask> createState() => _ReactionTimeTaskState();
}

enum _Phase { intro, waiting, go, feedback }

class _ReactionTimeTaskState extends State<ReactionTimeTask>
    with WidgetsBindingObserver, TrialInterruption<ReactionTimeTask> {
  late final Random _random = widget.random ?? Random();
  final _stopwatch = Stopwatch();
  final _trials = <Trial>[];
  late DateTime _startedAt;
  _Phase _phase = _Phase.intro;
  String _feedback = '';
  Timer? _timer;
  bool _completed = false;

  @override
  bool get trialsRunning => _phase != _Phase.intro && !_completed;

  @override
  void interruptTrial() {
    // An unanswered trial is dropped, not counted as a miss.
    _timer?.cancel();
    _stopwatch.stop();
    setState(() {
      _phase = _Phase.feedback;
      _feedback = 'Paused';
    });
  }

  @override
  void resumeTrial() => _next();

  void _start() {
    _startedAt = DateTime.now();
    _startTrial();
  }

  void _startTrial() {
    setState(() => _phase = _Phase.waiting);
    final delay = Duration(milliseconds: 1500 + _random.nextInt(2000));
    _timer = Timer(delay, () {
      setState(() => _phase = _Phase.go);
      startWhenShown(_stopwatch);
      _timer = Timer(widget.responseWindow, () {
        _record(const Trial(correct: false), 'Missed that one. Ready?');
      });
    });
  }

  void _onTap() {
    switch (_phase) {
      case _Phase.waiting:
        _timer?.cancel();
        _record(
          const Trial(correct: false, condition: 'false_start'),
          ReactionTimeTask.tooSoonMessage,
        );
      case _Phase.go:
        _timer?.cancel();
        _stopwatch.stop();
        final rt = _stopwatch.elapsed;
        _record(
          Trial(correct: true, reactionTime: rt),
          plainSeconds(rt.inMilliseconds, sentenceStart: true),
        );
      case _Phase.intro || _Phase.feedback:
        break;
    }
  }

  void _record(Trial trial, String feedback) {
    _trials.add(trial);
    setState(() {
      _phase = _Phase.feedback;
      _feedback = feedback;
    });
    _timer = Timer(const Duration(milliseconds: 1000), _next);
  }

  void _next() {
    if (_trials.length < widget.trialCount) {
      _startTrial();
      return;
    }
    _completed = true;
    widget.onComplete(
      TaskSession(
        taskId: ReactionTimeTask.taskId,
        domain: CognitiveDomain.processingSpeed,
        startedAt: _startedAt,
        trials: _trials,
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.intro) {
      return TaskIntro(
        title: 'Quick Reactions',
        icon: Icons.touch_app,
        instructions:
            'A circle will appear. Tap anywhere on the screen '
            'as soon as you see it.',
        onStart: _start,
      );
    }
    final theme = Theme.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _onTap(),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TaskProgress(
              current: (_trials.length + 1).clamp(1, widget.trialCount),
              total: widget.trialCount,
            ),
          ),
          Expanded(
            child: Center(
              child: switch (_phase) {
                // A button of its own, so a screen reader's double tap on
                // the circle, where its focus lands, counts as the tap.
                _Phase.go => Semantics(
                  label: 'Tap now',
                  button: true,
                  onTap: _onTap,
                  container: true,
                  liveRegion: true,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                // Announced as it appears, like the circle, so a screen
                // reader user hears why the next go has started.
                _Phase.feedback => Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    _feedback,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                ),
                _ => Text('Wait for it…', style: theme.textTheme.headlineSmall),
              },
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../challenges/rotation.dart';
import '../challenges/switching.dart';
import '../models.dart';
import 'fit_or_scroll.dart';
import 'task_intro.dart';
import 'trial_interruption.dart';

/// Switching practice: a number appears in the top box or the bottom box.
/// In the top box, say whether it is odd or even; in the bottom box,
/// whether it is lower or higher than 5.
///
/// Each trial's condition is `switch` (the box changed), `repeat` (same box
/// as before) or `start` (the first number, or the first after a pause).
/// Its [Trial.data] holds `number` and `box` (`top` or `bottom`). Use
/// [switchCostMs] for the extra time taken when the box changes.
///
/// A number not answered within [responseWindow] counts as missed. Leaving
/// the app hides the number; it is shown again on return. A brief
/// `inactive` state on its own (a system dialog) is ignored.
class SwitchingChallenge extends StatefulWidget {
  /// Creates the challenge. [trialCount] must be at least 1.
  const SwitchingChallenge({
    super.key,
    required this.onComplete,
    this.trialCount = 30,
    this.random,
    this.responseWindow = const Duration(seconds: 5),
    this.feedbackDuration = const Duration(milliseconds: 800),
  }) : assert(trialCount > 0, 'trialCount must be at least 1');

  /// The task id its sessions are saved under, the same as
  /// [ChallengeKind.switching].
  static const taskId = 'challenge_switching';

  /// Called once, with the whole session, after the last number.
  final ValueChanged<TaskSession> onComplete;

  /// How many numbers make up the session, at least 1.
  final int trialCount;

  /// The source of randomness for the numbers and boxes; a new [Random] if
  /// null.
  final Random? random;

  /// How long each number waits for an answer before it counts as missed.
  final Duration responseWindow;

  /// How long "Right." or "Not this time." shows before the next number.
  final Duration feedbackDuration;

  @override
  State<SwitchingChallenge> createState() => _SwitchingChallengeState();
}

class _SwitchingChallengeState extends State<SwitchingChallenge>
    with WidgetsBindingObserver, TrialInterruption<SwitchingChallenge> {
  late final List<SwitchingStimulus> _stimuli = SwitchingSequence.generate(
    count: widget.trialCount,
    random: widget.random ?? Random(),
  );
  final _stopwatch = Stopwatch();
  final _trials = <Trial>[];
  late DateTime _startedAt;
  bool _started = false;
  bool _showing = false;
  bool _afterPause = false;
  bool _completed = false;
  String _feedback = '';
  Timer? _timer;

  /// The rule of the number last shown. The buttons keep its labels between
  /// numbers, so they give no early hint of the next box.
  SwitchingRule? _shownRule;

  @override
  bool get trialsRunning => _started && !_completed;

  // Timed, so `inactive` (an incoming call, the Control Centre) pauses it
  // like leaving the app: the number is shown again rather than missed.

  @override
  void interruptTrial() {
    // The number on screen is shown again later rather than marked missed.
    _timer?.cancel();
    _stopwatch.stop();
    _afterPause = true;
    setState(() {
      _showing = false;
      _feedback = 'Paused';
    });
  }

  @override
  void resumeTrial() {
    setState(() => _feedback = '');
    _timer = Timer(const Duration(seconds: 1), _next);
  }

  void _start() {
    _startedAt = DateTime.now();
    setState(() => _started = true);
    _show();
  }

  void _show() {
    setState(() {
      _showing = true;
      _feedback = '';
      _shownRule = _stimuli[_trials.length].rule;
    });
    startWhenShown(_stopwatch);
    // With a screen reader, the number is spoken first: allow for it.
    final window = screenReaderOn(context)
        ? widget.responseWindow * 2
        : widget.responseWindow;
    _timer = Timer(window, () => _answer(null));
  }

  void _answer(SwitchingAnswer? answer) {
    if (!_showing) return;
    _timer?.cancel();
    _stopwatch.stop();
    final index = _trials.length;
    final s = _stimuli[index];
    final correct = answer == s.correctAnswer;
    _trials.add(
      Trial(
        correct: correct,
        reactionTime: answer == null ? null : _stopwatch.elapsed,
        condition: _afterPause
            ? SwitchingCondition.start
            : SwitchingSequence.conditionAt(_stimuli, index),
        data: {
          'number': s.number,
          'box': s.inTopBox ? 'top' : 'bottom',
          if (screenReaderOn(context)) screenReaderTrialKey: true,
        },
      ),
    );
    _afterPause = false;
    setState(() {
      _showing = false;
      _feedback = correct
          ? 'Right.'
          : 'Not this time. It was ${s.correctLabel.toLowerCase()}.';
    });
    // With a screen reader, the feedback is spoken before the next number
    // appears, instead of the two being announced over each other.
    final pause = screenReaderOn(context)
        ? _atLeast(widget.feedbackDuration, _spokenFeedback)
        : widget.feedbackDuration;
    _timer = Timer(pause, _next);
  }

  /// Long enough for "Not this time. It was …" to be spoken.
  static const _spokenFeedback = Duration(milliseconds: 2500);

  static Duration _atLeast(Duration a, Duration b) => a > b ? a : b;

  void _next() {
    if (_completed) return;
    if (_trials.length < widget.trialCount) {
      _show();
      return;
    }
    _completed = true;
    widget.onComplete(
      TaskSession(
        taskId: SwitchingChallenge.taskId,
        domain: CognitiveDomain.executiveFunction,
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
    if (!_started) {
      return TaskIntro(
        title: ChallengeKind.switching.title,
        icon: Icons.swap_vert,
        instructions:
            'A number appears in one of two boxes.\n'
            'Top box: is it odd or even?\n'
            'Bottom box: is it lower or higher than 5?\n'
            'Each number stays for up to five seconds.\n'
            'Answer as quickly as you comfortably can.',
        onStart: _start,
      );
    }
    final theme = Theme.of(context);
    final index = _trials.length.clamp(0, widget.trialCount - 1);
    final s = _stimuli[index];
    final rule = s.rule;
    Widget box(SwitchingRule boxRule, String heading) {
      final active = _showing && rule == boxRule;
      return Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(
              color: active
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outline,
              width: active ? 3 : 1,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              // Never squeezed: the page scrolls instead (FitOrScroll).
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                // The same two questions every time: held at 150% text
                // (36 pt), so with very large text both boxes, the
                // feedback and the buttons still fit on a phone.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.5,
                  child: Text(
                    heading,
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              // The number shrinks to fit when large text makes the heading
              // take two or three lines.
              Expanded(
                child: ShrinkableHeight(
                  minHeight: 48,
                  child: Center(
                    child: active
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Semantics(
                              label: '${s.number}. $heading',
                              container: true,
                              liveRegion: true,
                              excludeSemantics: true,
                              child: Text(
                                '${s.number}',
                                style: theme.textTheme.displayLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget button(SwitchingAnswer a) => Expanded(
      child: FilledButton.tonal(
        onPressed: _showing ? () => _answer(a) : null,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(72)),
        child: Text(
          switchingAnswerLabel(_shownRule ?? rule, a),
          style: theme.textTheme.headlineSmall,
        ),
      ),
    );

    // Room for two lines of feedback at the current text size, so "Not this
    // time. It was higher." is never cut off with large text.
    final feedbackStyle = theme.textTheme.titleLarge!;
    final feedbackLine =
        MediaQuery.textScalerOf(context).scale(feedbackStyle.fontSize ?? 22) *
        (feedbackStyle.height ?? 1.3);
    return Padding(
      padding: const EdgeInsets.all(16),
      // On a small phone with very large text, scrolls rather than cutting
      // off the buttons.
      child: FitOrScroll(
        child: Column(
          children: [
            TaskProgress(current: index + 1, total: widget.trialCount),
            box(SwitchingRule.oddEven, 'Odd or even?'),
            box(SwitchingRule.lowHigh, 'Lower or higher than 5?'),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: max(40, feedbackLine * 2)),
              child: Center(
                // Announced once each time it changes. It is cleared in the
                // same frame the next number appears, so with a screen reader
                // the pause before that number is longer (see _answer).
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    _feedback,
                    key: const ValueKey('switching-feedback'),
                    style: feedbackStyle,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                button(SwitchingAnswer.left),
                const SizedBox(width: 12),
                button(SwitchingAnswer.right),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

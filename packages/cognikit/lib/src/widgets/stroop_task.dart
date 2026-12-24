import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../sequences.dart';
import 'task_intro.dart';
import 'trial_interruption.dart';

/// Stroop colour-word task: tap the colour of the ink, not the word.
///
/// Measures executive function, specifically the ability to set aside an
/// automatic response (reading).
class StroopTask extends StatefulWidget {
  const StroopTask({
    super.key,
    required this.onComplete,
    this.trialCount = 12,
    this.palette = StroopColor.defaults,
    this.random,
    this.responseWindow = const Duration(seconds: 5),
  }) : assert(trialCount > 0, 'trialCount must be at least 1');

  static const taskId = 'stroop';

  final ValueChanged<TaskSession> onComplete;
  final int trialCount;
  final List<StroopColor> palette;
  final Random? random;
  final Duration responseWindow;

  @override
  State<StroopTask> createState() => _StroopTaskState();
}

class _StroopTaskState extends State<StroopTask>
    with WidgetsBindingObserver, TrialInterruption<StroopTask> {
  late final List<StroopStimulus> _stimuli = StroopSequence.generate(
    count: widget.trialCount,
    random: widget.random ?? Random(),
    palette: widget.palette,
  );
  final _stopwatch = Stopwatch();
  final _trials = <Trial>[];
  late DateTime _startedAt;
  bool _started = false;
  bool _showingStimulus = false;
  Timer? _timer;
  bool _completed = false;

  static const _gap = Duration(milliseconds: 400);

  @override
  bool get trialsRunning => _started && !_completed;

  @override
  void interruptTrial() {
    // The word on screen is shown again later rather than marked as missed.
    _timer?.cancel();
    _stopwatch.stop();
    setState(() => _showingStimulus = false);
  }

  @override
  void resumeTrial() {
    // A moment to settle before the next word appears.
    _timer = Timer(const Duration(seconds: 1), _next);
  }

  void _start() {
    _startedAt = DateTime.now();
    setState(() => _started = true);
    _showNext();
  }

  void _showNext() {
    setState(() => _showingStimulus = true);
    _stopwatch
      ..reset()
      ..start();
    _timer = Timer(widget.responseWindow, () => _answer(null));
  }

  void _answer(StroopColor? choice) {
    if (!_showingStimulus) return;
    _timer?.cancel();
    _stopwatch.stop();
    final stimulus = _stimuli[_trials.length];
    _trials.add(
      Trial(
        correct: choice?.name == stimulus.ink.name,
        reactionTime: choice == null ? null : _stopwatch.elapsed,
        condition: stimulus.congruent ? 'congruent' : 'incongruent',
      ),
    );
    setState(() => _showingStimulus = false);
    _timer = Timer(_gap, _next);
  }

  void _next() {
    if (_trials.length < widget.trialCount) {
      _showNext();
      return;
    }
    _completed = true;
    widget.onComplete(
      TaskSession(
        taskId: StroopTask.taskId,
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
        title: 'Colour Words',
        icon: Icons.palette,
        instructions:
            'You will see a colour word. Tap the colour of the '
            'INK it is written in, not the word itself.',
        onStart: _start,
      );
    }
    final theme = Theme.of(context);
    final index = _trials.length.clamp(0, widget.trialCount - 1);
    final stimulus = _stimuli[index];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TaskProgress(current: index + 1, total: widget.trialCount),
          Expanded(
            child: Center(
              child: _showingStimulus
                  ? Semantics(
                      label:
                          'The word ${stimulus.word.name} '
                          'in ${stimulus.ink.name} ink',
                      excludeSemantics: true,
                      child: Text(
                        stimulus.word.name,
                        style: theme.textTheme.displayLarge?.copyWith(
                          color: stimulus.ink.color,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.6,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final c in widget.palette)
                OutlinedButton.icon(
                  onPressed: _showingStimulus ? () => _answer(c) : null,
                  icon: Icon(Icons.circle, color: c.color, size: 28),
                  label: Text(c.name, style: theme.textTheme.titleLarge),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

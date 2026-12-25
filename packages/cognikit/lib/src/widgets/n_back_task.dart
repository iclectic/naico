import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../sequences.dart';
import 'task_intro.dart';
import 'trial_interruption.dart';

/// N-back: tap "Same" when the letter matches the one [n] steps earlier.
///
/// Practice for holding things in mind (working memory). The default 1-back suits older adults; raise [n]
/// for a harder version.
class NBackTask extends StatefulWidget {
  /// Creates the task. [n] must be at least 1 and [length] greater than
  /// [n].
  const NBackTask({
    super.key,
    required this.onComplete,
    this.n = 1,
    this.length = 20,
    this.random,
    this.stimulusDuration = const Duration(milliseconds: 2000),
    this.gapDuration = const Duration(milliseconds: 500),
    this.reduceMotion = false,
  }) : assert(n >= 1, 'n must be at least 1'),
       assert(length > n, 'length must be greater than n');

  /// The task id its sessions are saved under.
  static const taskId = 'n_back';

  /// The letters that can appear.
  static const letters = ['A', 'B', 'C', 'D', 'E', 'H', 'K', 'M'];

  /// Called once, with the whole session, after the last letter.
  ///
  /// Each scored letter is one [Trial] with condition `target` or
  /// `nontarget`; it is correct when "Same" was tapped for a target or
  /// not tapped otherwise.
  final ValueChanged<TaskSession> onComplete;

  /// How many steps back a letter is compared with, at least 1.
  final int n;

  /// How many letters are shown in all. The first [n] have nothing to be
  /// compared with and are not scored, so a session has `length - n`
  /// trials.
  final int length;

  /// The source of randomness for the letters; a new [Random] if null.
  final Random? random;

  /// How long each letter stays on screen, and so the time allowed to tap
  /// "Same".
  final Duration stimulusDuration;

  /// The blank gap between one letter and the next.
  final Duration gapDuration;

  /// Whether to leave out moving effects, for players who find motion
  /// uncomfortable or distracting. The task has no animation at present, so
  /// this changes nothing yet; any animation added later must be skipped
  /// when it is true.
  final bool reduceMotion;

  @override
  State<NBackTask> createState() => _NBackTaskState();
}

class _NBackTaskState extends State<NBackTask>
    with WidgetsBindingObserver, TrialInterruption<NBackTask> {
  late final List<int> _sequence = NBackSequence.generate(
    n: widget.n,
    length: widget.length,
    random: widget.random ?? Random(),
    alphabetSize: NBackTask.letters.length,
  );
  final _stopwatch = Stopwatch();
  final _trials = <Trial>[];
  late DateTime _startedAt;
  bool _started = false;
  int _index = -1;
  bool _visible = false;
  Duration? _response;
  Timer? _timer;
  bool _completed = false;

  @override
  bool get trialsRunning => _started && !_completed;

  @override
  void interruptTrial() {
    _timer?.cancel();
    _stopwatch.stop();
    // A letter on screen is shown again on return rather than judged now.
    if (_visible) _index--;
    setState(() {
      _visible = false;
      _response = null;
    });
  }

  @override
  void resumeTrial() => _timer = Timer(widget.gapDuration, _advance);

  void _start() {
    _startedAt = DateTime.now();
    setState(() => _started = true);
    _advance();
  }

  void _advance() {
    _index++;
    if (_index >= _sequence.length) {
      _completed = true;
      widget.onComplete(
        TaskSession(
          taskId: NBackTask.taskId,
          domain: CognitiveDomain.workingMemory,
          startedAt: _startedAt,
          trials: _trials,
        ),
      );
      return;
    }
    setState(() {
      _visible = true;
      _response = null;
    });
    startWhenShown(_stopwatch);
    _timer = Timer(widget.stimulusDuration, _endStimulus);
  }

  void _endStimulus() {
    _stopwatch.stop();
    // The first n letters have nothing to compare against, so are not scored.
    if (_index >= widget.n) {
      final target = NBackSequence.isTarget(_sequence, _index, widget.n);
      final responded = _response != null;
      _trials.add(
        Trial(
          // Hit or correct rejection.
          correct: target == responded,
          reactionTime: _response,
          condition: target ? 'target' : 'nontarget',
        ),
      );
    }
    setState(() => _visible = false);
    _timer = Timer(widget.gapDuration, _advance);
  }

  void _onSame() {
    if (!_visible || _response != null || _index < widget.n) return;
    setState(() => _response = _stopwatch.elapsed);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      final steps = widget.n == 1
          ? 'the one just before it'
          : 'the one '
                '${widget.n} letters back';
      return TaskIntro(
        title: 'Remember the Letter',
        icon: Icons.abc,
        instructions:
            'Letters will appear one at a time. Tap "Same" when a '
            'letter is the same as $steps.',
        onStart: _start,
      );
    }
    final theme = Theme.of(context);
    // Letters still to judge, counting the one on screen until it is
    // judged. The first n letters are not judged, so it starts there.
    final left = widget.length - widget.n - _trials.length;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TaskProgress(
            current: (_index + 1).clamp(1, widget.length),
            total: widget.length,
          ),
          Expanded(
            child: Center(
              child: _visible && _index < _sequence.length
                  ? Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        NBackTask.letters[_sequence[_index]],
                        style: theme.textTheme.displayLarge?.copyWith(
                          fontSize: 120,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          FilledButton(
            onPressed: _visible && _index >= widget.n ? _onSame : null,
            // The label takes its colour from the button, so while the
            // button cannot be pressed it keeps the theme's readable
            // disabled colour rather than a light-on-light one.
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(80),
              // Material changes the fill at once but fades the label's
              // colour, so for a moment each time the button turns on its
              // label was dark on dark green. No fade: both change together.
              animationDuration: Duration.zero,
              textStyle: theme.textTheme.headlineSmall,
              backgroundColor: _response != null
                  ? theme.colorScheme.tertiary
                  : null,
              foregroundColor: _response != null
                  ? theme.colorScheme.onTertiary
                  : null,
            ),
            child: Text(_response != null ? 'Got it' : 'Same'),
          ),
          const SizedBox(height: 8),
          Text(switch (left) {
            <= 0 => 'No letters to go',
            1 => '1 letter to go',
            _ => '$left letters to go',
          }, style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

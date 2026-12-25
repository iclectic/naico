import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../sequences.dart';
import 'fit_or_scroll.dart';
import 'task_intro.dart';
import 'trial_interruption.dart';

/// Stroop colour-word task: tap the colour of the ink, not the word.
///
/// Practice for setting aside an automatic response (reading the word)
/// to answer something else (its ink colour).
class StroopTask extends StatefulWidget {
  /// Creates the task. [trialCount] must be at least 1.
  const StroopTask({
    super.key,
    required this.onComplete,
    this.trialCount = 12,
    this.palette = StroopColor.defaults,
    this.random,
    this.responseWindow = const Duration(seconds: 5),
    this.reduceMotion = false,
  }) : assert(trialCount > 0, 'trialCount must be at least 1');

  /// The task id its sessions are saved under.
  static const taskId = 'stroop';

  /// Called once, with the whole session, after the last word.
  ///
  /// Each word is one [Trial] with condition `congruent` or `incongruent`.
  /// No answer within [responseWindow] is incorrect with no reaction time.
  final ValueChanged<TaskSession> onComplete;

  /// How many words make up the session, at least 1.
  final int trialCount;

  /// The colours used for words, inks and answer buttons. Needs at least
  /// two colours.
  final List<StroopColor> palette;

  /// The source of randomness for the words and inks; a new [Random] if
  /// null.
  final Random? random;

  /// How long each word waits for an answer before it counts as missed.
  final Duration responseWindow;

  /// Whether to leave out moving effects, for players who find motion
  /// uncomfortable or distracting. The task has no animation at present, so
  /// this changes nothing yet; any animation added later must be skipped
  /// when it is true.
  final bool reduceMotion;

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
  static const _spokenGap = Duration(milliseconds: 1500);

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
    startWhenShown(_stopwatch);
    // With a screen reader, the word is spoken first: allow for it.
    final window = screenReaderOn(context)
        ? widget.responseWindow * 2
        : widget.responseWindow;
    _timer = Timer(window, () => _answer(null));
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
        data: screenReaderOn(context) ? {screenReaderTrialKey: true} : null,
      ),
    );
    setState(() => _showingStimulus = false);
    // With a screen reader, a longer gap lets the last announcement finish.
    _timer = Timer(screenReaderOn(context) ? _spokenGap : _gap, _next);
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
      child: FitOrScroll(
        child: Column(
          children: [
            TaskProgress(current: index + 1, total: widget.trialCount),
            Expanded(
              child: ShrinkableHeight(
                minHeight: 96,
                child: Center(
                  child: _showingStimulus
                      ? Semantics(
                          label:
                              'The word ${stimulus.word.name} '
                              'in ${stimulus.ink.name} ink',
                          // Announced as each word appears.
                          container: true,
                          liveRegion: true,
                          excludeSemantics: true,

                          child: _Panel(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  stimulus.word.name,
                                  style: theme.textTheme.displayLarge?.copyWith(
                                    color: stimulus.ink.color,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
            _AnswerButtons(
              palette: widget.palette,
              onAnswer: _showingStimulus ? _answer : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// The colour buttons: two by two, or one per row when text is large.
class _AnswerButtons extends StatelessWidget {
  const _AnswerButtons({required this.palette, required this.onAnswer});

  final List<StroopColor> palette;
  final ValueChanged<StroopColor>? onAnswer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.titleLarge;
    final base = style?.fontSize ?? 22;
    final perRow = MediaQuery.textScalerOf(context).scale(base) < base * 1.2
        ? 2
        : 1;

    Widget button(StroopColor c) => OutlinedButton.icon(
      onPressed: onAnswer == null ? null : () => onAnswer!(c),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(64),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      icon: StroopSwatch(colour: c),
      label: Text(c.name, style: style),
    );

    return Column(
      children: [
        for (var i = 0; i < palette.length; i += perRow)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: Row(
              children: [
                for (var j = i; j < i + perRow; j++) ...[
                  if (j > i) const SizedBox(width: 12),
                  Expanded(
                    child: j < palette.length
                        ? button(palette[j])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// The white panel the colour words are shown on, in either theme.
///
/// In the light theme it is a white card with a thin outline. On a dark
/// page a thin light outline would barely show against the white, so the
/// panel sits on a mount of the page's raised colour instead, like a print
/// in a frame.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: StroopColor.background,
        borderRadius: BorderRadius.circular(16),
        border: dark ? null : Border.all(color: theme.colorScheme.outline),
      ),
      child: child,
    );
    if (!dark) return panel;
    return DecoratedBox(
      key: const ValueKey('stroop-mount'),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(padding: const EdgeInsets.all(8), child: panel),
    );
  }
}

/// The dot of colour on each answer button.
///
/// The inks are dark, chosen to read well on the white panel. On a dark page
/// they would nearly vanish (about 2:1), so in the dark theme each dot sits
/// on a small white disc, the same white as the panel: the colour the player
/// matches is exactly the colour of the word.
///
/// It grows with the button's icon size, which an app may tie to the text
/// size, so the dot stays in proportion to the colour's name.
class StroopSwatch extends StatelessWidget {
  /// Creates a swatch for [colour].
  const StroopSwatch({super.key, required this.colour});

  /// The colour shown.
  final StroopColor colour;

  @override
  Widget build(BuildContext context) {
    // 28 beside Material's usual 18 dp button icons.
    final size = (IconTheme.of(context).size ?? 18) + 10;
    if (Theme.of(context).brightness == Brightness.light) {
      return Icon(Icons.circle, color: colour.color, size: size);
    }
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: StroopColor.background,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(Icons.circle, color: colour.color, size: size - 4),
    );
  }
}

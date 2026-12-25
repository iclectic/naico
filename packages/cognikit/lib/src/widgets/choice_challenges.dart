import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../challenges/challenge_question.dart';
import '../challenges/maths_generator.dart';
import '../challenges/patterns_generator.dart';
import '../challenges/rotation.dart';
import '../challenges/words_generator.dart';
import '../models.dart';
import 'task_intro.dart';
import 'trial_interruption.dart';

/// Everyday maths practice: change, shopping totals, splitting a bill and
/// journey times, with four options to choose from.
///
/// There is no time limit. Two right answers in a row move up a level; a
/// wrong answer moves down one. Each trial's condition is the kind of
/// question (`change`, `total`, `split` or `time`) and its [Trial.data]
/// holds `level`, `answer` and `chosen`. The reaction time is recorded for
/// information only.
class EverydayMathsChallenge extends StatelessWidget {
  /// Creates the challenge. [questionCount] must be at least 1.
  const EverydayMathsChallenge({
    super.key,
    required this.onComplete,
    this.questionCount = 8,
    this.initialLevel = 1,
    this.onLevelChanged,
    this.random,
  }) : assert(questionCount > 0, 'questionCount must be at least 1');

  /// The task id its sessions are saved under, the same as
  /// [ChallengeKind.maths].
  static const taskId = 'challenge_maths';

  /// Called once, with the whole session, after the last question.
  final ValueChanged<TaskSession> onComplete;

  /// How many questions to ask, at least 1.
  final int questionCount;

  /// The level to start at, from 1 to 3. Save the last level from
  /// [onLevelChanged] to carry it on.
  final int initialLevel;

  /// Called with the level after every answer.
  final ValueChanged<int>? onLevelChanged;

  /// The source of randomness for the questions; a new [Random] if
  /// null. Pass a seeded one for repeatable questions.
  final Random? random;

  @override
  Widget build(BuildContext context) => ChoiceChallenge(
    taskId: taskId,
    domain: CognitiveDomain.workingMemory,
    title: ChallengeKind.maths.title,
    icon: Icons.calculate,
    instructions:
        'Everyday sums with money and time. Take your time and pick '
        'the answer you think is right. There is no time limit.',
    generatorBuilder: (r) => EverydayMathsGenerator(random: r),
    onComplete: onComplete,
    questionCount: questionCount,
    initialLevel: initialLevel,
    onLevelChanged: onLevelChanged,
    random: random,
  );
}

/// Pattern practice: what comes next in a sequence of numbers or pictures.
///
/// Works like [EverydayMathsChallenge]. Conditions start with `numbers_` or
/// `shapes_` followed by the rule, such as `shapes_arrow_turns`.
class PatternsChallenge extends StatelessWidget {
  /// Creates the challenge. [questionCount] must be at least 1.
  const PatternsChallenge({
    super.key,
    required this.onComplete,
    this.questionCount = 8,
    this.initialLevel = 1,
    this.onLevelChanged,
    this.random,
  }) : assert(questionCount > 0, 'questionCount must be at least 1');

  /// The task id its sessions are saved under, the same as
  /// [ChallengeKind.patterns].
  static const taskId = 'challenge_patterns';

  /// Called once, with the whole session, after the last question.
  final ValueChanged<TaskSession> onComplete;

  /// How many questions to ask, at least 1.
  final int questionCount;

  /// The level to start at, from 1 to 3. Save the last level from
  /// [onLevelChanged] to carry it on.
  final int initialLevel;

  /// Called with the level after every answer.
  final ValueChanged<int>? onLevelChanged;

  /// The source of randomness for the questions; a new [Random] if
  /// null. Pass a seeded one for repeatable questions.
  final Random? random;

  @override
  Widget build(BuildContext context) => ChoiceChallenge(
    taskId: taskId,
    domain: CognitiveDomain.executiveFunction,
    title: ChallengeKind.patterns.title,
    icon: Icons.extension,
    instructions:
        'Look at the numbers or pictures and work out what comes next. '
        'There is no time limit.',
    generatorBuilder: (r) => PatternsGenerator(random: r),
    onComplete: onComplete,
    questionCount: questionCount,
    initialLevel: initialLevel,
    onLevelChanged: onLevelChanged,
    random: random,
  );
}

/// Word practice: the odd one out in a group, or the word that fits two
/// clues.
///
/// Works like [EverydayMathsChallenge]. Conditions are `odd_one_out` or
/// `clue`.
class WordsChallenge extends StatelessWidget {
  /// Creates the challenge. [questionCount] must be at least 1.
  const WordsChallenge({
    super.key,
    required this.onComplete,
    this.questionCount = 8,
    this.initialLevel = 1,
    this.onLevelChanged,
    this.random,
  }) : assert(questionCount > 0, 'questionCount must be at least 1');

  /// The task id its sessions are saved under, the same as
  /// [ChallengeKind.words].
  static const taskId = 'challenge_words';

  /// Called once, with the whole session, after the last question.
  final ValueChanged<TaskSession> onComplete;

  /// How many questions to ask, at least 1.
  final int questionCount;

  /// The level to start at, from 1 to 3. Save the last level from
  /// [onLevelChanged] to carry it on.
  final int initialLevel;

  /// Called with the level after every answer.
  final ValueChanged<int>? onLevelChanged;

  /// The source of randomness for the questions; a new [Random] if
  /// null. Pass a seeded one for repeatable questions.
  final Random? random;

  @override
  Widget build(BuildContext context) => ChoiceChallenge(
    taskId: taskId,
    domain: CognitiveDomain.executiveFunction,
    title: ChallengeKind.words.title,
    icon: Icons.abc,
    instructions:
        'Find the word that does not belong, or the word that fits the '
        'clues. There is no time limit.',
    generatorBuilder: (r) => WordsGenerator(random: r),
    onComplete: onComplete,
    questionCount: questionCount,
    initialLevel: initialLevel,
    onLevelChanged: onLevelChanged,
    random: random,
  );
}

/// A run of untimed four-option questions from a [ChallengeGenerator], with
/// adaptive difficulty and calm feedback. Used by [EverydayMathsChallenge],
/// [PatternsChallenge] and [WordsChallenge].
///
/// The questions are untimed, so leaving the app keeps the question on
/// screen. The reaction time, recorded for information only, leaves out the
/// time away. A brief `inactive` state (a system dialog) is ignored.
class ChoiceChallenge extends StatefulWidget {
  /// Creates the challenge. [questionCount] must be at least 1.
  const ChoiceChallenge({
    super.key,
    required this.taskId,
    required this.domain,
    required this.title,
    required this.instructions,
    required this.generatorBuilder,
    required this.onComplete,
    this.icon,
    this.questionCount = 8,
    this.initialLevel = 1,
    this.onLevelChanged,
    this.random,
  }) : assert(questionCount > 0, 'questionCount must be at least 1');

  /// The task id the session is saved under.
  final String taskId;

  /// The broad area recorded with the session.
  final CognitiveDomain domain;

  /// The title shown on the introduction screen.
  final String title;

  /// What to do, shown on the introduction screen before the first
  /// question.
  final String instructions;

  /// An optional icon shown with [title] on the introduction screen.
  final IconData? icon;

  /// Makes the question generator, given the [Random] to use. Called once.
  final ChallengeGenerator Function(Random random) generatorBuilder;

  /// Called once, with the whole session, after the last question.
  final ValueChanged<TaskSession> onComplete;

  /// How many questions to ask, at least 1.
  final int questionCount;

  /// The level to start at, kept between 1 and the generator's
  /// [ChallengeGenerator.maxLevel].
  final int initialLevel;

  /// Called with the level after every answer.
  final ValueChanged<int>? onLevelChanged;

  /// The source of randomness passed to [generatorBuilder]; a new [Random]
  /// if null.
  final Random? random;

  @override
  State<ChoiceChallenge> createState() => _ChoiceChallengeState();
}

enum _Phase { intro, question, feedback }

class _ChoiceChallengeState extends State<ChoiceChallenge>
    with WidgetsBindingObserver, TrialInterruption<ChoiceChallenge> {
  late final ChallengeGenerator _generator = widget.generatorBuilder(
    widget.random ?? Random(),
  );
  late final ChallengeDifficulty _difficulty = ChallengeDifficulty(
    level: widget.initialLevel,
    maxLevel: _generator.maxLevel,
  );
  final _stopwatch = Stopwatch();
  final _trials = <Trial>[];
  late DateTime _startedAt;
  _Phase _phase = _Phase.intro;
  ChallengeQuestion? _question;
  int? _chosen;
  bool _completed = false;

  @override
  bool get trialsRunning => _phase != _Phase.intro && !_completed;

  @override
  bool get ignoresInactive => true;

  @override
  void interruptTrial() {
    // The question stays; only the time away is left out.
    _stopwatch.stop();
  }

  @override
  void resumeTrial() {
    if (_phase == _Phase.question) _stopwatch.start();
  }

  void _start() {
    _startedAt = DateTime.now();
    _ask();
  }

  void _ask() {
    setState(() {
      _question = _generator.next(_difficulty.level);
      _chosen = null;
      _phase = _Phase.question;
    });
    startWhenShown(_stopwatch);
  }

  void _answer(int index) {
    final q = _question;
    if (_phase != _Phase.question || q == null) return;
    _stopwatch.stop();
    final correct = index == q.correctIndex;
    _trials.add(
      Trial(
        correct: correct,
        reactionTime: _stopwatch.elapsed,
        condition: q.kind,
        data: {
          'level': q.level,
          'answer': q.answer,
          'chosen': q.options[index],
        },
      ),
    );
    final level = _difficulty.record(correct: correct);
    widget.onLevelChanged?.call(level);
    setState(() {
      _chosen = index;
      _phase = _Phase.feedback;
    });
  }

  void _next() {
    if (_completed || _phase != _Phase.feedback) return;
    if (_trials.length < widget.questionCount) {
      _ask();
      return;
    }
    _completed = true;
    widget.onComplete(
      TaskSession(
        taskId: widget.taskId,
        domain: widget.domain,
        startedAt: _startedAt,
        trials: _trials,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.intro) {
      return TaskIntro(
        title: widget.title,
        icon: widget.icon,
        instructions: widget.instructions,
        onStart: _start,
      );
    }
    final theme = Theme.of(context);
    final q = _question;
    if (q == null) return const SizedBox.shrink();
    final answered = _phase == _Phase.feedback;
    final current = answered ? _trials.length : _trials.length + 1;
    final last = _trials.length >= widget.questionCount;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: TaskProgress(
                  current: current,
                  total: widget.questionCount,
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                container: true,
                header: true,
                child: Text(q.prompt, style: theme.textTheme.headlineSmall),
              ),

              if (q.sequence case final seq?) ...[
                const SizedBox(height: 16),
                _FigureSequence(figures: seq),
              ],
              const SizedBox(height: 24),
              for (var i = 0; i < q.options.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _OptionButton(
                    label: q.options[i],
                    figure: q.optionFigures?[i],
                    onPressed: answered ? null : () => _answer(i),
                    mark: !answered
                        ? null
                        : i == q.correctIndex
                        ? Icons.check_circle
                        : i == _chosen
                        ? Icons.radio_button_checked
                        : null,
                  ),
                ),
              if (answered) ...[
                const SizedBox(height: 8),
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(
                    [
                      _chosen == q.correctIndex
                          ? 'Right.'
                          : 'Not this time. It was ${q.answerInSentence}.',
                      ?q.explanation,
                    ].join(' '),
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _next,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                  ),
                  child: Text(last ? 'Finish' : 'Next'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.onPressed,
    this.figure,
    this.mark,
  });

  final String label;
  final ShapeFigure? figure;
  final VoidCallback? onPressed;
  final IconData? mark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(64),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        alignment: Alignment.centerLeft,
      ),
      child: Row(
        children: [
          if (figure case final f?) ...[
            ShapeFigureIcon(figure: f, excludeLabel: true),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (mark != null) Icon(mark, color: theme.colorScheme.primary),
        ],
      ),
    );
  }
}

class _FigureSequence extends StatelessWidget {
  const _FigureSequence({required this.figures});

  final List<ShapeFigure> figures;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 18);
    Widget cell(Widget icon, String label) => SizedBox(
      width: 104,
      child: Column(
        children: [
          icon,
          Text(label, style: style, textAlign: TextAlign.center),
        ],
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 12,
      children: [
        for (final f in figures)
          cell(ShapeFigureIcon(figure: f, excludeLabel: true), f.label),
        cell(
          SizedBox(
            width: 64,
            height: 64,
            child: Center(
              child: Text('?', style: Theme.of(context).textTheme.displaySmall),
            ),
          ),
          'next',
        ),
      ],
    );
  }
}

/// Draws a [ShapeFigure] as an icon in a 64 by 64 box.
class ShapeFigureIcon extends StatelessWidget {
  /// Creates an icon for [figure].
  const ShapeFigureIcon({
    super.key,
    required this.figure,
    this.excludeLabel = false,
  });

  /// The figure to draw.
  final ShapeFigure figure;

  /// Leave out the screen reader label, when the text is shown beside it.
  final bool excludeLabel;

  /// The colour for each [ShapeColour] on light backgrounds.
  static const colours = {
    ShapeColour.blue: Color(0xFF1565C0),
    ShapeColour.orange: Color(0xFFE65100),
    ShapeColour.purple: Color(0xFF6A1B9A),
    ShapeColour.green: Color(0xFF2E7D32),
  };

  /// Lighter versions for dark backgrounds, so every shape stands out
  /// (at least 3:1) and the four colours stay easy to tell apart.
  static const darkColours = {
    ShapeColour.blue: Color(0xFF90CAF9),
    ShapeColour.orange: Color(0xFFFFB74D),
    ShapeColour.purple: Color(0xFFCE93D8),
    ShapeColour.green: Color(0xFFA5D6A7),
  };

  /// The colours for [brightness].
  static Map<ShapeColour, Color> coloursFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkColours : colours;

  /// The icon size, in logical pixels, for each [ShapeSize].
  static const sizes = {
    ShapeSize.small: 28.0,
    ShapeSize.medium: 42.0,
    ShapeSize.large: 60.0,
  };

  @override
  Widget build(BuildContext context) {
    final colour = coloursFor(Theme.of(context).brightness)[figure.colour]!;
    final icon = switch (figure.kind) {
      ShapeKind.circle => Icons.circle,
      ShapeKind.square => Icons.square,
      ShapeKind.triangle => null,
      ShapeKind.arrow => Icons.arrow_upward,
    };
    final drawn = SizedBox(
      width: 64,
      height: 64,
      child: Center(
        child: RotatedBox(
          quarterTurns: figure.kind == ShapeKind.arrow ? figure.turns : 0,
          child: icon == null
              ? _FilledTriangle(size: sizes[figure.size]!, color: colour)
              : Icon(icon, size: sizes[figure.size], color: colour),
        ),
      ),
    );
    return excludeLabel
        ? ExcludeSemantics(child: drawn)
        : Semantics(label: figure.label, child: drawn);
  }
}

/// A filled triangle pointing up, drawn to match the filled circle and
/// square icons at the same [size].
class _FilledTriangle extends StatelessWidget {
  const _FilledTriangle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _TrianglePainter(color)),
  );
}

class _TrianglePainter extends CustomPainter {
  _TrianglePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // The filled icons leave a margin of about a twelfth of their box.
    final m = size.width / 12;
    final path = Path()
      ..moveTo(size.width / 2, m)
      ..lineTo(size.width - m, size.height - m * 1.5)
      ..lineTo(m, size.height - m * 1.5)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TrianglePainter old) => old.color != color;
}

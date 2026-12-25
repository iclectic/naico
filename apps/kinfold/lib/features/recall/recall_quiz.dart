import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/heading.dart';
import '../games/exercise_exit_guard.dart';
import '../settings/settings_scope.dart';
import '../../clock.dart';

/// One multiple-choice recall question about a [source] item (a photo
/// memory, a story, ...).
class RecallQuestion<T> {
  const RecallQuestion({
    required this.source,
    required this.kind,
    required this.prompt,
    required this.options,
    required this.answer,
  });

  final T source;

  /// What is being recalled, e.g. `who`, `where`, `when`. Stored as the
  /// trial's condition so trends can be split by question type later.
  final String kind;
  final String prompt;
  final List<String> options;
  final String answer;
}

/// Plays through recall questions and reports a [TaskSession].
///
/// Every answer, right or wrong, is followed by [revealBuilder]: the story
/// behind the question. The point is reminiscence, not a test to fail.
class RecallQuizView<T> extends StatefulWidget {
  const RecallQuizView({
    super.key,
    required this.taskId,
    required this.domain,
    required this.questions,
    required this.onComplete,
    required this.revealBuilder,
    this.headerBuilder,
    this.emptyMessage = 'There is nothing to ask about yet.',
    this.onSkip,
  });

  /// With nothing to ask, a Continue button calls this (in a session).
  final VoidCallback? onSkip;

  final String taskId;
  final CognitiveDomain domain;
  final List<RecallQuestion<T>> questions;
  final ValueChanged<TaskSession> onComplete;
  final Widget Function(BuildContext, RecallQuestion<T>, bool correct)
  revealBuilder;
  final Widget Function(BuildContext, RecallQuestion<T>)? headerBuilder;
  final String emptyMessage;

  @override
  State<RecallQuizView<T>> createState() => _RecallQuizViewState<T>();
}

class _RecallQuizViewState<T> extends State<RecallQuizView<T>>
    with WidgetsBindingObserver
    implements ExerciseInProgress {
  final _stopwatch = Stopwatch()..start();
  final _trials = <Trial>[];
  final DateTime _startedAt = AppClock.now();
  String? _chosen;
  bool _finished = false;

  /// Asked about before back leaves part-way: answers are saved at the end.
  @override
  bool get inProgress => _questions.isNotEmpty && !_finished;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Time spent away from the app (a phone call, another app) is not part
  /// of the answer time, so the clock pauses until the player is back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _stopwatch.stop();
    } else if (_chosen == null && !_held) {
      _stopwatch.start();
    }
  }

  /// True while "Stop this exercise?" is asked: that time is not part of
  /// the answer either.
  var _held = false;

  @override
  void hold() {
    _held = true;
    _stopwatch.stop();
  }

  @override
  void release() {
    _held = false;
    if (_chosen == null) _stopwatch.start();
  }

  List<RecallQuestion<T>> get _questions => widget.questions;

  void _choose(RecallQuestion<T> question, String option) {
    if (_chosen != null) return;
    _stopwatch.stop();
    setState(() {
      _chosen = option;
      _trials.add(
        Trial(
          correct: option == question.answer,
          reactionTime: _stopwatch.elapsed,
          condition: question.kind,
        ),
      );
    });
  }

  void _next() {
    if (_finished) return;
    if (_trials.length >= _questions.length) {
      // A second press while the result screen opens must not save twice.
      _finished = true;
      widget.onComplete(
        TaskSession(
          taskId: widget.taskId,
          domain: widget.domain,
          startedAt: _startedAt,
          trials: _trials,
        ),
      );
      return;
    }
    setState(() => _chosen = null);
    _stopwatch
      ..reset()
      ..start();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_questions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.emptyMessage,
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              if (widget.onSkip case final skip?) ...[
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: skip,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(160, 56),
                  ),
                  child: const Text('Continue'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // While showing feedback, the question just answered is the last trial.
    final answered = _chosen != null;
    final index = answered ? _trials.length - 1 : _trials.length;
    final question = _questions[index];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TaskProgress(current: index + 1, total: _questions.length),
        const SizedBox(height: 12),
        if (widget.headerBuilder case final header?) ...[
          header(context, question),
          const SizedBox(height: 20),
        ],
        Heading(question.prompt, style: theme.textTheme.headlineSmall),

        const SizedBox(height: 16),
        for (final option in question.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _OptionButton(
              label: option,
              state: !answered
                  ? _OptionState.idle
                  : option == question.answer
                  ? _OptionState.correct
                  : option == _chosen
                  ? _OptionState.chosenWrong
                  : _OptionState.disabled,
              onPressed: () => _choose(question, option),
            ),
          ),
        if (answered) ...[
          widget.revealBuilder(context, question, _chosen == question.answer),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _next,
            child: Text(
              _trials.length >= _questions.length ? 'Finish' : 'Next',
            ),
          ),
        ],
      ],
    );
  }
}

/// A gentle card for the story behind a question.
class RevealCard extends StatelessWidget {
  const RevealCard({
    super.key,
    required this.headline,
    required this.body,
    this.footer,
  });

  final String headline;
  final String body;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // One node, announced as a whole when it appears.
    return MergeSemantics(
      child: Semantics(
        liveRegion: true,
        child: Card(
          semanticContainer: false,
          color: theme.colorScheme.secondaryContainer,

          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(headline, style: theme.textTheme.titleLarge),
                if (body.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(body, style: theme.textTheme.bodyLarge),
                ],
                if (footer != null) ...[
                  const SizedBox(height: 8),
                  Text(footer!, style: theme.textTheme.bodyMedium),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _OptionState { idle, correct, chosenWrong, disabled }

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.state,
    required this.onPressed,
  });

  final String label;
  final _OptionState state;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, icon, semantic) = switch (state) {
      _OptionState.correct => (
        scheme.primaryContainer,
        Icons.check_circle,
        'correct answer',
      ),
      _OptionState.chosenWrong => (
        scheme.surfaceContainerHighest,
        Icons.info,
        'your answer',
      ),
      _ => (null, null, null),
    };
    return Semantics(
      hint: semantic,
      child: OutlinedButton(
        // Answered options stay readable (not greyed out) but do nothing.
        onPressed: state == _OptionState.idle ? onPressed : () {},
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          minimumSize: const Size.fromHeight(64),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.titleLarge),
            ),
            if (icon != null) Icon(icon, size: scaledIconSize(context, 28)),
          ],
        ),
      ),
    );
  }
}

/// Builds answer options: the answer plus up to [count] - 1 distinct
/// distractors, shuffled. Null when no distractor is available.
List<String>? buildOptions(
  String answer,
  Iterable<String> candidates,
  Random random, {
  int count = 3,
}) {
  // Case-insensitive de-duplication; sorted first so results depend only on
  // the random seed, not on input order.
  final byKey = <String, String>{};
  for (final c in candidates.map((c) => c.trim())) {
    final key = c.toLowerCase();
    if (c.isNotEmpty && key != answer.trim().toLowerCase()) {
      byKey.putIfAbsent(key, () => c);
    }
  }
  final distractors = byKey.values.toList()
    ..sort()
    ..shuffle(random);
  if (distractors.isEmpty) return null;
  return [answer, ...distractors.take(count - 1)]..shuffle(random);
}

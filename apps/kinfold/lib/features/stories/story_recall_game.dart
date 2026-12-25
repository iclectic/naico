import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/family_memory.dart';
import '../../data/story.dart';
import '../recall/recall_quiz.dart';
import 'story_quiz.dart';
import '../../clock.dart';

/// Delayed recall of details from the player's own earlier stories.
class StoryRecallGame extends StatefulWidget {
  const StoryRecallGame({
    super.key,
    required this.stories,
    required this.onComplete,
    this.memories = const [],
    this.questionCount = 4,
    this.random,
    this.onSkip,
  });

  static const taskId = 'story_recall';

  /// Shown when there are stories from earlier days, but too few to make
  /// up wrong answers from.
  static const needsAnotherText =
      'Story Recall makes up its choices from your other stories, so it '
      'needs at least one more. Tell another story on Today, then come back '
      'the day after.';

  final List<Story> stories;

  /// Family names make plausible wrong answers for "who" questions.
  final List<FamilyMemory> memories;
  final ValueChanged<TaskSession> onComplete;
  final int questionCount;
  final Random? random;

  /// See [RecallQuizView.onSkip].
  final VoidCallback? onSkip;

  @override
  State<StoryRecallGame> createState() => _StoryRecallGameState();
}

class _StoryRecallGameState extends State<StoryRecallGame> {
  late final _questions = StoryQuizGenerator(widget.random ?? Random()).build(
    widget.stories,
    count: widget.questionCount,
    // Family names make good wrong answers. Family photo places do not:
    // they are worded for the player ("your living room") while stories are
    // in the player's own words ("my kitchen"), which would give it away.
    extraNames: widget.memories.map((m) => m.personName),
  );

  @override
  Widget build(BuildContext context) => RecallQuizView<Story>(
    onSkip: widget.onSkip,
    taskId: StoryRecallGame.taskId,
    domain: CognitiveDomain.episodicMemory,
    questions: _questions,
    onComplete: widget.onComplete,
    emptyMessage:
        widget.stories.any((s) {
          final now = AppClock.now();
          return s.toldAt.year == now.year &&
              s.toldAt.month == now.month &&
              s.toldAt.day == now.day;
        })
        ? 'You told a story today. Come back tomorrow to see how much you '
              'remember.'
        // Told on earlier days, but too few to make up choices from.
        : StoryQuizGenerator(Random()).eligible(widget.stories).isNotEmpty
        ? StoryRecallGame.needsAnotherText
        : 'Tell a story on the Today screen. Tomorrow, come back here to '
              'see how much you remember.',
    revealBuilder: (context, q, correct) => RevealCard(
      headline: correct
          ? 'You remembered!'
          : q.kind == 'which'
          ? 'It was "${q.answer}".'
          : 'It was ${q.answer}.',
      body: q.source.text,
      footer: [
        '"${q.source.title}"',
        q.source.who,
        q.source.where,
      ].where((s) => s.trim().isNotEmpty).join(', '),
    ),
  );
}

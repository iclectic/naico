import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/family_memory.dart';
import '../../widgets/memory_photo.dart';
import '../recall/recall_quiz.dart';
import 'memory_quiz.dart';

/// Recall questions about the player's own family photos.
class MemoryLaneGame extends StatefulWidget {
  const MemoryLaneGame({
    super.key,
    required this.memories,
    required this.onComplete,
    this.questionCount = 5,
    this.random,
    this.onSkip,
  });

  static const taskId = 'memory_lane';

  /// Shown when there are family photos, but too few to make up wrong
  /// answers from.
  static const needsAnotherText =
      'Memory Lane makes up its choices from your other family photos, so '
      'it needs at least one more. Add another in Family photos and '
      'stories, under Exercises.';

  final List<FamilyMemory> memories;
  final ValueChanged<TaskSession> onComplete;
  final int questionCount;
  final Random? random;

  /// See [RecallQuizView.onSkip].
  final VoidCallback? onSkip;

  @override
  State<MemoryLaneGame> createState() => _MemoryLaneGameState();
}

class _MemoryLaneGameState extends State<MemoryLaneGame> {
  // Built once, so rebuilds never reshuffle the questions mid-game.
  late final _questions = MemoryQuizGenerator(widget.random ?? Random())
      .build(widget.memories, count: widget.questionCount);

  @override
  Widget build(BuildContext context) => RecallQuizView<FamilyMemory>(
    onSkip: widget.onSkip,
    taskId: MemoryLaneGame.taskId,
    domain: CognitiveDomain.episodicMemory,
    questions: _questions,
    onComplete: widget.onComplete,
    emptyMessage: widget.memories.isNotEmpty
        ? MemoryLaneGame.needsAnotherText
        : 'Ask a family member to add a family photo in Family photos and stories, '
              'under Exercises, to start '
              'playing Memory Lane.',
    // The question says what is known; the label must not give the answer.
    headerBuilder: (context, q) =>
        MemoryPhoto(memory: q.source, label: 'The photo for this question'),

    revealBuilder: (context, q, correct) => RevealCard(
      headline: correct
          ? 'Yes! That\'s ${q.source.whoLine}.'
          : 'It was ${q.answer}.',
      body: q.source.caption.trim(),
      footer: q.source.sharedBy,
    ),
  );
}

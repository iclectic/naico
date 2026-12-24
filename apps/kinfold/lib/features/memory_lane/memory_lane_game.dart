import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/family_memory.dart';
import '../../widgets/memory_photo.dart';
import 'memory_quiz.dart';

/// Recall questions about the player's own family photos.
///
/// Every answer, right or wrong, is followed by the story behind the photo:
/// the point is reminiscence and conversation, not a test to fail.
class MemoryLaneGame extends StatefulWidget {
  const MemoryLaneGame({
    super.key,
    required this.memories,
    required this.onComplete,
    this.questionCount = 5,
    this.random,
  });

  static const taskId = 'memory_lane';

  final List<FamilyMemory> memories;
  final ValueChanged<TaskSession> onComplete;
  final int questionCount;
  final Random? random;

  @override
  State<MemoryLaneGame> createState() => _MemoryLaneGameState();
}

class _MemoryLaneGameState extends State<MemoryLaneGame> {
  late final List<MemoryQuestion> _questions = MemoryQuizGenerator(
    widget.random ?? Random(),
  ).build(widget.memories, count: widget.questionCount);
  final _stopwatch = Stopwatch();
  final _trials = <Trial>[];
  final DateTime _startedAt = DateTime.now();
  String? _chosen;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
  }

  MemoryQuestion get _current =>
      _questions[_trials.length.clamp(0, _questions.length - 1)];

  void _choose(String option) {
    if (_chosen != null) return;
    _stopwatch.stop();
    setState(() {
      _chosen = option;
      _trials.add(
        Trial(
          correct: option == _current.answer,
          reactionTime: _stopwatch.elapsed,
          condition: _current.kind.name,
        ),
      );
    });
  }

  void _next() {
    if (_trials.length >= _questions.length) {
      widget.onComplete(
        TaskSession(
          taskId: MemoryLaneGame.taskId,
          domain: CognitiveDomain.episodicMemory,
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
          child: Text(
            'Ask a family member to add at least two memories to start '
            'playing Memory Lane.',
            style: theme.textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    // While showing feedback, the question just answered is the last trial.
    final question = _chosen != null
        ? _questions[_trials.length - 1]
        : _current;
    final answeredRight = _chosen == question.answer;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TaskProgress(
          current: _chosen != null ? _trials.length : _trials.length + 1,
          total: _questions.length,
        ),
        const SizedBox(height: 12),
        MemoryPhoto(memory: question.memory),
        const SizedBox(height: 20),
        Text(question.prompt, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 16),
        for (final option in question.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _OptionButton(
              label: option,
              state: _chosen == null
                  ? _OptionState.idle
                  : option == question.answer
                  ? _OptionState.correct
                  : option == _chosen
                  ? _OptionState.chosenWrong
                  : _OptionState.disabled,
              onPressed: () => _choose(option),
            ),
          ),
        if (_chosen != null) ...[
          Card(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    answeredRight
                        ? 'Yes! That\'s ${question.memory.personName}, '
                              '${question.memory.relationship}.'
                        : 'It was ${question.answer}.',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    question.memory.caption,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Shared by ${question.memory.addedBy}',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _next,
            child: Text(
              _trials.length >= _questions.length ? 'Finish' : 'Next photo',
            ),
          ),
        ],
      ],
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
    final (background, icon) = switch (state) {
      _OptionState.correct => (scheme.primaryContainer, Icons.check_circle),
      _OptionState.chosenWrong => (scheme.surfaceContainerHighest, Icons.info),
      _ => (null, null),
    };
    return OutlinedButton(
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
          if (icon != null) Icon(icon, size: 28),
        ],
      ),
    );
  }
}

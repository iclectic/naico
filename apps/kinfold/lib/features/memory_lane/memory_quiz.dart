import 'dart:math';

import '../../data/family_memory.dart';

enum QuestionKind { who, where, when }

class MemoryQuestion {
  const MemoryQuestion({
    required this.memory,
    required this.kind,
    required this.prompt,
    required this.options,
    required this.answer,
  });

  final FamilyMemory memory;
  final QuestionKind kind;
  final String prompt;
  final List<String> options;
  final String answer;
}

/// Turns family memories into multiple-choice recall questions.
///
/// Wrong options come from the family's *other* memories where possible, so
/// they are plausible (real names, real places) rather than obvious fakes.
class MemoryQuizGenerator {
  MemoryQuizGenerator(this._random, {this.optionCount = 3});

  final Random _random;
  final int optionCount;

  List<MemoryQuestion> build(List<FamilyMemory> memories, {int count = 5}) {
    if (memories.isEmpty) return const [];
    final pool = [...memories]..shuffle(_random);
    final questions = <MemoryQuestion>[];
    for (var i = 0; questions.length < count && i < count * 3; i++) {
      final memory = pool[i % pool.length];
      final kinds = [...QuestionKind.values]..shuffle(_random);
      for (final kind in kinds) {
        final q = _question(memory, kind, memories);
        if (q != null) {
          questions.add(q);
          break;
        }
      }
    }
    return questions;
  }

  MemoryQuestion? _question(
    FamilyMemory memory,
    QuestionKind kind,
    List<FamilyMemory> all,
  ) {
    final (prompt, answer, candidates) = switch (kind) {
      QuestionKind.who => (
        'Who is in this photo from ${memory.place}?',
        memory.personName,
        all.map((m) => m.personName),
      ),
      QuestionKind.where => (
        'Where was this photo of ${memory.personName} taken?',
        memory.place,
        all.map((m) => m.place),
      ),
      QuestionKind.when => (
        'Around what year was this photo of ${memory.personName} taken?',
        '${memory.year}',
        _nearbyYears(memory.year),
      ),
    };

    final distractors = candidates.toSet().where((c) => c != answer).toList()
      ..shuffle(_random);
    if (distractors.isEmpty) return null;

    final options = [answer, ...distractors.take(optionCount - 1)]
      ..shuffle(_random);
    return MemoryQuestion(
      memory: memory,
      kind: kind,
      prompt: prompt,
      options: options,
      answer: answer,
    );
  }

  /// Years far enough apart to be fair, near enough to need real recall.
  Iterable<String> _nearbyYears(int year) => [-10, -6, -3, 3, 6, 10]
      .map((d) => year + d)
      .where((y) => y <= DateTime.now().year)
      .map((y) => '$y');
}

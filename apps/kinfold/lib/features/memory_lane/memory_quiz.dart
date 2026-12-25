import 'dart:math';

import '../../data/family_memory.dart';
import '../recall/recall_quiz.dart';
import '../../clock.dart';

typedef MemoryQuestion = RecallQuestion<FamilyMemory>;

/// Turns family memories into "who, where, when" recall questions.
///
/// Wrong options come from the family's *other* memories where possible, so
/// they are plausible (real names, real places) rather than obvious fakes.
class MemoryQuizGenerator {
  MemoryQuizGenerator(this._random, {this.optionCount = 3});

  static const kinds = ['who', 'where', 'when'];

  final Random _random;
  final int optionCount;

  List<MemoryQuestion> build(List<FamilyMemory> memories, {int count = 5}) {
    if (memories.isEmpty) return const [];
    final pool = [...memories]..shuffle(_random);
    final questions = <MemoryQuestion>[];
    for (var i = 0; questions.length < count && i < count * 3; i++) {
      final memory = pool[i % pool.length];
      for (final kind in [...kinds]..shuffle(_random)) {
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
    String kind,
    List<FamilyMemory> all,
  ) {
    // Only the person's name is needed when a photo is added: never ask
    // about a place or year that was left blank.
    final place = memory.place.trim();
    if (kind == 'where' && place.isEmpty) return null;
    if (kind == 'when' && memory.year <= 0) return null;
    final (prompt, answer, candidates) = switch (kind) {
      'who' => (
        place.isEmpty
            ? 'Who is in this photo?'
            : 'Who is in this photo from $place?',
        memory.personName,
        all.map((m) => m.personName),
      ),
      'where' => (
        'Where was this photo of ${memory.personName} taken?',
        place,
        all.map((m) => m.place),
      ),
      _ => (
        'Around what year was this photo of ${memory.personName} taken?',
        '${memory.year}',
        _nearbyYears(memory.year),
      ),
    };
    final options = buildOptions(
      answer,
      candidates,
      _random,
      count: optionCount,
    );
    if (options == null) return null;
    return MemoryQuestion(
      source: memory,
      kind: kind,
      prompt: prompt,
      options: options,
      answer: answer,
    );
  }

  /// Years far enough apart to be fair, near enough to need real recall.
  Iterable<String> _nearbyYears(int year) => [-10, -6, -3, 3, 6, 10]
      .map((d) => year + d)
      .where((y) => y <= AppClock.now().year)
      .map((y) => '$y');
}

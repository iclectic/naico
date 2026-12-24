import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/features/memory_lane/memory_quiz.dart';

void main() {
  test('builds the requested number of well-formed questions', () {
    for (var seed = 0; seed < 25; seed++) {
      final questions = MemoryQuizGenerator(Random(seed))
          .build(demoMemories, count: 5);
      expect(questions, hasLength(5));
      for (final q in questions) {
        expect(q.options, contains(q.answer));
        expect(q.options.toSet(), hasLength(q.options.length));
        expect(q.options.length, inInclusiveRange(2, 3));
      }
    }
  });

  test('skips question kinds with no plausible wrong answers', () {
    const only = FamilyMemory(
      id: 'x',
      personName: 'Ada',
      relationship: 'your friend',
      place: 'Leeds',
      year: 1970,
      caption: '',
      addedBy: 'Ada',
    );
    // With one memory there are no other names or places to choose from,
    // so every question must be about the year.
    final questions = MemoryQuizGenerator(Random(1)).build([only], count: 3);
    expect(questions, hasLength(3));
    expect(questions.every((q) => q.kind == QuestionKind.when), isTrue);
  });

  test('returns nothing without memories', () {
    expect(MemoryQuizGenerator(Random(1)).build([]), isEmpty);
  });
}

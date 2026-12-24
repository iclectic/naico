import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/memory_lane/memory_quiz.dart';
import 'package:kinfold/features/recall/recall_quiz.dart';
import 'package:kinfold/features/stories/story_quiz.dart';

String _describe(RecallQuestion<Object?> q) =>
    '${q.kind}|${q.prompt}|${q.answer}|${q.options.join(',')}';

Story _story(String id, DateTime at, {String? who, String? where}) => Story(
  id: id,
  toldAt: at,
  title: 'Story $id',
  text: 'Text $id',
  who: who ?? 'Who $id',
  where: where ?? 'Where $id',
);

void main() {
  group('buildOptions', () {
    test('null when there is no distractor', () {
      expect(buildOptions('Ada', const [], Random(1)), isNull);
      expect(
        buildOptions('Ada', ['ada', ' ADA ', '', '  '], Random(1)),
        isNull,
      );
    });

    test('de-duplicates case-insensitively and trims', () {
      final options = buildOptions(
        'Ada',
        [' Grace', 'grace', 'GRACE ', 'Tunde'],
        Random(1),
        count: 5,
      )!;
      expect(options, hasLength(3));
      expect(options, contains('Ada'));
      expect(options.map((o) => o.toLowerCase()).toSet(), hasLength(3));
      expect(options.every((o) => o == o.trim()), isTrue);
    });

    test('caps the option count', () {
      final names = [for (var i = 0; i < 20; i++) 'Name $i'];
      for (final count in [2, 3, 4]) {
        final options = buildOptions('Ada', names, Random(2), count: count)!;
        expect(options, hasLength(count));
        expect(options, contains('Ada'));
      }
    });

    test('result depends only on the seed, not on candidate order', () {
      final names = ['Grace', 'Tunde', 'Samuel', 'Amara', 'Kemi'];
      final a = buildOptions('Ada', names, Random(9));
      final b = buildOptions('Ada', names.reversed, Random(9));
      expect(a, b);
    });
  });

  group('MemoryQuizGenerator', () {
    test('is deterministic for a seed', () {
      for (var seed = 0; seed < 10; seed++) {
        final a = MemoryQuizGenerator(Random(seed)).build(demoMemories);
        final b = MemoryQuizGenerator(Random(seed)).build(demoMemories);
        expect(a.map(_describe), b.map(_describe));
      }
    });

    test('reordered input still gives well-formed questions', () {
      final a = MemoryQuizGenerator(Random(4)).build(demoMemories);
      final b = MemoryQuizGenerator(Random(4))
          .build(demoMemories.reversed.toList());
      // The pool is shuffled from the given order, so the memories picked
      // may differ, but every question must still be well formed.
      for (final q in [...a, ...b]) {
        expect(q.options, contains(q.answer));
      }
    });

    test('answers match the source memory for each kind', () {
      final questions = MemoryQuizGenerator(Random(5))
          .build(demoMemories, count: 15);
      expect(questions, hasLength(15));
      for (final q in questions) {
        final expected = switch (q.kind) {
          'who' => q.source.personName,
          'where' => q.source.place,
          'when' => '${q.source.year}',
          _ => fail('unexpected kind ${q.kind}'),
        };
        expect(q.answer, expected);
      }
    });

    test('year distractors are never in the future', () {
      final thisYear = DateTime.now().year;
      final recent = FamilyMemory(
        id: 'r',
        personName: 'Ada',
        relationship: 'you',
        place: 'Leeds',
        year: thisYear,
        caption: '',
        addedBy: 'Ada',
      );
      final questions = MemoryQuizGenerator(Random(1)).build([recent]);
      for (final q in questions) {
        expect(q.kind, 'when');
        for (final o in q.options) {
          expect(int.parse(o), lessThanOrEqualTo(thisYear));
        }
      }
    });

    test('respects optionCount', () {
      final questions = MemoryQuizGenerator(
        Random(3),
        optionCount: 2,
      ).build(demoMemories);
      expect(questions.every((q) => q.options.length == 2), isTrue);
    });

    test('count 0 gives no questions', () {
      expect(
        MemoryQuizGenerator(Random(1)).build(demoMemories, count: 0),
        isEmpty,
      );
    });
  });

  group('StoryQuizGenerator', () {
    final now = DateTime(2026, 3, 1, 10);

    test('is deterministic for a seed and a fixed now', () {
      final stories = demoStories(now: now);
      for (var seed = 0; seed < 10; seed++) {
        List<String> run() => StoryQuizGenerator(
          Random(seed),
          now: now,
        ).build(stories, extraNames: ['Tunde']).map(_describe).toList();
        expect(run(), run());
      }
    });

    test('eligible sorts newest first and works across month ends', () {
      final stories = [
        _story('jan', DateTime(2026, 1, 31, 9)),
        _story('feb', DateTime(2026, 2, 28, 23, 59)), // "yesterday"
        _story('today', DateTime(2026, 3, 1, 0, 1)),
        _story('future', DateTime(2026, 3, 5)),
      ];
      final eligible = StoryQuizGenerator(
        Random(1),
        now: now,
      ).eligible(stories);
      expect(eligible.map((s) => s.id), ['feb', 'jan']);
    });

    test('only asks about the most recent stories', () {
      final stories = [
        for (var d = 1; d <= 20; d++)
          _story('d$d', DateTime(2026, 3, 1 - d, 12)),
      ];
      final questions = StoryQuizGenerator(
        Random(2),
        now: now,
        recentLimit: 3,
      ).build(stories, count: 30);
      expect(
        questions.map((q) => q.source.id).toSet(),
        everyElement(isIn(['d1', 'd2', 'd3'])),
      );
    });

    test('a single earlier story can still be asked about using extra '
        'names and places', () {
      final only = [_story('a', DateTime(2026, 2, 27))];
      expect(StoryQuizGenerator(Random(1), now: now).build(only), isEmpty);
      final questions = StoryQuizGenerator(
        Random(1),
        now: now,
      ).build(only, count: 6, extraNames: ['Tunde'], extraPlaces: ['Lagos']);
      expect(questions, hasLength(6));
      expect(questions.map((q) => q.kind).toSet(), {'who', 'where'});
    });

    test('prompts say when the story was told', () {
      final stories = demoStories(now: now);
      final questions = StoryQuizGenerator(
        Random(3),
        now: now,
      ).build(stories, count: 8);
      for (final q in questions) {
        expect(q.prompt, contains(toldPhrase(q.source.toldAt, now)));
      }
    });
  });

  group('toldPhrase', () {
    test('handles month and year boundaries', () {
      final newYear = DateTime(2027, 1, 1, 9);
      expect(toldPhrase(DateTime(2026, 12, 31, 23), newYear), 'yesterday');
      expect(
        toldPhrase(DateTime(2026, 12, 29), newYear),
        'on Tuesday', // 29 Dec 2026 is a Tuesday
      );
      expect(toldPhrase(DateTime(2026, 12, 25), newYear), 'on 25 December');
      expect(
        toldPhrase(DateTime(2028, 2, 28), DateTime(2028, 3, 1)),
        'on Monday', // 2028 is a leap year: two days earlier
      );
    });

    test('same day and future dates read as today', () {
      final n = DateTime(2026, 6, 10, 12);
      expect(toldPhrase(DateTime(2026, 6, 10, 0, 1), n), 'today');
      expect(toldPhrase(DateTime(2026, 6, 11), n), 'today');
    });

    test('exactly a week ago uses the date', () {
      expect(
        toldPhrase(DateTime(2026, 6, 3), DateTime(2026, 6, 10)),
        'on 3 June',
      );
    });
  });
}

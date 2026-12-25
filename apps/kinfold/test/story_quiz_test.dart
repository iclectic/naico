import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/stories/story_quiz.dart';

void main() {
  final now = DateTime(2026, 12, 24, 15);

  Story told(String id, DateTime at, {String who = 'Grace'}) => Story(
    id: id,
    toldAt: at,
    title: 'Story $id',
    text: '',
    who: who,
    where: 'Place $id',
  );

  test('never asks about who or where when they were left empty', () {
    final stories = [
      for (var d = 1; d <= 6; d++)
        told('s$d', DateTime(2026, 12, 24 - d, 9), who: d.isEven ? '' : 'P$d'),
    ];
    for (var seed = 0; seed < 20; seed++) {
      final questions = StoryQuizGenerator(
        Random(seed),
        now: now,
      ).build(stories, count: 5);
      for (final q in questions) {
        expect(q.answer.trim(), isNotEmpty);
        expect(q.options.every((o) => o.trim().isNotEmpty), isTrue);
      }
    }
  });

  test('never asks about stories told today', () {
    final stories = [
      told('a', DateTime(2026, 12, 24, 9)),
      told('b', DateTime(2026, 12, 24, 10), who: 'Samuel'),
    ];
    final generator = StoryQuizGenerator(Random(1), now: now);
    expect(generator.eligible(stories), isEmpty);
    expect(generator.build(stories), isEmpty);
  });

  test('questions are well formed and only about earlier days', () {
    final stories = demoStories(now: now);
    for (var seed = 0; seed < 25; seed++) {
      final questions = StoryQuizGenerator(
        Random(seed),
        now: now,
      ).build(stories, count: 4, extraNames: ['Tunde'], extraPlaces: ['Lagos']);
      expect(questions, hasLength(4));
      for (final q in questions) {
        expect(q.options, contains(q.answer));
        expect(q.options.toSet(), hasLength(q.options.length));
        expect(q.source.toldAt.isBefore(DateTime(2026, 12, 24)), isTrue);
      }
    }
  });

  test('skips "which story" when two stories share a day', () {
    final stories = [
      told('a', DateTime(2026, 12, 22, 9), who: 'Grace'),
      told('b', DateTime(2026, 12, 22, 17), who: 'Samuel'),
    ];
    final questions = StoryQuizGenerator(
      Random(3),
      now: now,
    ).build(stories, count: 10);
    expect(questions.where((q) => q.kind == 'which'), isEmpty);
  });

  test('never asks a question the title answers', () {
    final stories = [
      Story(
        id: 'a',
        toldAt: DateTime(2026, 12, 22),
        title: 'Tea with Grace',
        text: '',
        who: 'Grace',
        where: 'the garden',
      ),
      Story(
        id: 'c',
        toldAt: DateTime(2026, 12, 20),
        title: 'The church harvest',
        text: '',
        who: 'Samuel',
        where: "St Peter's church",
      ),
      told('b', DateTime(2026, 12, 21), who: 'Samuel'),
    ];
    for (var seed = 0; seed < 20; seed++) {
      final questions = StoryQuizGenerator(
        Random(seed),
        now: now,
      ).build(stories, count: 6);
      for (final q in questions) {
        if (q.kind != 'which') {
          expect(q.source.title.contains(q.answer), isFalse, reason: q.prompt);
          expect(
            q.source.title.contains('church') && q.kind == 'where',
            isFalse,
            reason: q.prompt,
          );
        }
      }
    }
  });

  test('describes when a story was told', () {
    expect(toldPhrase(DateTime(2026, 12, 23, 23), now), 'yesterday');
    expect(toldPhrase(DateTime(2026, 12, 21), now), 'on Monday');
    expect(toldPhrase(DateTime(2026, 12, 3), now), 'on 3 December');
  });
}

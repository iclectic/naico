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

  test('describes when a story was told', () {
    expect(toldPhrase(DateTime(2026, 12, 23, 23), now), 'yesterday');
    expect(toldPhrase(DateTime(2026, 12, 21), now), 'on Monday');
    expect(toldPhrase(DateTime(2026, 12, 3), now), 'on 3 December');
  });
}

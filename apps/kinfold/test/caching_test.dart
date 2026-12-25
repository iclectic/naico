import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/games/game_catalog.dart';

import 'fixtures/year_of_use.dart';

/// The caches added for speed must give exactly the answers the plain
/// versions did.
void main() {
  final year = YearOfUse(now: DateTime(2026, 12, 24, 20));

  group('PersistedList saves', () {
    test('the same text as encoding the whole list, for every store', () async {
      final store = year.savedStore();
      final expected = year.savedValues();
      final stores = <PersistedList<Object?>>[
        MemoryRepository(store: store),
        StoryRepository(store: store),
        DailyPhotoStore(store: store),
        ProgressStore(store: store),
        HabitStore(store: store),
        RecallStore(store: store),
      ];
      for (final s in stores) {
        // Removing nothing still saves everything.
        s.removeWhere((_) => false);
        await s.saved;
        expect(store.read(s.storageKey), expected[s.storageKey]);
      }
    });

    test('after changes, matching a fresh encoding each time', () async {
      final store = InMemoryStore();
      final recall = RecallStore(store: store)
        ..addAll([for (final c in year.cards.take(50)) c]);
      String plain() => jsonEncode([for (final c in recall.cards) c.toJson()]);

      await recall.saved;
      expect(store.read('recall.v1'), plain());

      final id = recall.cards[3].cardId;
      recall.rate(id, RecallRating.gotIt, year.now);
      await recall.saved;
      expect(store.read('recall.v1'), plain());
      expect(
        (jsonDecode(store.read('recall.v1')!) as List)[3],
        containsPair('lastRating', 'gotIt'),
      );

      recall.removeSource(
        RecallCardRef.parse(recall.cards.first.cardId)!.source,
        RecallCardRef.parse(recall.cards.first.cardId)!.sourceId,
      );
      recall.add(CardState.fresh('story:new:what'));
      await recall.saved;
      expect(store.read('recall.v1'), plain());

      recall.clear();
      await recall.saved;
      expect(store.read('recall.v1'), '[]');
    });

    test('a change encodes only new and changed items', () async {
      var encoded = 0;
      final list = PersistedList<CardState>(
        storageKey: 'counted',
        fromJson: CardState.fromJson,
        toJson: (c) {
          encoded++;
          return c.toJson();
        },
        initial: year.cards,
      );
      list.add(CardState.fresh('story:a:what'));
      expect(encoded, year.cards.length + 1);

      encoded = 0;
      list.add(CardState.fresh('story:b:what'));
      expect(encoded, 1);

      encoded = 0;
      list.updateWhere(
        (c) => c.cardId == 'story:a:what',
        (c) => const ReviewSchedule().rate(c, RecallRating.gotIt, year.now),
      );
      expect(encoded, 1);

      encoded = 0;
      list.removeWhere((c) => c.cardId == 'story:b:what');
      expect(encoded, 0);
      await list.saved;
    });

    test('items is the same list until something changes', () {
      final habits = HabitStore(initial: year.habits.take(10));
      final before = habits.items;
      expect(identical(habits.items, before), isTrue);
      habits.add(year.habits[20]);
      expect(identical(habits.items, before), isFalse);
      // A list handed out earlier keeps what it had.
      expect(before, hasLength(10));
      expect(habits.items, hasLength(11));
      expect(() => habits.items.add(year.habits[0]), throwsUnsupportedError);
    });

    test('updateWhere matching nothing keeps the same list', () {
      final daily = DailyPhotoStore(initial: year.dailyPhotos.take(5));
      final before = daily.items;
      daily.setResting('no such photo', resting: true);
      expect(identical(daily.items, before), isTrue);
      expect(before[1].resting, isFalse);
      daily.setResting(before[1].id, resting: true);
      expect(daily.items[1].resting, isTrue);
      expect(before[1].resting, isFalse);
    });
  });

  group('ProgressStore look-ups', () {
    List<TaskSession> plainSessionsFor(ProgressStore p, String taskId) =>
        p.sessions.where((s) => s.taskId == taskId).toList();

    bool plainPlayedToday(ProgressStore p, String taskId, DateTime now) {
      final today = DateTime(now.year, now.month, now.day);
      return p.sessions.any(
        (s) =>
            s.taskId == taskId &&
            DateTime(s.startedAt.year, s.startedAt.month, s.startedAt.day) ==
                today,
      );
    }

    test('match scanning every session, before and after changes', () {
      final progress = ProgressStore(initial: year.sessions);
      void check() {
        for (final taskId in [...yearTaskIds, 'unknown']) {
          expect(
            progress.sessionsFor(taskId),
            plainSessionsFor(progress, taskId),
          );
          for (final days in [0, 1, 2, 30, 400]) {
            final day = DateTime(
              year.now.year,
              year.now.month,
              year.now.day - days,
              23,
              59,
            );
            expect(
              progress.playedToday(taskId, now: day),
              plainPlayedToday(progress, taskId, day),
              reason: '$taskId, $days days ago',
            );
          }
        }
      }

      check();
      // Tomorrow nothing has been played; then one session is.
      final tomorrow = DateTime(
        year.now.year,
        year.now.month,
        year.now.day + 1,
        9,
      );
      expect(progress.playedToday('stroop', now: tomorrow), isFalse);
      progress.add(
        TaskSession(
          taskId: 'stroop',
          domain: CognitiveDomain.executiveFunction,
          startedAt: tomorrow,
          trials: const [Trial(correct: true)],
        ),
      );
      expect(progress.playedToday('stroop', now: tomorrow), isTrue);
      check();
      progress.removeWhere((s) => s.taskId == 'stroop');
      expect(progress.sessionsFor('stroop'), isEmpty);
      expect(progress.playedToday('stroop', now: tomorrow), isFalse);
      check();
    });

    test('sessionsFor returns a new list each time', () {
      final progress = ProgressStore(initial: year.sessions.take(30));
      final first = progress.sessionsFor('stroop')..clear();
      expect(first, isEmpty);
      expect(progress.sessionsFor('stroop'), isNotEmpty);
    });
  });

  test('GameMetric.scoreOf gives the same as score, null included', () {
    final metric = gameById('speed')!.metric;
    final sessions = year.sessions.where((s) => s.taskId == 'speed').toList();
    final noData = TaskSession(
      taskId: 'speed',
      domain: CognitiveDomain.processingSpeed,
      startedAt: year.now,
      trials: const [Trial(correct: true)],
    );
    for (final s in [...sessions, noData]) {
      expect(metric.scoreOf(s), metric.score(s));
      // Asked again, from what was remembered.
      expect(metric.scoreOf(s), metric.score(s));
    }
    expect(metric.scoreOf(noData), isNull);

    var calls = 0;
    final counting = GameMetric(
      label: 'Counted',
      score: (s) {
        calls++;
        return s.accuracy;
      },
      higherIsBetter: true,
      format: (v) => '$v',
    );
    counting
      ..scoreOf(sessions.first)
      ..scoreOf(sessions.first);
    expect(calls, 1);
  });
}

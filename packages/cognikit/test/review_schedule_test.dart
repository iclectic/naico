import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';

const _schedule = ReviewSchedule();

/// The same calendar day in UTC, for counting whole days.
DateTime _utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);

DateTime _day(int y, int m, int d) => DateTime(y, m, d);

/// A card at [step], due on [due].
CardState _at(String id, int step, DateTime due, {DateTime? firstSeen}) =>
    CardState(
      cardId: id,
      step: step,
      dueDate: due,
      firstSeen: firstSeen ?? _day(2026, 1, 1),
    );

void main() {
  group('ReviewSchedule config', () {
    test('defaults are 1, 3, 7, 14, 30, 60 days and 5 new cards a day', () {
      expect(_schedule.intervalDays, [1, 3, 7, 14, 30, 60]);
      expect(_schedule.newCardsPerDay, 5);
      expect(_schedule.lastStep, 5);
    });
  });

  group('rate', () {
    final now = DateTime(2026, 6, 10, 15, 30);

    for (final rating in RecallRating.values) {
      test('a new card rated ${rating.name} comes back tomorrow', () {
        final next = _schedule.rate(const CardState.fresh('a'), rating, now);
        expect(next.step, 0);
        expect(next.dueDate, _day(2026, 6, 11));
        expect(next.lastRating, rating);
        expect(next.firstSeen, _day(2026, 6, 10));
        expect(next.lastSeen, _day(2026, 6, 10));
        expect(next.isNew, isFalse);
      });
    }

    test('got it moves through every interval and stays at 60 days', () {
      var card = _schedule.rate(
        const CardState.fresh('a'),
        RecallRating.gotIt,
        now,
      );
      final gaps = <int>[];
      var day = ReviewSchedule.dayOf(now);
      for (var i = 0; i < 7; i++) {
        final due = card.dueDate!;
        gaps.add(_utc(due).difference(_utc(day)).inDays);
        day = due;
        card = _schedule.rate(card, RecallRating.gotIt, due);
      }
      expect(gaps, [1, 3, 7, 14, 30, 60, 60]);
    });

    test('partly repeats the same interval', () {
      for (var step = 0; step <= 5; step++) {
        final card = _at('a', step, _day(2026, 6, 10));
        final next = _schedule.rate(card, RecallRating.partly, now);
        expect(next.step, step);
        expect(
          next.dueDate,
          ReviewSchedule.addDays(
            _day(2026, 6, 10),
            _schedule.intervalDays[step],
          ),
        );
      }
    });

    test('not this time goes back to 1 day from any step', () {
      for (var step = 0; step <= 5; step++) {
        final card = _at('a', step, _day(2026, 6, 10));
        final next = _schedule.rate(card, RecallRating.notThisTime, now);
        expect(next.step, 0);
        expect(next.dueDate, _day(2026, 6, 11));
      }
    });

    test('keeps the first-seen day', () {
      final card = _at('a', 2, _day(2026, 6, 10), firstSeen: _day(2026, 5, 1));
      final next = _schedule.rate(card, RecallRating.gotIt, now);
      expect(next.firstSeen, _day(2026, 5, 1));
      expect(next.lastSeen, _day(2026, 6, 10));
    });

    test('a step beyond the schedule is treated as the last step', () {
      final card = _at('a', 9, _day(2026, 6, 10));
      expect(_schedule.rate(card, RecallRating.partly, now).step, 5);
      expect(_schedule.rate(card, RecallRating.gotIt, now).step, 5);
    });

    test('a late review counts from the day it is done', () {
      final card = _at('a', 1, _day(2026, 6, 1));
      final next = _schedule.rate(card, RecallRating.gotIt, now);
      expect(next.dueDate, _day(2026, 6, 17));
    });

    test('custom intervals are used', () {
      const custom = ReviewSchedule(intervalDays: [2, 5]);
      var card = custom.rate(
        const CardState.fresh('a'),
        RecallRating.gotIt,
        now,
      );
      expect(card.dueDate, _day(2026, 6, 12));
      card = custom.rate(card, RecallRating.gotIt, now);
      expect(card.dueDate, _day(2026, 6, 15));
      card = custom.rate(card, RecallRating.gotIt, now);
      expect(card.step, 1);
    });
  });

  group('day boundaries', () {
    test('rated just before midnight, due the next calendar day', () {
      final next = _schedule.rate(
        const CardState.fresh('a'),
        RecallRating.gotIt,
        DateTime(2026, 6, 10, 23, 59, 59),
      );
      expect(next.dueDate, _day(2026, 6, 11));
      expect(next.isDue(DateTime(2026, 6, 10, 23, 59, 59)), isFalse);
      expect(next.isDue(DateTime(2026, 6, 11)), isTrue);
      expect(next.isDue(DateTime(2026, 6, 11, 0, 0, 1)), isTrue);
    });

    test('rated just after midnight, still due the next day', () {
      final next = _schedule.rate(
        const CardState.fresh('a'),
        RecallRating.gotIt,
        DateTime(2026, 6, 11, 0, 0, 1),
      );
      expect(next.dueDate, _day(2026, 6, 12));
    });

    test('intervals cross month and year ends by calendar day', () {
      expect(ReviewSchedule.addDays(_day(2026, 12, 31), 1), _day(2027, 1, 1));
      expect(ReviewSchedule.addDays(_day(2028, 2, 28), 1), _day(2028, 2, 29));
      expect(ReviewSchedule.addDays(_day(2026, 12, 20), 60), _day(2027, 2, 18));
    });

    test('clock changes do not shift the due day', () {
      // The last Sundays of March and October are clock-change days in
      // much of Europe. Calendar arithmetic lands on midnight regardless.
      for (final (start, days, expected) in [
        (_day(2026, 3, 28), 1, _day(2026, 3, 29)),
        (_day(2026, 3, 28), 3, _day(2026, 3, 31)),
        (_day(2026, 10, 24), 1, _day(2026, 10, 25)),
        (_day(2026, 10, 24), 7, _day(2026, 10, 31)),
        (_day(2026, 3, 8), 1, _day(2026, 3, 9)),
      ]) {
        final due = ReviewSchedule.addDays(start, days);
        expect(due, expected);
        expect(due.hour, 0);
      }
      final card = _schedule.rate(
        const CardState.fresh('a'),
        RecallRating.gotIt,
        DateTime(2026, 3, 28, 23, 30),
      );
      expect(card.dueDate, _day(2026, 3, 29));
      expect(card.isDue(DateTime(2026, 3, 29, 0, 30)), isTrue);
    });

    test('dayOf drops the time', () {
      expect(
        ReviewSchedule.dayOf(DateTime(2026, 6, 10, 18, 5)),
        _day(2026, 6, 10),
      );
    });
  });

  group('due and pickToday', () {
    final now = DateTime(2026, 6, 10, 9);

    test('due lists reviews due today or earlier, oldest first', () {
      final cards = [
        _at('later', 0, _day(2026, 6, 11)),
        _at('today', 0, _day(2026, 6, 10)),
        _at('overdue', 2, _day(2026, 6, 1)),
        const CardState.fresh('new'),
      ];
      expect(_schedule.due(cards, now).map((c) => c.cardId), [
        'overdue',
        'today',
      ]);
    });

    test('due reviews come first, then up to 5 new cards', () {
      final cards = [
        for (var i = 0; i < 8; i++) CardState.fresh('new$i'),
        _at('review', 1, _day(2026, 6, 9)),
      ];
      final picked = _schedule.pickToday(cards, now);
      expect(picked.map((c) => c.cardId), [
        'review',
        'new0',
        'new1',
        'new2',
        'new3',
        'new4',
      ]);
    });

    test('due reviews are never limited', () {
      final cards = [
        for (var i = 0; i < 20; i++) _at('r$i', 0, _day(2026, 6, 9)),
      ];
      expect(_schedule.pickToday(cards, now), hasLength(20));
    });

    test('new cards already started today count towards the limit', () {
      final cards = [
        for (var i = 0; i < 3; i++)
          _at('started$i', 0, _day(2026, 6, 11), firstSeen: _day(2026, 6, 10)),
        for (var i = 0; i < 5; i++) CardState.fresh('new$i'),
      ];
      expect(_schedule.pickToday(cards, now).map((c) => c.cardId), [
        'new0',
        'new1',
      ]);
      expect(
        _schedule.pickToday(cards, DateTime(2026, 6, 11, 8)),
        hasLength(8),
      );
    });

    test('a custom limit can be passed, and zero means reviews only', () {
      final cards = [
        for (var i = 0; i < 5; i++) CardState.fresh('new$i'),
        _at('review', 0, _day(2026, 6, 10)),
      ];
      expect(_schedule.pickToday(cards, now, newLimit: 2), hasLength(3));
      expect(_schedule.pickToday(cards, now, newLimit: 0), hasLength(1));
    });

    test('nothing due and no new cards gives an empty list', () {
      expect(
        _schedule.pickToday([_at('a', 0, _day(2026, 6, 11))], now),
        isEmpty,
      );
      expect(_schedule.pickToday(const [], now), isEmpty);
    });
  });

  group('CardState JSON', () {
    test('round-trips a tried card as calendar days', () {
      final card = _schedule.rate(
        const CardState.fresh('memory:m1:who'),
        RecallRating.partly,
        DateTime(2026, 6, 10, 23, 59),
      );
      final json = card.toJson();
      expect(json['due'], '2026-06-11');
      expect(json['lastRating'], 'partly');
      expect(CardState.fromJson(json), card);
    });

    test('round-trips a new card', () {
      const card = CardState.fresh('story:s1:what');
      expect(CardState.fromJson(card.toJson()), card);
      expect(CardState.fromJson(card.toJson()).isNew, isTrue);
    });

    test('an unknown rating is read as none', () {
      final card = CardState.fromJson({
        'cardId': 'a',
        'step': 1,
        'due': '2026-06-11',
        'lastRating': 'somethingNew',
      });
      expect(card.lastRating, isNull);
      expect(card.dueDate, _day(2026, 6, 11));
    });
  });

  test('due reviews are capped each day, oldest first', () {
    const schedule = ReviewSchedule(reviewsPerDay: 3);
    final now = DateTime(2026, 12, 24, 9);
    final cards = [
      for (var i = 0; i < 6; i++)
        CardState(cardId: 'c$i', step: 0, dueDate: DateTime(2026, 12, 10 + i)),
    ];
    final today = schedule.pickToday(cards, now);
    expect(today.map((c) => c.cardId), ['c0', 'c1', 'c2']);
  });

  test('a second visit the same day does not bring more reviews', () {
    const schedule = ReviewSchedule(reviewsPerDay: 3);
    final now = DateTime(2026, 12, 24, 9);
    var cards = [
      for (var i = 0; i < 6; i++)
        CardState(
          cardId: 'c$i',
          step: 0,
          dueDate: DateTime(2026, 12, 10 + i),
          firstSeen: DateTime(2026, 12, 1),
        ),
    ];
    final first = schedule.pickToday(cards, now);
    expect(first, hasLength(3));
    final rated = {
      for (final c in first)
        c.cardId: schedule.rate(c, RecallRating.gotIt, now),
    };
    cards = [for (final c in cards) rated[c.cardId] ?? c];
    final later = now.add(const Duration(hours: 3));
    expect(schedule.pickToday(cards, later), isEmpty);
    // Tomorrow the rest are offered.
    expect(
      schedule.pickToday(cards, DateTime(2026, 12, 25, 9)).map((c) => c.cardId),
      ['c3', 'c4', 'c5'],
    );
  });

  test('the README example works as written', () {
    const schedule = ReviewSchedule();
    final now = DateTime.now();
    final cards = [
      CardState.fresh('photo:1:who'),
      CardState.fresh('story:7:what'),
    ];
    final today = schedule.pickToday(cards, now);
    expect(today, hasLength(2));
    final updated = schedule.rate(today.first, RecallRating.gotIt, now);
    expect(updated.step, 0);
    expect(
      updated.dueDate,
      ReviewSchedule.addDays(ReviewSchedule.dayOf(now), 1),
    );
    expect(CardState.fromJson(updated.toJson()).dueDate, updated.dueDate);
  });

  test('a custom schedule uses its own intervals and limits', () {
    const schedule = ReviewSchedule(
      intervalDays: [2, 5],
      newCardsPerDay: 1,
      reviewsPerDay: 1,
    );
    final now = DateTime(2026, 3, 2, 10);
    final cards = [
      for (final id in ['a', 'b', 'c']) CardState.fresh(id),
    ];
    expect(schedule.pickToday(cards, now).map((c) => c.cardId), ['a']);

    final first = schedule.rate(cards.first, RecallRating.gotIt, now);
    expect(first.dueDate, DateTime(2026, 3, 4));
    final second = schedule.rate(
      first,
      RecallRating.gotIt,
      DateTime(2026, 3, 4),
    );
    expect(second.dueDate, DateTime(2026, 3, 9));
    // Past the last interval, the last one repeats.
    final third = schedule.rate(
      second,
      RecallRating.gotIt,
      DateTime(2026, 3, 9),
    );
    expect(third.dueDate, DateTime(2026, 3, 14));

    // One review a day: a second due card waits.
    final dueA = schedule.rate(CardState.fresh('x'), RecallRating.gotIt, now);
    final dueB = schedule.rate(CardState.fresh('y'), RecallRating.gotIt, now);
    final later = DateTime(2026, 3, 10);
    expect(schedule.pickToday([dueA, dueB], later), hasLength(1));
  });

  test('cards are equal by value, and print readably', () {
    final now = DateTime(2026, 3, 2, 10);
    final a = const ReviewSchedule().rate(
      CardState.fresh('a'),
      RecallRating.partly,
      now,
    );
    final copy = CardState.fromJson(a.toJson());
    expect(copy, a);
    expect(copy.hashCode, a.hashCode);
    expect(a, isNot(CardState.fresh('a')));
    expect(a.toString(), contains('CardState(a, step:'));
    expect(a.toString(), contains('last: partly'));
  });
}

// The reminder's decisions: which days, at what time, rescheduling when
// the plan changes, cancelling when turned off, and when to offer a
// quieter schedule. The phone is a fake (support/fake_reminder_scheduler).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/local_notification_scheduler.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/reminders.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'support/fake_reminder_scheduler.dart';

void main() {
  group('which days and when', () {
    test('one reminder on each chosen day, Monday first, at the time', () {
      final slots = reminderSlots(
        const Preferences(days: {5, 1, 3}, timeOfDay: TimeOfDayChoice.evening),
      );
      expect(slots, [
        (weekday: 1, hour: 18, minute: 0),
        (weekday: 3, hour: 18, minute: 0),
        (weekday: 5, hour: 18, minute: 0),
      ]);
    });

    test('never more than one a day, even with every day chosen', () {
      final slots = reminderSlots(
        const Preferences(days: {1, 2, 3, 4, 5, 6, 7}),
      );
      expect(slots, hasLength(7));
      expect(slots.map((s) => s.weekday).toSet(), hasLength(7));
    });

    test('each time of day has its own time, morning when none chosen', () {
      expect(reminderTimeFor(TimeOfDayChoice.morning), (hour: 10, minute: 0));
      expect(reminderTimeFor(TimeOfDayChoice.afternoon), (hour: 14, minute: 0));
      expect(reminderTimeFor(TimeOfDayChoice.evening), (hour: 18, minute: 0));
      expect(reminderTimeFor(null), reminderTimeFor(TimeOfDayChoice.morning));
      expect(reminderTimeWords(null), 'about 10 in the morning');
      expect(
        reminderTimeWords(TimeOfDayChoice.afternoon),
        'about 2 in the afternoon',
      );
    });

    test('day lists read naturally', () {
      expect(dayList({1}), 'Monday');
      expect(dayList({5, 1}), 'Monday and Friday');
      expect(dayList({1, 3, 5}), 'Monday, Wednesday and Friday');
    });

    test('the wording is the approved sentence', () {
      expect(
        Reminders.wording,
        'Kinfold: a good day for a short session, if it suits you.',
      );
      expect(
        '${Reminders.title}: ${Reminders.body.replaceFirst('A', 'a')}',
        Reminders.wording,
      );
    });
  });

  group('ignored reminders', () {
    // Thursday 10 December 2026, at noon.
    final now = DateTime(2026, 12, 10, 12);
    const morning = (hour: 10, minute: 0);
    bool never(DateTime _) => false;

    test('counts chosen days with no exercise, back from yesterday', () {
      expect(
        ignoredInARow(
          days: {1, 3, 5},
          time: morning,
          since: DateTime(2026, 11, 1),
          now: now,
          practisedOn: never,
        ),
        3,
      );
    });

    test('a day with any exercise ends the run', () {
      // Wednesday 9th had a session: the run is broken at once.
      bool wednesday(DateTime d) => d.day == 9;
      expect(
        ignoredInARow(
          days: {1, 3, 5},
          time: morning,
          since: DateTime(2026, 11, 1),
          now: now,
          practisedOn: wednesday,
        ),
        0,
      );
      // Monday 7th had one: only Wednesday 9th counts.
      bool monday(DateTime d) => d.day == 7;
      expect(
        ignoredInARow(
          days: {1, 3, 5},
          time: morning,
          since: DateTime(2026, 11, 1),
          now: now,
          practisedOn: monday,
        ),
        1,
      );
    });

    test('today never counts: the day is not over', () {
      // Thursday is today; with only Thursdays chosen, the last reminder
      // that counts was a week ago.
      expect(
        ignoredInARow(
          days: {4},
          time: morning,
          since: DateTime(2026, 12, 3, 9),
          now: now,
          practisedOn: never,
        ),
        1,
      );
    });

    test('only reminders sent after reminders were turned on count', () {
      // Turned on on Wednesday 9th at 11, after that day's reminder time.
      expect(
        ignoredInARow(
          days: {1, 3, 5},
          time: morning,
          since: DateTime(2026, 12, 9, 11),
          now: now,
          practisedOn: never,
        ),
        0,
      );
      // Turned on at 9: Wednesday's reminder came, and counts.
      expect(
        ignoredInARow(
          days: {1, 3, 5},
          time: morning,
          since: DateTime(2026, 12, 9, 9),
          now: now,
          practisedOn: never,
        ),
        1,
      );
    });

    test('stops counting at three', () {
      expect(
        ignoredInARow(
          days: {1, 2, 3, 4, 5, 6, 7},
          time: morning,
          since: DateTime(2020),
          now: now,
          practisedOn: never,
        ),
        3,
      );
    });
  });

  group('a quieter schedule', () {
    test('drops one day, keeping the rest spread out', () {
      expect(quieterDays({1, 3, 5}), {1, 5});
      expect(quieterDays({1, 2}), {1});
      expect(quieterDays({1, 2, 3, 4, 5, 6, 7}), hasLength(6));
      expect(quieterDays({2, 4, 6, 7}), hasLength(3));
    });

    test('there is none below one day', () {
      expect(quieterDays({3}), isNull);
      expect(quieterDays({}), isNull);
    });
  });

  group('Reminders', () {
    late InMemoryStore store;
    late Profile profile;
    late FakeReminderScheduler phone;
    late DateTime now;

    Reminders make() => Reminders(
      profile: profile,
      store: store,
      scheduler: phone,
      clock: () => now,
    );

    setUp(() {
      store = InMemoryStore();
      profile = Profile(store: store, name: 'Ada')
        ..preferences = const Preferences(
          days: {1, 3, 5},
          timeOfDay: TimeOfDayChoice.afternoon,
        );
      phone = FakeReminderScheduler();
      now = DateTime(2026, 12, 1, 9);
    });

    test('off by default, and nothing is put on the phone', () async {
      final reminders = make();
      expect(reminders.isOn, isFalse);
      await reminders.start();
      expect(phone.replaceCalls, 0);
      expect(phone.permissionRequests, 0);
    });

    test('turning on asks for permission, then schedules the plan', () async {
      final reminders = make();
      expect(await reminders.turnOn(), isTrue);
      expect(phone.permissionRequests, 1);
      expect(reminders.isOn, isTrue);
      expect(phone.scheduled, reminderSlots(profile.preferences));
      expect(phone.title, Reminders.title);
      expect(phone.body, Reminders.body);
      expect(reminders.countFrom, now);
      expect(jsonDecode(store.read(Reminders.storageKey)!)['on'], isTrue);
    });

    test('if the phone says no, reminders stay off', () async {
      phone.allow = false;
      final reminders = make();
      expect(await reminders.turnOn(), isFalse);
      expect(reminders.isOn, isFalse);
      expect(phone.scheduled, isEmpty);
      expect(store.read(Reminders.storageKey), isNull);
    });

    test('a phone that cannot show them is never asked', () async {
      phone = FakeReminderScheduler(isSupported: false);
      final reminders = make();
      expect(reminders.isSupported, isFalse);
      expect(await reminders.turnOn(), isFalse);
      expect(phone.permissionRequests, 0);
    });

    test(
      'turning on with no time chosen uses the morning, and says so',
      () async {
        profile.preferences = const Preferences(days: {2});
        await make().turnOn();
        expect(profile.preferences.timeOfDay, TimeOfDayChoice.morning);
        expect(phone.scheduled, [(weekday: 2, hour: 10, minute: 0)]);
      },
    );

    test(
      'changing the days or time reschedules and starts the count again',
      () async {
        final reminders = make();
        await reminders.turnOn();
        now = DateTime(2026, 12, 5);
        profile.preferences = profile.preferences.copyWith(days: {2, 4});
        await reminders.settled;
        expect(phone.scheduled.map((s) => s.weekday), [2, 4]);
        expect(reminders.countFrom, now);

        profile.preferences = profile.preferences.copyWith(
          timeOfDay: TimeOfDayChoice.evening,
        );
        await reminders.settled;
        expect(phone.scheduled.map((s) => s.hour), [18, 18]);
      },
    );

    test('other changes to the plan leave the reminders alone', () async {
      final reminders = make();
      await reminders.turnOn();
      final calls = phone.replaceCalls;
      profile.preferences = profile.preferences.copyWith(readingGlasses: true);
      await reminders.settled;
      expect(phone.replaceCalls, calls);
    });

    test('changes to the plan while off schedule nothing', () async {
      final reminders = make();
      profile.preferences = profile.preferences.copyWith(days: {2});
      await reminders.settled;
      expect(phone.replaceCalls, 0);
    });

    test('turning off removes every reminder', () async {
      final reminders = make();
      await reminders.turnOn();
      await reminders.turnOff();
      expect(reminders.isOn, isFalse);
      expect(phone.scheduled, isEmpty);
      expect(jsonDecode(store.read(Reminders.storageKey)!)['on'], isFalse);
      // A later change to the plan schedules nothing.
      profile.preferences = profile.preferences.copyWith(days: {6});
      await reminders.settled;
      expect(phone.scheduled, isEmpty);
    });

    test('kept between starts, and put on the phone again', () async {
      await make().turnOn();
      phone = FakeReminderScheduler();
      final again = make();
      expect(again.isOn, isTrue);
      await again.start();
      expect(phone.scheduled, reminderSlots(profile.preferences));
    });

    test('a damaged saved value reads as off', () {
      store.write(Reminders.storageKey, '{oops');
      expect(make().isOn, isFalse);
    });

    test('clear cancels everything on the phone and forgets', () async {
      final reminders = make();
      await reminders.turnOn();
      reminders.keepSchedule();
      await reminders.clear();
      expect(phone.scheduled, isEmpty);
      expect(reminders.isOn, isFalse);
      expect(reminders.suggestionAnsweredAt, isNull);
    });

    test('once cleared, reminders stay off even if the app stops before '
        'the rest of Delete everything has finished', () async {
      final reminders = make();
      await reminders.turnOn();
      await reminders.clear();
      await Future<void>.delayed(Duration.zero);
      // Kinfold is closed here, before the saved data is cleared.
      phone = FakeReminderScheduler();
      final next = make();
      expect(next.isOn, isFalse);
      await next.start();
      expect(phone.scheduled, isEmpty);
    });

    test('a phone error is logged, not thrown', () async {
      final reminders = Reminders(
        profile: profile,
        store: store,
        scheduler: _BrokenScheduler(),
      );
      expect(await reminders.turnOn(), isFalse);
    });

    group('after a change of time zone', () {
      test('back in front in a new zone: the reminders are put on the '
          'phone again, at the same clock time', () async {
        final reminders = make();
        await reminders.turnOn();
        expect(phone.replaceCalls, 1);
        phone.zoneChanged = true;
        await reminders.resumed();
        expect(phone.zoneChecks, 1);
        expect(phone.replaceCalls, 2);
        expect(phone.scheduled, reminderSlots(profile.preferences));
        expect(reminders.countFrom, now, reason: 'the schedule is the same');
      });

      test(
        'back in front in the same zone: nothing is scheduled again',
        () async {
          final reminders = make();
          await reminders.turnOn();
          final checks = phone.allowedChecks;
          await reminders.resumed();
          expect(phone.zoneChecks, 1);
          expect(phone.replaceCalls, 1);
          expect(
            phone.allowedChecks,
            checks + 1,
            reason: 'still checks the settings',
          );
        },
      );

      test('nothing is read or scheduled while reminders are off', () async {
        final reminders = make();
        phone.zoneChanged = true;
        await reminders.resumed();
        expect(phone.zoneChecks, 0);
        expect(phone.replaceCalls, 0);
      });

      test('a phone error is logged, not thrown', () async {
        await store.write(Reminders.storageKey, '{"on": true}');
        final reminders = Reminders(
          profile: profile,
          store: store,
          scheduler: _BrokenScheduler(),
        );
        await reminders.resumed();
        expect(reminders.isOn, isTrue);
      });
    });

    group('suggesting fewer days', () {
      // Turned on on Tuesday 1 December 2026 at 9; reminders at 2 on
      // Monday, Wednesday and Friday.
      bool never(DateTime _) => false;

      test('after three in a row on days with no exercise', () async {
        final reminders = make();
        await reminders.turnOn();
        // Monday 7th, evening: only Wednesday 2nd and Friday 4th have
        // passed (today is not over).
        now = DateTime(2026, 12, 7, 20);
        expect(reminders.shouldSuggestQuieter(never), isFalse);
        now = DateTime(2026, 12, 8, 8);
        expect(reminders.shouldSuggestQuieter(never), isTrue);
        // Any exercise on one of those days: no suggestion.
        expect(reminders.shouldSuggestQuieter((d) => d.day == 7), isFalse);
      });

      test('not while off', () {
        now = DateTime(2027);
        expect(make().shouldSuggestQuieter(never), isFalse);
      });

      test('keeping the days means no asking again for four weeks', () async {
        final reminders = make();
        await reminders.turnOn();
        now = DateTime(2026, 12, 8, 8);
        expect(reminders.shouldSuggestQuieter(never), isTrue);
        reminders.keepSchedule();
        expect(reminders.shouldSuggestQuieter(never), isFalse);
        now = now.add(const Duration(days: 27));
        expect(reminders.shouldSuggestQuieter(never), isFalse);
        now = now.add(const Duration(days: 2));
        expect(reminders.shouldSuggestQuieter(never), isTrue);
        // Only reminders since the answer count: three ignored after it.
        expect(
          reminders.shouldSuggestQuieter((d) => d.isAfter(DateTime(2027))),
          isFalse,
        );
      });

      test('taking it drops a day, reschedules and lowers the goal', () async {
        final reminders = make();
        await reminders.turnOn();
        now = DateTime(2026, 12, 8, 8);
        expect(reminders.quieterSchedule, {1, 5});
        await reminders.acceptQuieter();
        expect(profile.preferences.days, {1, 5});
        expect(profile.preferences.weeklyGoalDays, 2);
        expect(phone.scheduled.map((s) => s.weekday), [1, 5]);
        expect(reminders.isOn, isTrue);
        expect(reminders.shouldSuggestQuieter(never), isFalse);
        now = now.add(const Duration(days: 60));
        // The count starts again from the change.
        expect(reminders.shouldSuggestQuieter(never), isTrue);
      });

      test('with one day, taking it turns the reminder off', () async {
        profile.preferences = profile.preferences.copyWith(days: {3});
        final reminders = make();
        await reminders.turnOn();
        expect(reminders.quieterSchedule, isNull);
        await reminders.acceptQuieter();
        expect(reminders.isOn, isFalse);
        expect(phone.scheduled, isEmpty);
        expect(profile.preferences.days, {3});
      });

      test('the answer is kept between starts', () async {
        final reminders = make();
        await reminders.turnOn();
        now = DateTime(2026, 12, 8, 8);
        reminders.keepSchedule();
        expect(make().shouldSuggestQuieter(never), isFalse);
      });
    });

    group('when the phone\'s settings block notifications', () {
      bool never(DateTime _) => false;

      test('noticed at start; nothing is asked of the person', () async {
        await make().turnOn();
        phone.notificationsOn = false;
        final requestsBefore = phone.permissionRequests;
        final checksBefore = phone.allowedChecks;
        now = DateTime(2026, 12, 3, 9);
        final again = make();
        expect(again.isBlocked, isFalse);
        await again.start();
        expect(phone.allowedChecks, checksBefore + 1);
        expect(phone.permissionRequests, requestsBefore);
        expect(again.isOn, isTrue, reason: 'the person chose it; kept');
        expect(again.isBlocked, isTrue);
        expect(again.blockedSince, now);
      });

      test('noticed when checked again, and listeners are told', () async {
        final reminders = make();
        await reminders.turnOn();
        var told = 0;
        reminders.addListener(() => told++);
        await reminders.checkAllowed();
        expect(told, 0, reason: 'still allowed: nothing changed');
        phone.notificationsOn = false;
        await reminders.checkAllowed();
        expect(reminders.isBlocked, isTrue);
        expect(told, 1);
        await reminders.checkAllowed();
        expect(told, 1, reason: 'already known');
      });

      test(
        'blocked days are not counted; fewer days are not offered',
        () async {
          final reminders = make();
          await reminders.turnOn();
          // Blocked straight away; a week later three reminders have passed
          // with no exercise, but none could arrive.
          phone.notificationsOn = false;
          await reminders.checkAllowed();
          now = DateTime(2026, 12, 8, 8);
          expect(reminders.shouldSuggestQuieter(never), isFalse);
        },
      );

      test('allowed again: counting starts again from that moment', () async {
        final reminders = make();
        await reminders.turnOn();
        phone.notificationsOn = false;
        await reminders.checkAllowed();
        // Allowed again on Tuesday 8th at 8.
        now = DateTime(2026, 12, 8, 8);
        phone.notificationsOn = true;
        await reminders.checkAllowed();
        expect(reminders.isBlocked, isFalse);
        expect(reminders.blockedSince, isNull);
        expect(reminders.countFrom, now);
        expect(reminders.shouldSuggestQuieter(never), isFalse);
        // Wednesday 9th, Friday 11th and Monday 14th then pass.
        now = DateTime(2026, 12, 15, 8);
        expect(reminders.shouldSuggestQuieter(never), isTrue);
      });

      test('kept between starts, so being allowed again is noticed', () async {
        final reminders = make();
        await reminders.turnOn();
        phone.notificationsOn = false;
        await reminders.checkAllowed();
        final blockedAt = now;
        now = DateTime(2026, 12, 8, 8);
        var again = make();
        expect(again.isBlocked, isTrue);
        expect(again.blockedSince, blockedAt);
        expect(again.toJson()['blockedSince'], blockedAt.toIso8601String());
        phone.notificationsOn = true;
        await again.start();
        again = make();
        expect(again.isBlocked, isFalse);
        expect(again.countFrom, now);
      });

      test('an unknown answer or a phone error changes nothing', () async {
        final reminders = make();
        await reminders.turnOn();
        phone.notificationsOn = null;
        await reminders.checkAllowed();
        expect(reminders.isBlocked, isFalse);
        phone.notificationsOn = false;
        await reminders.checkAllowed();
        phone.notificationsOn = null;
        await reminders.checkAllowed();
        expect(reminders.isBlocked, isTrue);

        await reminders.turnOff();
        await reminders.turnOn();
        // Saved as on; a phone that fails to answer.
        final broken = Reminders(
          profile: profile,
          store: store,
          scheduler: _BrokenScheduler(),
        );
        expect(broken.isOn, isTrue);
        await broken.checkAllowed();
        expect(broken.isBlocked, isFalse);
      });

      test('not checked while reminders are off', () async {
        final reminders = make();
        await reminders.checkAllowed();
        await reminders.start();
        expect(phone.allowedChecks, 0);
      });

      test('turning off, turning on again, or clearing forgets it', () async {
        final reminders = make();
        await reminders.turnOn();
        phone.notificationsOn = false;
        await reminders.checkAllowed();
        await reminders.turnOff();
        expect(reminders.blockedSince, isNull);
        await reminders.turnOn();
        expect(reminders.isBlocked, isFalse);
        phone.notificationsOn = false;
        await reminders.checkAllowed();
        await reminders.clear();
        expect(reminders.blockedSince, isNull);
      });

      test('turned on again while still blocked: still noticed', () async {
        // On Android the phone can allow notifications yet have Kinfold's
        // "Reminders" category turned off, so the permission question says
        // yes while none can arrive.
        final reminders = make();
        await reminders.turnOn();
        phone.notificationsOn = false;
        await reminders.checkAllowed();
        await reminders.turnOff();
        final categoryOff = _CategoryOffScheduler();
        final again = Reminders(
          profile: profile,
          store: store,
          scheduler: categoryOff,
          clock: () => now,
        );
        expect(await again.turnOn(), isTrue);
        expect(again.isBlocked, isTrue);
        expect(again.blockedSince, now);
        now = DateTime(2026, 12, 15, 8);
        expect(again.shouldSuggestQuieter(never), isFalse);
      });

      test('checks at the same moment ask the phone once', () async {
        final reminders = make();
        await reminders.turnOn();
        final checks = phone.allowedChecks;
        await Future.wait([reminders.checkAllowed(), reminders.checkAllowed()]);
        expect(phone.allowedChecks, checks + 1);
      });
    });
  });

  group('the phone schedule', () {
    setUpAll(tzdata.initializeTimeZones);

    test('the first reminder is the next matching day and time', () {
      final london = tz.getLocation('Europe/London');
      // Thursday 10 December 2026, at noon.
      final now = tz.TZDateTime(london, 2026, 12, 10, 12);
      ReminderSlot slot(int day, int hour) =>
          (weekday: day, hour: hour, minute: 0);
      expect(
        LocalNotificationScheduler.nextOccurrence(slot(4, 14), now),
        tz.TZDateTime(london, 2026, 12, 10, 14),
      );
      expect(
        LocalNotificationScheduler.nextOccurrence(slot(4, 10), now),
        tz.TZDateTime(london, 2026, 12, 17, 10),
      );
      expect(
        LocalNotificationScheduler.nextOccurrence(slot(1, 10), now),
        tz.TZDateTime(london, 2026, 12, 14, 10),
      );
    });

    test('keeps the clock time across a change to summer time', () {
      final london = tz.getLocation('Europe/London');
      // Friday 26 March 2027; the clocks go forward on Sunday 28th.
      final now = tz.TZDateTime(london, 2027, 3, 26, 12);
      final next = LocalNotificationScheduler.nextOccurrence((
        weekday: 1,
        hour: 10,
        minute: 0,
      ), now);
      expect(next.day, 29);
      expect(next.hour, 10);
      expect(next.timeZoneOffset, const Duration(hours: 1));
    });
  });
}

class _BrokenScheduler implements ReminderScheduler {
  @override
  bool get isSupported => true;

  @override
  Future<bool> requestPermission() => throw StateError('no');

  @override
  Future<bool?> notificationsAllowed() => throw StateError('no');

  @override
  Future<bool> timeZoneChanged() => throw StateError('no');

  @override
  Future<void> replaceAll(
    List<ReminderSlot> slots, {
    required String title,
    required String body,
  }) => throw StateError('no');

  @override
  Future<void> cancelAll() => throw StateError('no');
}

/// A phone that allows notifications but has Kinfold's "Reminders"
/// category turned off (Android): the permission question says yes, the
/// check says no.
class _CategoryOffScheduler extends FakeReminderScheduler {
  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<bool?> notificationsAllowed() async {
    allowedChecks++;
    return false;
  }
}

// The plugin-backed reminder scheduler, with the phone's time zone and
// the plugin's set-up stood in for: reading the time zone again after
// travelling, falling back to the clock's offset from UTC, and trying the
// set-up again after it fails.
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/local_notification_scheduler.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  tearDown(() => tz.setLocalLocation(tz.UTC));

  group('the time zone', () {
    test('a change (such as after travelling) is noticed, and reminders are '
        'then scheduled in the new zone', () async {
      var zone = 'Europe/London';
      final scheduler = LocalNotificationScheduler(
        localZone: () async => zone,
        initialisePlugin: () async {},
      );
      expect(await scheduler.timeZoneChanged(), isFalse);
      expect(tz.local.name, 'Europe/London');

      zone = 'Asia/Tokyo';
      expect(await scheduler.timeZoneChanged(), isTrue);
      expect(tz.local.name, 'Asia/Tokyo');
      expect(await scheduler.timeZoneChanged(), isFalse, reason: 'known now');

      // The next reminder is at 10 on Tokyo's clock.
      final next = LocalNotificationScheduler.nextOccurrence((
        weekday: 1,
        hour: 10,
        minute: 0,
      ), tz.TZDateTime(tz.local, 2026, 12, 10, 12));
      expect(next.hour, 10);
      expect(next.timeZoneOffset, const Duration(hours: 9));
    });

    test('if the zone cannot be found, the clock\'s current offset from UTC '
        'is used rather than UTC', () async {
      final scheduler = LocalNotificationScheduler(
        localZone: () async => throw StateError('no zone'),
        currentOffset: () => const Duration(hours: 5, minutes: 30),
        initialisePlugin: () async {},
      );
      await scheduler.timeZoneChanged();
      expect(tz.local.name, 'UTC+05:30');
      final now = tz.TZDateTime.now(tz.local);
      expect(now.timeZoneOffset, const Duration(hours: 5, minutes: 30));
      final next = LocalNotificationScheduler.nextOccurrence((
        weekday: 4,
        hour: 10,
        minute: 0,
      ), tz.TZDateTime(tz.local, 2026, 12, 10, 9));
      expect(next, tz.TZDateTime(tz.local, 2026, 12, 10, 10));
      expect(
        next.toUtc(),
        DateTime.utc(2026, 12, 10, 4, 30),
        reason: '10:00 on the phone\'s clock, not 10:00 UTC',
      );
    });

    test('with the fallback, a change of offset counts as a change', () async {
      var offset = const Duration(hours: 1);
      final scheduler = LocalNotificationScheduler(
        localZone: () async => throw StateError('no zone'),
        currentOffset: () => offset,
        initialisePlugin: () async {},
      );
      expect(await scheduler.timeZoneChanged(), isFalse);
      offset = const Duration(hours: -4);
      expect(await scheduler.timeZoneChanged(), isTrue);
      expect(tz.local.name, 'UTC-04:00');
    });

    test('fixed-offset zones are named by their offset', () {
      expect(
        LocalNotificationScheduler.fixedOffsetZone(Duration.zero).name,
        'UTC+00:00',
      );
      final newfoundland = LocalNotificationScheduler.fixedOffsetZone(
        const Duration(hours: -3, minutes: -30),
      );
      expect(newfoundland.name, 'UTC-03:30');
      expect(
        newfoundland.currentTimeZone.offset,
        const Duration(hours: -3, minutes: -30),
      );
    });
  });

  group('when the time zone cannot be found', () {
    test('reminders follow the phone clock\'s offset, not UTC', () async {
      final scheduler = LocalNotificationScheduler(
        localZone: () async => throw Exception('no zone'),
        initialisePlugin: () async {},
        deviceOffset: () => const Duration(hours: 5, minutes: 30),
      );
      await scheduler.timeZoneChanged();
      expect(tz.local.name, 'Fixed+05:30');
      final next = LocalNotificationScheduler.nextOccurrence((
        weekday: 1,
        hour: 10,
        minute: 0,
      ), tz.TZDateTime(tz.local, 2026, 12, 10, 12));
      expect(next.hour, 10);
      expect(next.timeZoneOffset, const Duration(hours: 5, minutes: 30));
    });

    test('a zero offset is plain UTC', () {
      expect(fixedOffsetZone(Duration.zero).name, tz.UTC.name);
      expect(fixedOffsetZone(const Duration(hours: -3)).name, 'Fixed-03:00');
    });
  });

  group('getting the plugin ready', () {
    test(
      'a failure is tried again on the next call, not kept for good',
      () async {
        var attempts = 0;
        final scheduler = LocalNotificationScheduler(
          localZone: () async => 'Europe/London',
          initialisePlugin: () async {
            attempts++;
            if (attempts == 1) throw StateError('not ready');
          },
        );
        await expectLater(scheduler.timeZoneChanged(), throwsStateError);
        expect(attempts, 1);
        expect(await scheduler.timeZoneChanged(), isFalse);
        expect(attempts, 2);
      },
    );

    test('once ready, it is not set up again', () async {
      var attempts = 0;
      final scheduler = LocalNotificationScheduler(
        localZone: () async => 'Europe/London',
        initialisePlugin: () async => attempts++,
      );
      await Future.wait([
        scheduler.timeZoneChanged(),
        scheduler.timeZoneChanged(),
      ]);
      await scheduler.timeZoneChanged();
      expect(attempts, 1);
    });
  });
}

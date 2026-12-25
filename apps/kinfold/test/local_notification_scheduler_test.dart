// The plugin-backed reminder scheduler, with the phone's time zone and
// the plugin's set-up stood in for: reading the time zone again after
// travelling.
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
  });
}

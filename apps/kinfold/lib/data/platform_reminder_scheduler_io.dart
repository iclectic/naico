import 'local_notification_scheduler.dart';
import 'reminders.dart';

/// Local notifications on Android and iOS; nothing elsewhere.
ReminderScheduler platformReminderScheduler() {
  final scheduler = LocalNotificationScheduler();
  return scheduler.isSupported ? scheduler : const NoReminderScheduler();
}

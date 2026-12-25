import 'reminders.dart';

/// A web browser cannot show reminders while Kinfold is closed.
ReminderScheduler platformReminderScheduler() => const NoReminderScheduler();

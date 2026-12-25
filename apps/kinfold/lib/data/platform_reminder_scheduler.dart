// The reminder scheduler for the platform Kinfold is built for. The web
// build gets one that shows nothing, so Kinfold's use of the
// notifications plugin, and the time zone data, stay out of the web app.
// (Flutter still registers the plugins' web parts and copies their
// assets; see docs/decisions/reminders.md.)
export 'platform_reminder_scheduler_web.dart'
    if (dart.library.io) 'platform_reminder_scheduler_io.dart';

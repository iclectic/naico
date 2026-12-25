// The reminder scheduler for the platform Kinfold is built for. The web
// build gets one that shows nothing, so the notifications plugin and its
// time zone data stay out of the web app.
export 'platform_reminder_scheduler_web.dart'
    if (dart.library.io) 'platform_reminder_scheduler_io.dart';

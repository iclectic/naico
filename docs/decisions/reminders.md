# Daily reminders

**Question:** should Kinfold send a reminder, and how?

**The brief:** at most one reminder a day; if three in a row are ignored,
suggest a quieter schedule.

**Today:** no reminders. Set-up asks which days and time of day suit, and
says plainly that there are no reminders yet.

**Options**

1. **No reminders.** Simplest; relies on habit.
2. **One local notification on chosen days, off by default.** Scheduled on
   the phone, nothing sent from a server. Needs a notifications package
   (a new dependency) and a permission prompt on iOS and Android 13+.
   Wording must follow the claims rules and never use loss or guilt
   ("You missed…"). After three ignored in a row, Today offers fewer days.
3. **Calendar entry.** Offer to add a repeating event to the person's own
   calendar. No notification permission, but needs a calendar package.

**Recommendation:** option 2, off by default, turned on from Settings →
Your plan, using the days and time already chosen. Suggested wording:
"Kinfold: a good day for a short session, if it suits you."

**Needs:** approval for the dependency and the wording.

**Decided (25 December 2026):** the owner approved option 2 and the
wording. Built as follows:

- **Off by default.** Settings → Your plan → Reminder → "Remind me on my
  days". Kinfold first explains what will happen and quotes the reminder;
  only after **Continue** does the phone ask for permission. If the phone
  or the person says no, the switch stays off and a calm note says how to
  allow notifications later.
- **When.** One weekly repeating notification for each chosen day, at the
  chosen time of day: morning 10:00, afternoon 14:00, evening 18:00
  (morning if none was chosen). Never more than one a day. Changing the
  days or time reschedules at once. Android reminders are inexact: no
  exact-alarm permission, so one may arrive a few minutes late.
- **Wording.** Title "Kinfold", text "A good day for a short session, if
  it suits you.", which reads on the phone as the approved sentence.
- **Ignored.** A reminder counts as ignored when no exercise was done on
  its day (any time that day). Today is never counted until it is over.
  Only reminders since the reminder was turned on, or the schedule last
  changed, count.
- **Quieter schedule.** After three ignored in a row, Today shows "Fewer
  reminders?" with one tap to drop one day (keeping the rest spread
  through the week; the weekly goal follows the days), or, with one day,
  to turn the reminder off. Either answer means it is not offered again
  for four weeks, and then only after three more.
- **Blocked in the phone's settings.** The person can turn notifications
  off in the phone's own settings after turning the reminder on. Kinfold
  checks, without asking anything, when it starts, whenever it comes
  back to the front and just after the reminder is turned on (the
  permission question can say yes while the "Reminders" category is
  off) (not on every screen): on Android
  `areNotificationsEnabled()` and whether Kinfold's "Reminders" category
  is turned off (`getNotificationChannels()`, importance none); on iOS
  `checkPermissions()` (`isEnabled`). If the phone cannot say, nothing
  changes. While blocked, the reminder stays on (the person chose it),
  Your plan's Reminder section says calmly "Your phone is not showing
  Kinfold's reminders. You can allow them in your phone's settings.", read
  out by screen readers, nothing is counted as ignored and Today does not
  offer fewer reminders. When they are allowed again, counting starts
  afresh from that moment, so the days while blocked never count. The
  finding is saved as `blockedSince`, so an "allowed again" between two
  starts is still noticed.
- **Time zone.** Reminders follow the phone's clock: 10:00 means 10:00
  wherever the person is. The phone's time zone (`flutter_timezone`) is
  read when Kinfold starts, whenever reminders are scheduled, and when
  Kinfold comes back to the front; if it changed (such as after
  travelling), every reminder is scheduled again in the new zone. If the
  zone cannot be found (logged), reminders use the phone clock's current
  difference from UTC rather than UTC itself, so they still come at the
  chosen clock time. That difference has no summer time of its own: when
  the clocks change, reminders are scheduled again the next time Kinfold
  starts or comes back to the front.
- **Web.** Not offered: a short explanation replaces the switch. The
  web build never uses the plugin: Kinfold's scheduler and the time zone
  data are left out of it (`platform_reminder_scheduler.dart` picks a
  scheduler that does nothing). The plugins' own web parts still come
  along, because Flutter includes every plugin's web implementation and
  assets: `flutter_local_notifications_web` and `flutter_timezone` are
  registered at start (which only sets up their Dart side), and
  `flutter_local_notifications_web`'s
  `assets/packages/flutter_local_notifications_web/web/notifications_service_worker.js`
  is copied into the build. Nothing registers that service worker (only
  the plugin's `initialize` would, and Kinfold never calls it on the
  web), so it is an unused file. Leaving it out would need a stand-in
  package or deleting it after the build, behind Flutter's back; neither
  is worth it for one unused file.
- **Delete everything** and turning the reminder off cancel every
  scheduled reminder.
- **Dependencies:** `flutter_local_notifications` (23.2.0), `timezone`
  (0.11.2) and `flutter_timezone` (5.1.1). Nothing is sent over the
  internet; the release Android app still has no internet permission.
- **Code:** the decisions are in `Reminders` (`lib/data/reminders.dart`),
  behind the `ReminderScheduler` interface; `LocalNotificationScheduler`
  is the plugin-backed one. Tests: `reminders_test.dart`,
  `reminders_screens_test.dart`, `delete_everything_test.dart`.
- **Still to check on real phones:** a reminder arriving, the permission
  questions on Android 13+ and iOS, reminders surviving a restart, time
  zone and summer-time changes, and turning notifications off (and then
  on) in the phone's settings, including only the "Reminders" category on
  Android, while Kinfold is in the background.

## Update: the time-of-day question in set-up

A usability walkthrough (a first-time user aged about 70) found it odd
that set-up asks "What time of day suits you?" and then says "Kinfold
does not send reminders yet." The answer is saved but nothing uses it.

- If option 2 is approved, keep the question: it sets the reminder time.
  **Done:** option 2 was approved, so the question stays. Set-up now says
  the reminder can be turned on later in Settings, under Your plan.
- If reminders are declined or postponed, remove the question from
  set-up and keep it only in Your plan (or remove it there too), so set-up
  is one question shorter. The saved value can stay, unused, so nothing
  breaks if it returns.

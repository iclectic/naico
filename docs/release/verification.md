# Independent verification (25 December 2026)

An engineer who did not build Kinfold checked every requirement that
[ROADMAP.md](../../ROADMAP.md) and the requirements table in
[DEVELOPMENT_PROGRESS.md](../../DEVELOPMENT_PROGRESS.md) mark as done,
starting from commit `7db4203` on branch `agent/verify`. For each one it
found the code that does it and the test that proves it. Where a test was
missing, it was written; where the app was wrong, a failing test came
first, then the fix.

It also added [`journeys_test.dart`](../../apps/kinfold/test/journeys_test.dart):
eight complete journeys through the real app (`KinfoldApp` built from one
saved store, as `main.dart` builds it), described [below](#journeys).

Paths are under `apps/kinfold/` unless they start with `packages/`.

**Verdicts:** ✅ verified (code and a test that proves it) · 🟡 partial,
as the roadmap says · 🔧 was missing a test or had a bug, now fixed ·
⛔ blocked, needs the owner or real people or devices.

## Phase 1: Foundations

| Requirement | Code | Test | Verdict |
|---|---|---|---|
| `claims.md`: every sensitive sentence, where and its source | `claims.md`, `lib/content/sensitive_copy.dart` | `claims_test.dart` (every app string with a restricted word must be in `claims.md` word for word) | ✅ Human review ⛔ |
| Automated claims check fails the build | `claims_test.dart`, run by `tool/check.sh` and CI | `claims_test.dart` | ✅ |
| "What the research says" page, with limits | `lib/features/info/info_pages.dart` | `app_test.dart`, `screen_reader_test.dart`, `accessibility_test.dart`, `claims_test.dart` | ✅ |
| "Worried about your memory?" always reachable, never triggered by scores | `info_pages.dart` (`InfoLinks` at the end of Today) | `app_test.dart` opens it from Today. "Never triggered": checked by reading the code (only `InfoLinks` opens it; Progress has no link to it) | ✅ |
| Weekly goal instead of a streak | `home_screen.dart`, `progress_store.dart` (`daysPlayedThisWeek`) | `onboarding_test.dart`, `session_test.dart`, journeys a and h | ✅ |
| "Welcome back" after a gap | `home_screen.dart` (`returning`) | **None before.** Added to `new_day_test.dart`: welcome back after a gap, the usual count after practice last week, nothing for a new user | 🔧 |
| Progress per exercise, calm words when results dip | `trends_screen.dart`, `exercise_progress.dart` | `exercise_progress_test.dart` tested the comparison only. **Added** to `trends_test.dart`: a slower run shows only the approved calm sentence (no "improving", no medical words); a quicker one shows "improving" | 🔧 |
| Tabs Today, Exercises, My week, Progress | `app.dart` (`HomeShell`) | `app_test.dart`, every journey | ✅ |
| 18 pt text, 7:1 contrast, 48 dp targets, labels beside icons | `theme.dart`, `heading.dart` | `accessibility_test.dart`, `dark_mode_test.dart` | ✅ (automated) |
| Text size up to 200%, Reduce motion | `data/settings.dart`, `settings_screen.dart`, `settings_scope.dart`, `calm_scaffold_messenger.dart` | `accessibility_test.dart`, `snack_bar_motion_test.dart`; **journey e** (both kept after a restart) | ✅ |
| Versioned data and migrations (encryption waits) | `data/migrations.dart`, `data/persistence.dart` | `migrations_test.dart`, `persistence_test.dart`, `damaged_data_test.dart` | 🟡 encryption ⛔ |
| Set-up: name, text size, goals, days and time, glasses, practice | `welcome_screen.dart` | `onboarding_test.dart`; **journey a** | ✅ "Under three minutes" and "a 70-year-old without help" ⛔ (people) |

## Phase 2: Speed exercise (Quick Look)

| Requirement | Code | Test | Verdict |
|---|---|---|---|
| Focus point, picture (and outer target), mask, two untimed questions | `packages/cognikit/lib/src/widgets/speed_task.dart` | `speed_test.dart` ("shows the picture for exactly the set number of frames", "from stage 2 also asks where the dot was") | ✅ |
| Four stages | `speed_config.dart`, `speed_trial.dart` | `speed_test.dart` ("has four stages…", "stage 4 draws outline shapes…") | ✅ |
| Adaptive: 3 right → faster, 1 wrong → slower, about 79%; numbers in a config file | `staircase.dart`, `speed_config.dart` | `speed_test.dart` (staircase group) | ✅ |
| Timing by screen frames; late frames repeat the trial | `speed_task.dart` | `speed_test.dart` ("a late frame repeats the trial…", measured 60/120 Hz) | ✅ in tests; real phones ⛔ |
| Photosensitivity notice and a no-flash alternative | `speed_task.dart` (intro, `reduceMotion`) | `quick_look_test.dart`, `speed_test.dart` ("reduce motion fades gently with no flash") | ✅ |
| Hidden developer screen: display time, frames, stage | `quick_look_game.dart` (`showDebug`, `KINFOLD_DEV`) | **None in the app before** (only cognikit's `onDebug`). Added to `quick_look_test.dart`: hidden by default; when on, shows stage, milliseconds and frames | 🔧 |
| A simulated player settles at 75–83% | — | `speed_test.dart` (five seeds) | ✅ |

## Phase 3: Recall

| Requirement | Code | Test | Verdict |
|---|---|---|---|
| Card types: people, moments, new words | `data/recall_store.dart` (`cardIdsFor`), `content/new_words.dart` | `recall_cards_test.dart`, `new_words_test.dart`, `daily_photo_test.dart`; journeys b and c | 🟡 licensed picture sets ⛔ |
| Try first, **Show me**, then three ratings | `recall_cards_screen.dart` | `recall_cards_test.dart`; journeys b and c | ✅ |
| Reviews after 1, 3, 7, 14, 30, 60 days; five new a day | `packages/cognikit/lib/src/spaced/review_schedule.dart` | `review_schedule_test.dart`, `recall_cards_test.dart` | ✅ |
| Photo of the day, asked a few days later | `data/daily_photo.dart`, `daily_photo_screen.dart` | `daily_photo_test.dart` ("three days later the photo is a recall card") | ✅ |
| One new-card place a day kept for a photo of the day (decision) | `recall_store.dart` (`today`) | `recall_cards_test.dart` | ✅ |
| **Stop asking** on every card | `recall_cards_screen.dart` | `recall_cards_test.dart`, `daily_photo_test.dart`, `new_words_test.dart` | ✅ |
| Photos stay on the device; no face analysis; no uploads | `data/photo_store.dart` | `privacy_test.dart` (no internet permission, no network code, only the expected plugins) | ✅ |
| Sessions use recall cards; quizzes stay in Exercises (decision) | `session_plan.dart` | `session_test.dart` | ✅ |

## Phase 4: Session and week

| Requirement | Code | Test | Verdict |
|---|---|---|---|
| Short and standard sessions; choose either; pause and carry on | `session_plan.dart`, `session_screen.dart`, `home_screen.dart` (`SessionCard`) | `session_test.dart`; **journey a** (a whole short session), journey h | ✅ "About 12 / 30 minutes" not timed ⛔ ([decision](../decisions/session-lengths.md)) |
| Rotating challenge: maths, reasoning (patterns), words, switching | `packages/cognikit/lib/src/challenges/rotation.dart`, `todays_challenge.dart` | `session_test.dart`, cognikit `challenges_test.dart` | ✅ |
| Weekly plan of 3–5 actions: Move, Learn, Connect, Eat, Check | `content/habit_suggestions.dart`, `data/habit_store.dart`, `my_week_screen.dart` | `my_week_test.dart`; **journey d** | 🔧 bug fixed (see below) |
| At most one reminder a day; fewer days after three ignored; off by default; local only; not on the web | `data/reminders.dart`, `local_notification_scheduler.dart`, `your_plan_screen.dart`, `home_screen.dart` (`QuieterRemindersCard`) | `reminders_test.dart`, `reminders_screens_test.dart`, `privacy_test.dart`; **journey f** | ✅ with a fake phone; real phones ⛔ |
| Reminders blocked in the phone's settings: noticed without asking (at start, back in front, just after turning on), a calm note read out, nothing counted as ignored and fewer days not offered while blocked, counting afresh once allowed, kept between starts (`blockedSince`) | `data/reminders.dart` (`checkAllowed`, `isBlocked`), `local_notification_scheduler.dart` (`notificationsAllowed`, the "Reminders" category on Android), `app.dart` (`HomeShell` on resume), `your_plan_screen.dart` (`ReminderSetting.blocked`) | `reminders_test.dart` ("when the phone's settings block notifications"), `reminders_screens_test.dart` (the note, read out; noticed on coming back to the front) | 🔧 bug fixed (see below); real phones ⛔ |
| Reminders keep their clock time across time zones: the zone read at start, on every schedule and back in front, all scheduled again if it changed; the clock's UTC offset if the zone cannot be found; set-up tried again after a failure | `local_notification_scheduler.dart` (`timeZoneChanged`, `fixedOffsetZone`, `_init`), `data/reminders.dart` (`resumed`) | `local_notification_scheduler_test.dart` ("the time zone", "getting the plugin ready"), `reminders_test.dart` ("after a change of time zone", summer time) | ✅ with a fake phone; real phones ⛔, including whether Android and iOS accept the fallback's zone name (such as `UTC+01:00`) |
| Habits at least as prominent as exercise results | `trends_screen.dart` (`_HabitsCard` first), `home_screen.dart` (`_MyWeekSummary`) | **None before.** Journey a now checks the My week card is above the first result, with a heading at least as large | 🔧 |

## Phase 5: Depth

| Requirement | Code | Test | Verdict |
|---|---|---|---|
| Eight-week photography course | `content/photo_course.dart`, `photo_course_screen.dart` | `photo_course_test.dart` | ✅ |
| Booster schedule | — | — | ⛔ owner must set the numbers |
| Share a copy (zip with photos), Copy as text, Delete everything | `data_export.dart`, `share_data.dart`, `your_data_screen.dart` | `data_export_test.dart`, `share_data_test.dart`, `delete_everything_test.dart`; **journey g** | 🔧 bug fixed (see below) |
| On phones the zip is written straight to its file in another isolate, one photo at a time, never held whole | `data_export.dart` (`writeDataExportFile`), `share_data.dart` (`compute(_write, …)`) | `data_export_test.dart` ("on phones the zip is streamed to its file…", "a zip that cannot be written throws…"); journey g (real files) | ✅; memory on real phones ⛔ |
| The temporary copy is deleted on every path: shared, dismissed, the share sheet failing, the zip failing to write; older copies (and share_plus's) at the next share, at start-up after an hour and in Delete everything | `share_data.dart` (`finally`, `ExportFiles`), `main.dart` | `share_data_test.dart` (each outcome; **added**: "a copy that cannot be written fails calmly and leaves nothing behind"; "copies left on the phone"); journey g | 🔧 test added |
| Delete everything while a copy is being made: it is never shared, nothing is said, nothing is left | `share_data.dart` (`ExportFiles.deleteAll`, `ShareOutcome.cancelled`), `your_data_screen.dart` (copies deleted first) | `share_data_test.dart` ("a copy still being made when Delete everything starts…") | ✅ |

## Phase 6 and decisions

| Requirement | Code | Test | Verdict |
|---|---|---|---|
| Automated accessibility checks | — | `accessibility_test.dart`, `screen_reader_test.dart`, `dark_mode_test.dart`, `tablet_test.dart`; journey h | ✅ automated; TalkBack, VoiceOver, Switch Access users ⛔ |
| Store listing follows the claims rules | `docs/release/store-listing.md` | `claims_test.dart` | ✅ |
| Privacy checklist, policy, data declarations | `docs/release/` | `claims_test.dart` checks their words | 🟡 legal review ⛔ |
| Sight-only exercises hidden with a screen reader (decision) | `game_catalog.dart` (`visualOnly`), `home_screen.dart`, `session_plan.dart` | `session_test.dart`, `screen_reader_test.dart`; **journey h** | ✅ |
| Sessions with a screen reader: only exercises that can be followed without sight; a session planned without one is not carried on with one; a place saved with an exercise still to do is never read as finished | `session_plan.dart` (`taskIdsFor(screenReader:)`, `SessionProgress`), `home_screen.dart` | `session_test.dart` ("With a screen reader", "a session left with an exercise to do is never read as done…"); **journey h** | ✅; TalkBack and VoiceOver users ⛔ |
| Glasses asked, hearing aids not (decision) | `welcome_screen.dart`, `data/profile.dart` | `onboarding_test.dart` | ✅ |
| Phone backups stay allowed, and Your data says so (decision) | Android manifest (no `allowBackup="false"`), `your_data_screen.dart` | **None before.** Added to `privacy_test.dart` | 🔧 |
| Android and iOS release builds | `android/`, `ios/` | CI run 51852335501 (recorded in DEVELOPMENT_PROGRESS) | Not re-checked: no Android or iOS SDK here |

## Bugs found and fixed

Each has a test that failed before the fix.

1. **My week: the "choose at least 3" message covered Save.** Tapping
   *Save my week* too early showed a snack bar over the pinned bar that
   holds *Save my week* and the count, so for several seconds the person
   could not see the count or press Save after ticking a third. The
   message is now said in the bar itself, above the count, and announced
   by screen readers. Test: `my_week_test.dart` ("Save too early…": Save
   and the count can still be tapped and seen); journey d.
2. **Story Recall and Memory Lane asked for a first story or photo when
   there already was one.** With one story told on an earlier day,
   Story Recall said "Tell a story on the Today screen…", because it
   needs other stories to make up wrong answers. Memory Lane did the same
   with one family photo. Each now says it needs one more, and why.
   Tests: journeys b and c.
3. **After Delete everything, the text size and Reduce motion shown were
   not what Kinfold would read next time.** The saved values were deleted
   but the screen kept the old size, so set-up showed (say) 200% and the
   next start opened at 100%. They now go back to the standard size with
   the rest. Test: `delete_everything_test.dart`.
4. **Turning the reminder off and on again hid a block in the phone's
   settings.** (Found in a later review, from commit `2c9c4fa`.) On
   Android the permission question says yes even when Kinfold's
   "Reminders" category is turned off, and turning the reminder on
   cleared what Kinfold knew, so the calm note went, ignored days were
   counted and fewer reminders could be offered for reminders that never
   arrived. Kinfold now checks the phone's settings again just after the
   reminder is turned on. Test: `reminders_test.dart` ("turned on again
   while still blocked: still noticed").

Also changed, to make the journeys possible:

- **One clock for the whole app** (`lib/clock.dart`, `AppClock.now`).
  Everything that depends on the day (today, this week, due cards,
  stories told today, today's challenge) read `DateTime.now` in about 20
  places, and only Today's tabs could be moved to another day in tests.
  `HomeShell.clock` is replaced by it.
- **`defaultShareSheet`** in `share_data.dart`, so a test can share a
  copy through the real Your data page, as `PhotoStore.shared` is used
  for photos.

The journeys were run three times in a row, and three more times while
the whole suite ran beside them, with no failures. Every wait for real
file work (journey g, the share tests) waits for what it needs to see,
up to six seconds, not for a fixed time.

## Journeys

`apps/kinfold/test/journeys_test.dart`. Each builds Kinfold from one saved
store as `main.dart` does; a restart builds it again from the same store.

| | Journey | What it shows |
|---|---|---|
| a | First-time user | Set-up (name, larger text, two goals, an extra day, morning, glasses, skip the practice) → Today 0 of 4 → a whole short session (Quick Look, recall cards, today's challenge) → Today says done, 1 of 4 → Progress has My week first, then a card for each exercise done |
| b | Family memories | A photo with only a name → in Family → Memory Lane says it needs another → the next day Recall cards ask "Who is this?" before the answer → rated → edited (card keeps its progress) → deleted → Undo restores photo and card → deleted again; the file goes once Undo has gone |
| c | Story | Told today → not asked today → the next day, a recall card asks about it → Story Recall says it needs one more → a second story → two days on, Story Recall asks |
| d | My week | Two chosen, Save says why not, a third, saved → "I did this" → counts on My week, Progress and Today → kept after a restart |
| e | Settings | 200% text, Reduce motion, phone in dark mode → restart → still 200%, no animations, dark theme |
| f | Reminders (fake phone) | Off by default → on in Your plan → Monday, Wednesday, Friday at 2 pm → change days → moved → kept after a restart → Delete everything takes them all off |
| g | Your data (fake share sheet, real files) | Set-up, a photo → Share a copy: the zip has `kinfold-data.json` (with the name and the photo's person) and the photo's bytes → no copy left behind → Delete everything: no saved key, no photo file, back to set-up |
| h | Screen reader on | Quick Look, Quick Reactions and Colour Words appear nowhere on Today or Exercises → a short session (recall cards, then the challenge) completes → Today says done, 1 of 3 |

## What could not be verified here

- Anything on a real phone: Quick Look's frame timing, notifications
  arriving, the share sheet on Android, iPhone and iPad, Android and iOS
  builds (no SDKs in this environment).
- Anything needing people: set-up in under three minutes, testing with
  people aged 55 and over, TalkBack, VoiceOver and Switch Access users.
- Reviews by qualified people: `claims.md`, the memory concerns page, the
  privacy policy and data declarations.
- How long sessions really take.
- The widget tests use Flutter's test font, which is wider than real
  fonts; small-screen layouts should still be looked at on a phone.

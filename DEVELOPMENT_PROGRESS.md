# Development progress

The working log for bringing Kinfold to production readiness. Read this
first when resuming work. Older history is in
[docs/reports/2026-12-25-overnight.md](docs/reports/2026-12-25-overnight.md).

- **Branch:** `claude/beautiful-brown-dae6gm`, started from `main` at
  `0a5f1b3`.
- **Checks:** run `tool/check.sh`, which covers formatting, analysis
  (no issues, infos included) and both test suites. CI runs the same
  checks and also a release web build.
- **Rules that do not change:**
  - No health or medical claims; the claims test must pass.
  - British English.
  - No new dependencies without the owner's approval.
  - No network code.
  - Nothing goes to production.
  - Accessibility: 18 pt text, 7:1 contrast, 48 dp targets, 200% text.

## Requirements and gap analysis (round 3, 25 December 2026)

The original brief: a brain-health app for adults aged 40 and over, in
three parts (Train, Remember, Live). It must be offline, follow strict
claims rules and meet accessibility targets, with tabs Today / Exercises /
My week / Progress. Phases 0–6 are in [ROADMAP.md](ROADMAP.md).

| Requirement (brief / roadmap) | Status | Evidence or next step |
|---|---|---|
| Claims rules, `claims.md`, banned-word check | Done | `claims_test.dart` (app text, store listing, privacy drafts) |
| Weekly goal, no streaks, calm results | Done | `session_test`, `home` tests |
| Tabs Today / Exercises / My week / Progress | Done | `app_test` |
| 18 pt text, 7:1 contrast, 48 dp targets, 200% text | Done (automated) | `accessibility_test` (guidelines in light and dark, 320 × 568 at 200%) |
| Reduced motion | Done | Page transitions, dialogs, snack bars, Quick Look |
| Onboarding under three minutes | Done | `onboarding_test`; timing with real people still to do |
| Glasses and hearing questions | Done | Hearing question removed (decision adopted); `onboarding_test` |
| Speed exercise (Quick Look): stages, adaptive, frame timing | Done | cognikit `speed_test`; real-phone timing still to do |
| Recall cards: attempt first, spaced review, five new a day | Done | `recall_cards_test`, `review_schedule_test` |
| Card types: people, moments, words | Done | Licensed picture sets (faces, plants, birds, landmarks) **blocked**: licensing |
| Photo of the day, Stop asking | Done | One new-card place a day kept for it (decision adopted); `recall_cards_test`, `daily_photo_test` |
| Sessions (short, standard), pause and resume | Done | `session_test`, `forms_test` |
| Rotating challenge | Done | cognikit challenge tests |
| My week: 3–5 actions | Done | `my_week_test` |
| At most one reminder a day; quieter schedule after three ignored | Done | Local notifications, off by default; `reminders_test`, `reminders_screens_test`, journey f. Kinfold notices when the phone blocks its notifications and pauses counting. Real phones still to do |
| Photography course | Done | `course` tests |
| **Booster schedule** | **Blocked** | Owner must set the numbers ([decision](docs/decisions/boosters.md)): inventing them would risk an unsupported claim |
| Export and delete | Done | Share a zip with the photos, Copy as text, Delete everything; `share_data_test`, `delete_everything_test`, journey g |
| Sight-only exercises with a screen reader | Done | Hidden from Exercises and sessions (`session_test`, journey h) |
| Encrypted storage | **Needs owner** | With phone backups on, a restored phone gets the data but not the keystore key, so everything would be lost. Material risk, so asked |
| Store listing, privacy policy, data declarations | Drafted | Review by a qualified person **blocked** |
| Testing with five people aged 55+, TalkBack and VoiceOver | **Blocked** | Needs real people |
| Android and iOS builds | Done (compiles) | CI run 51852335501 on `658962a`: release APK built (53.6 MB, all ABIs; permissions: only Android's own dynamic-receiver permission, no INTERNET), unsigned iOS release build succeeded. Running on real devices still to do |
| App name and icon | **Blocked** | Owner's choice |

## Independent verification (25 December 2026, branch `agent/verify`)

Every requirement marked done was traced to its code and a test, in
[docs/release/verification.md](docs/release/verification.md). Added
`apps/kinfold/test/journeys_test.dart`: eight whole journeys through the
real app (set-up and a session, family photos, a story, My week, settings
after a restart, reminders, Your data, a screen reader).

- **Bugs fixed** (failing test first): Save in My week was covered by the
  "choose at least 3" snack bar; Story Recall and Memory Lane asked for a
  first story or photo when there was one but not enough for choices;
  after Delete everything the text size shown was not the one Kinfold
  would read on its next start.
- **Tests added** where a done requirement had none: Welcome back after
  a gap, calm words when results dip, Quick Look's developer view,
  habits shown above results, phone backups as described.
- **New seam:** `lib/clock.dart` (`AppClock.now`) is the one clock for
  everything that depends on the day (replaces `HomeShell.clock`);
  `defaultShareSheet` lets a test share a copy through the real page.

## Audit (25 December 2026)

**What is complete.** The brief's Train, Remember and Live parts work end
to end on the web build:

- sessions and Today's challenge;
- Quick Look, the speed exercise;
- recall cards with spaced review;
- family photos and stories;
- photo of the day and the photography course;
- My week, Progress, set-up and Your plan;
- copy and delete your data.

The code has no TODO, FIXME or "not implemented" markers. The
"placeholder" matches are the illustrated stand-in shown when a family
photo has no picture yet, which is intended.

**Not done because they need the owner** (see [Blockers](#blockers)):

- encrypted storage;
- reminders;
- the booster schedule;
- licensed picture sets for new learning;
- testing with people and with screen readers;
- legal review.

**Weaknesses found** (from the audit and the second usability walkthrough):

1. A new word is quizzed before it has been taught.
2. Adding a family photo needs six boxes filled in.
3. Relationships are capitalised oddly ("Tom, My grandson").
4. A deleted family photo cannot be brought back with Undo.
5. A day counts as practised from recall cards alone, while Today still
   offers a session as if nothing was done.
6. In dark mode, delete buttons read as light pink rather than as a
   warning.
7. The small icon inside the Settings button does not grow with text.
8. Not yet audited in depth:
   - security (handling of imported and damaged data, web build
     headers);
   - performance (decoding photos, rebuilds, write frequency);
   - architecture (how the screens reach the stores).

## Backlog (priority order)

| # | Task | Area | Owner | Status |
|---|---|---|---|---|
| 1 | Teach a new word before quizzing it | Product, frontend | Agent: product | Done (merged) |
| 2 | Lighter Add a family photo form | Frontend | Agent: product | Done (merged) |
| 3 | Relationship capitalisation | Frontend | Agent: product | Done (merged) |
| 4 | Undo after deleting a family photo | Frontend | Agent: product | Done (merged) |
| 5 | Practised day vs Today's session card | Product | Agent: product | Done (merged) |
| 6 | Security and privacy audit and fixes | Security | Agent: security | Done (merged) |
| 7 | Performance audit and fixes | Performance | Agent: performance | Done (merged) |
| 8 | Accessibility: dark-mode delete colour, icons in buttons, semantics sweep | Accessibility | Agent: accessibility | Done (merged) |
| 9 | Architecture review of state and persistence | Architecture | Lead | Done |
| 10 | Reassess against the brief after 1–9 | Lead | Lead | Done |
| 11 | Review of the combined changes where the parallel work meets | Review | Agent: review | Done (merged) |
| 12 | Accessibility checks on the new screens; snack bars with Reduce motion; tab bar scaling; third walkthrough | Accessibility, usability | Agent: accessibility 2 | Done (merged) |
| 13 | Copy my data as a shared zip with photos (owner approved `docs/decisions/export.md` option 2) | Data, privacy | Agent: export (branch `agent/export`) | Done, awaiting the lead's review and merge; needs a device check |

## Completed

_(newest first)_

- **Independent verification (round 3, three agents that did not build
  the features):**
  - Every requirement marked done was traced to its code and a proving
    test in [docs/release/verification.md](docs/release/verification.md).
    Five requirements that had no test now have one.
  - Eight end-to-end journeys in `apps/kinfold/test/journeys_test.dart`
    cover:
    - set-up, a session and Progress;
    - a family photo through recall, editing, deleting and Undo;
    - a story;
    - My week;
    - settings surviving a restart;
    - reminders;
    - sharing and Delete everything;
    - a screen reader.
  - Bugs found and fixed, each with a test that failed first:
    - the My week message covered Save;
    - Story Recall and Memory Lane asked for "a story" when they needed
      one more;
    - Delete everything left text size and Reduce motion showing;
    - a session paused before the update read as done;
    - reminders could return after an interrupted Delete everything;
    - a share started before Delete everything could still open with
      the deleted data.
  - Reminders notice when the phone blocks notifications: a calm note in
    Your plan, and ignored reminders are not counted meanwhile.
  - One app clock (`lib/clock.dart`, `AppClock.now`) for everything that
    depends on the day, so journeys can move through days.

- **Round 3 (lead and three agents), merged on the branch; CI passed on
  `7db4203` for the test job, Android and iOS:**
  - CI now builds a release Android APK and an unsigned iOS app, and runs
    on `claude/` branches. The first Android build found two problems:
    Maven Central rate limits, fixed with a Gradle cache, and a crash in
    Android Lint itself, worked around by turning off the release lint
    gate.
  - Optional reminders, as local notifications: off by default, on the
    chosen days and time, at most one a day. After three are ignored,
    Today offers fewer days. Not available on the web.
  - "Share a copy of my data" shares a zip of the data, the photos and a
    plain README. "Copy as text" is kept as a second choice.
  - Adopted decisions:
    - with a screen reader, sight-only exercises are hidden and sessions
      adapt;
    - photos of the day get one new-card place a day;
    - Memory Lane is out of sessions;
    - the hearing question is removed;
    - backups stay allowed;
    - the recall cards end page explains that new words count once
      asked;
    - the Family page has a shorter opening line.

- **Share a copy of my data** (agent, branch `agent/export`; owner
  approved option 2 with photos):
  - New dependencies: `share_plus` 13.3.1 and `archive` 4.8.0 (privacy
    test allowlist and store declarations updated). No native files
    changed: share_plus needs no set-up on Android (its own provider and
    receiver, not exported, no permissions) or iOS (Swift Package
    Manager, iOS 13+; the app targets 15).
  - `data_export.dart` builds `kinfold-my-data-YYYY-MM-DD.zip` in Dart:
    `kinfold-data.json` (unchanged `exportJson`), `photos/family/<n>
    <name>.<ext>`, `photos/photos-of-the-day/<day>.<ext>` and a
    plain-English `README.txt` that names any photo it could not read.
  - `share_data.dart` builds it in another isolate, writes it to
    `kinfold-export` in the temporary folder, shares it (iPad origin set;
    mailto fallback off), then deletes it. Leftover copies, including
    share_plus's on Android, go at the next share, at start-up after an
    hour and in Delete everything.
  - Your data: "Share a copy of my data" is the main button, with what
    will happen said first; "Copy as text" is second and says other apps
    can read the clipboard.
  - Verified: `tool/check.sh` (cognikit 207, app 618); release web build
    in Chromium via Playwright: the zip downloads (JSON, photo decoded
    from its data: URL, README), Web Share and its cancel path work, no
    console errors, no other origins.
  - Needs a device: share sheet on Android, iPhone and iPad; open the zip
    in Files and Gmail; Delete everything leaves no copy.

- **Lead follow-ups:**
  - The "A new word" heading now comes before the word.
  - Your plan asks for the name once.
  - Screenshots retaken.
  - The README matches the code and links the release reviews.
  - The cognikit CHANGELOG is updated.
- **Accessibility and usability, second pass** (agent; "Third walkthrough"
  in [docs/usability](docs/usability/2026-12-25-walkthrough.md)):
  - At 200% text on a small phone, a family photo could be saved without
    a name. The form now checks every box and scrolls to the first error.
    Tell today's story does the same.
  - Every dialog scrolls at 200% text, so its buttons can always be
    reached.
  - Snack bars obey Reduce motion everywhere.
  - Tab bar words no longer break mid-word at 200%, and its icons and
    other fixed-size icons grow with the text.
  - Form questions sit above their boxes, so they are never cut off.
  - "Add a family photo" is a full-width button at the top of Family.
  - After stopping an exercise there is no tick and no mixed message.
    Today says "Carry on with Recall cards (2 of 3)".
  - Undo says "Family photo put back."; the "Kind of moment" choices are
    capitalised.
  - Guideline, small-phone and screen-reader checks cover the new
    screens.
- **Review of the combined work** (agent):
  - Fixed: Undo after deleting a family photo stayed usable after Delete
    everything and could restore a photo into the emptied app. Delete
    everything now closes any snack bar first.
  - Everything else where the parallel changes meet was checked and found
    correct.

- **Accessibility** (agent):
  - In dark mode, delete buttons are deep red with white words (over
    9:1).
  - Button icons grow with text: 18 at 100% to 27 at 200%.
  - Every exercise and its summary fit a 320 × 568 phone at 200% text,
    scrolling where needed.
  - Flutter's four guideline checks run on every exercise, rotating
    challenge and dialog, in light and dark.
  - Button labels no longer fade, which removes a 200 ms low-contrast
    flash on Remember the Letter.
  - Screen readers: the Quick Reactions circle is a button, dialogs are
    announced by their question, and reading order in dialogs is tested.
  - Reduce motion also covers dialogs and the tab highlight.

- **Security and privacy** (agent; see
  [docs/release/security-review.md](docs/release/security-review.md)):
  - Release logs give only the kind of error, never saved text.
  - Damaged data is set aside once rather than on every start, and is
    included in Copy my data.
  - Photo file names are checked; Delete photo can only remove Kinfold's
    own `photo_…` files; picked photos have a height limit.
  - An impossible saved reaction time no longer loses the session.
  - The web release, built by `tool/build_web.sh` (now used in CI), has a
    strict Content Security Policy. The lead checked it separately in
    Chromium: the app renders with no console errors.
  - New tests: Delete everything leaves no saved value or file; every
    screen opens with extreme saved values; Android and iOS settings.
- **Product** (agent):
  - A new word is taught first and asked on later days.
  - Only "Who is in the photo?" is required for a family photo, and every
    screen copes with the other fields left blank.
  - Relationships read "Tom, your grandson".
  - Undo for 10 seconds after deleting a family photo, which restores its
    recall cards exactly.
  - Today's session card agrees when the day already counts.

- **Reliable timing tests.** The recall quiz test now uses the test's own
  wall clock. The performance tests use the fastest of several runs.
- **Performance** (agent; see
  [docs/release/performance-review.md](docs/release/performance-review.md)):
  - With Reduce motion on, Quick Look now rebuilds 10 times per
    presentation instead of 55.
  - A name being typed in Your plan is saved when the app is put away.
  - Photos, saving, start-up and the web bundle were measured and found
    fine.
- **`tool/check.sh`** says clearly when Flutter is missing.
- **British English locale** for the app (`en-GB`), and `lang="en-GB"` on
  the web page.
- **Android release signing** reads `android/key.properties` (ignored by
  git) and falls back to the debug key. See
  [docs/release/android-signing.md](docs/release/android-signing.md).
- **Architecture review.**
  - Screens reach the `ChangeNotifier` stores through one `AppScope`
    (an `InheritedWidget`); stores save JSON through `KeyValueStore`,
    which tests replace with an in-memory version. This is sound.
  - Weakness: each screen keeps recall cards in step itself (`sync`,
    `removeMemory`, `removeSource`). This is mitigated because the recall
    cards screen reconciles every source when it opens.
  - Accepted for now; worth centralising if more card sources are added.

## Verification results

| When | Commit | Result |
|---|---|---|
| Independent verification | `agent/verify` (from `7db4203`) | `tool/check.sh`: format ok, analysis ok, cognikit 207, app 689 (676 before, plus 8 journeys and 5 tests for untested requirements), all passed. See [docs/release/verification.md](docs/release/verification.md) |
| Start | `0a5f1b3` | CI on `main` passed: format, analyze, both suites, release web build |
| Round 3, after independent verification and review | `ebafb6b` | Local `tool/check.sh`: cognikit 207, app 708 (including 8 journeys), all passed. GitHub Actions run 51861941568: test job and Android passed; iOS running |
| Round 3, all three features merged | `7db4203` | Local `tool/check.sh`: cognikit 207, app 676, all passed. GitHub Actions: test job, Android release APK (permissions: RECEIVE_BOOT_COMPLETED, VIBRATE, POST_NOTIFICATIONS, Android's own dynamic receiver; no INTERNET, no exact alarm) and iOS unsigned build: all passed |
| Round 3, CI with mobile builds | `658962a` | GitHub Actions run 51852335501: test job (format, analyze, both suites, web build with CSP), Android release APK, iOS unsigned release: all passed |
| Share a copy of my data | `agent/export` | `tool/check.sh`: format ok, analysis ok, cognikit 207, app 618, all passed. `tool/build_web.sh` release build; Playwright Chromium: download of the zip and Web Share both work, no console errors |
| Final, lead follow-ups | `2a2db3f` | `tool/check.sh`: format ok, analysis ok (no issues, infos included), cognikit 207 passed, app 594 passed. `tool/build_web.sh` release build with CSP (`main.dart.js` 3.1 MB); Chromium smoke test: set-up, Today, a session, Progress, My week, no console errors. (At that time CI did not run on this branch; it now runs on claude/ branches.) |
| After review and second accessibility pass | merge of `agent/a11y2` | `tool/check.sh`: cognikit 207, app 594, all passed |
| After all four first-wave merges | `c9e73df` | `tool/check.sh`: format ok, analysis ok, cognikit 207, app 557, all passed |
| After performance, product and security merges | merge of `agent/security` | `tool/check.sh`: format ok, analysis ok, cognikit 205, app 526, all passed. `tool/build_web.sh` release build with CSP; Chromium smoke test: no console errors |

## Blockers

These need the owner or an outside resource. They are written up with
options in [docs/decisions](docs/decisions/README.md).

| Blocker | Why it blocks |
|---|---|
| Encrypted storage | Needs a new dependency, which needs approval |
| Reminders | Needs a notifications plugin, a new dependency |
| Booster schedule | The owner must set the foundation length and rhythm |
| Licensed picture sets | Licensing must be arranged |
| App name and icon | The owner's choice |
| Claims, privacy policy and data declarations | Review by a qualified person |
| Android and iOS builds, Quick Look timing on real phones | This environment has no Android or iOS SDK |
| Testing with people aged 55 and over, and with screen-reader users | Needs real people |

## Outstanding work

What can be done without the owner is done. What is left:

1. **The blockers below**, in this order for a first store release:
   - app name and icon (the Android application ID depends on them);
   - review of the claims, privacy policy and data declarations;
   - an Android build signed with the upload key;
   - Quick Look timing on real phones;
   - testing with people aged 55 and over, including TalkBack and
     VoiceOver users.
2. **Product question:** reading a new word does not count as practising,
   so the day shows 0 practised and Progress shows Recall cards as "Not
   tried yet". Either count reading as a practised day (not as a score),
   or say on the Done page that words count once they are asked.
3. **Small points from the third walkthrough:**
   - set-up keeps nothing until it is finished;
   - pages are long at 200% on a small phone; a shorter opening line on
     Family would help.
4. **Latent risk:** cognikit's `FitOrScroll` uses `IntrinsicHeight`, so a
   `LayoutBuilder` placed inside a task built with it would fail. None
   does today.

## Is it production ready?

**The code is ready for release.**

- Every feature in the brief that does not wait on an owner decision is
  built.
- Formatting, analysis and 801 tests pass.
- The release web build runs with a strict Content Security Policy and no
  console errors.
- Security, performance and accessibility have each been reviewed, with
  the findings fixed or written up.

**The product is not yet ready for release**, because of the blockers
below. None of them can be done from here: they need decisions, a review
by a qualified person, real devices or real people.

## Known issues

- **For the owner to confirm:** in Switching, the two box questions stop
  growing at 150% text (36 pt), so the screen does not need to scroll on
  a typical phone at 200%.
- The 200% layout tests use Flutter's test font, which is wider than real
  fonts, so they overstate overflow. Real small phones should still be
  checked.

- On iOS, swipe-back is turned off on exercise pages so that leaving
  part-way can be confirmed. The back arrow still works.
- Browser storage holds about 30 photos (about 5 MB of local storage in
  all).
- If the app closes during the 10-second Undo after deleting a family
  photo, its file stays until Delete everything. A start-up sweep was
  rejected: if a store failed to load, it could delete real photos.
- The Content Security Policy applies only to builds made with
  `tool/build_web.sh`, because `flutter run -d chrome` needs inline
  scripts.
- Release logs give only the kind of error, so bug reports need steps to
  reproduce.

# Overnight engineering report: 24–25 December 2026

> Written at the end of an autonomous overnight session. Everything below
> is on the branch `claude/integration`, open as **draft** pull request
> [iclectic/naico#10](https://github.com/iclectic/naico/pull/10). Nothing
> was merged into `main` and nothing was deployed.

## Summary

- **Where things stand:** Kinfold now covers the brief's Train, Remember
  and Live parts end to end. It is built and tested for the web here; the
  Android and iOS projects are set up but were not built, as this
  environment has no Android or iOS SDK:
  - short and standard sessions, Today's challenge and Quick Look;
  - recall cards from your own photos, stories, photo of the day and new
    words;
  - My week, and Progress;
  - set-up and Your plan;
  - copy, correct and delete your data.
- **Accessibility:** contrast checked in light and dark, screen-reader
  semantics, 200% text (including a 320 × 568 phone), tablets.
- **Usability:** two walkthroughs as a first-time user aged about 70 led
  to about 25 changes in wording, feedback and layout.
- **Robustness:** damaged data, the clock set back, the app left open
  overnight, the app briefly inactive, copy failures.
- **Release preparation:** store listing, privacy policy and data
  declarations (all drafts), an original placeholder icon, and decision
  notes for every choice that needs the owner.
- **Quality gates:**
  - Every push ran formatting, analysis (zero issues, infos included) and
    both test suites.
  - CI now also builds the release web app.
  - A browser smoke test of the real build passes with no console errors.

| Measure | Value |
|---|---|
| Commits on `claude/integration` since `main` (`fe9814a`) | about 160 |
| Change | 196 files, about 24,400 lines added, 520 removed |
| App tests | 490 passing, 97% line coverage |
| cognikit tests | 202 passing, 97% line coverage |
| Analysis | No issues, infos included |
| CI | Passing (format, analyze, both suites, release web build) |
| `main` | Untouched since `fe9814a` |

## What was built tonight

Earlier in the night, before the 07:45 merge requested then, `main`
received the first four phases (PRs #1–#4 and #6). After that, under the
"keep improving, do not merge" instruction, everything went to
`claude/integration`.

### Train

- **Today's session:**
  - A short session (about 12 minutes: Quick Look, recall cards, Today's
    challenge) and a standard one (about 30 minutes, adding Memory Lane
    and Colour Words).
  - You can stop between exercises and carry on later the same day.
- **Quick Look** (speed exercise):
  - Frame-counted display with an adaptive staircase in milliseconds.
  - Says calmly when a picture did not show properly, and says when the
    browser cannot time it.
- **Today's challenge:** everyday maths, patterns, words and switching,
  taking turns by day, with five levels each and a calm "No extra time"
  switch-cost result.
- **Interruptions:** timed exercises pause when the app leaves the
  foreground. Switching also pauses when the app is briefly inactive, for
  example during a call.

### Remember

- **Recall cards:**
  - Try first, then **Show me**, then **I remembered**, **I partly
    remembered** or **I did not remember**.
  - Reviews after 1, 3, 7, 14, 30 and 60 days.
  - At most 5 new cards and 20 reviews a day.
  - **Rest this photo**, **Skip** a story and **Rest this word**.
- **Photo of the day:** asked about a few days later. It has a list of
  past photos with notes you can edit, and an eight-week beginner
  photography course with "I tried week N".
- **Learn a new word:** 73 original word cards, at most one new word a
  day, which can be turned off.
- **Family photos and stories** can be edited and deleted. Edits are
  saved against the current item, so a photo rested or removed meanwhile
  is handled.

### Live

- **My week:** choose and tick weekly habits.
- **Progress:** per-exercise trends with exercises you have tried first.
  It compares like with like when a screen reader is used.

### Set-up, settings and your data

- **Set-up:**
  - Name, text size, goals, days, time of day, glasses and hearing, and
    a two-minute practice.
  - Honest wording, screen-reader states and a working back button.
- **Your plan:** change everything later, including your name and new
  words.
- **About Kinfold:** the version, what Kinfold is and is not, and
  open-source licences.
- **Your data:**
  - Copy my data, documented part by part in
    `docs/your-data-format.md`, with a test that keeps the document
    complete.
  - Delete everything, which also removes photo files without following
    links.
  - Says so when copying fails.

### Accessibility

- **Rules:** 7:1 text contrast and 3:1 graphics in light **and dark**
  themes, 18 pt minimum text, 48 dp targets, and text up to 200%.
- **Screen readers:** headings, photo descriptions that never give away a
  quiz answer, exercise cards read as one sentence, live feedback, and
  more time for timed tasks.
- **Tablets:** the app stays in a readable centred column; phones on
  their side keep the full width.

### Robustness

- **Damaged or unusual data:** the app opens, and every tab loads, with
  every saved value damaged or dated in the future.
- **Left open overnight:** the tabs are rebuilt for the new day.
- **Errors:** release builds show a calm message instead of a grey box.
- **Saved data** is versioned, with migrations at start-up.
- **Performance:** with a year of use, saves take about 1 ms (down from
  24 ms) and Progress rebuilds are 2–5 times faster.

### Usability (from the walkthrough)

- Plain seconds instead of milliseconds; clearer weekly counts; a "done"
  state on Today; errors that clear on typing; safe delete dialogs;
  "Stop this exercise?"; plain names ("Stop asking about this photo",
  "Family photos and stories"); clearer recall answers; story boxes
  reduced to two required; buttons and the top bar that grow with text.

- From the second walkthrough: in a session, Stop goes on to the next
  exercise; the set-up name error clears; calmer wording for words;
  "Delete photo" everywhere; "Save my week" always explains itself.

### Release preparation

- **Drafts:** store listing, privacy checklist, privacy policy, and Play
  and App Store data declarations. The claims check reads all of them.
- **Privacy is guarded by tests:**
  - The release Android app has no internet permission.
  - There is no network code.
  - Dependencies are pinned to a reviewed list.
- **Icon:** an original placeholder (`tool/make_icons.py`) replaces
  Flutter's logo, and the web manifest uses Kinfold's colours.
- **cognikit:** every public member is documented (the lint is now on),
  with a changelog, a current description and a tested spaced-recall
  example.

## How the work was organised

- **One integration branch.** Feature agents each worked in their own
  worktree and branch, and were merged into `claude/integration` only after
  `tool/check.sh` passed on the merged tree.
- **Reviews.** Six independent read-only reviews (code, recall logic,
  screen readers, dark mode, and the usability fixes) found 1 HIGH,
  several MEDIUM and many LOW issues. Every HIGH and MEDIUM was fixed, or
  written up where it needs a decision.
- **Second walkthrough.** Confirmed most fixes, and found that stopping
  one exercise ended the whole session; that and seven smaller points
  were fixed. What is left is listed in the usability write-up.
- **Interruption.** Work paused from about 04:10 to 06:10 UTC on a usage
  limit; the second usability walkthrough was cut short by it.
- **Usability.** A walkthrough as a first-time user aged about 70, using
  the real web build, found 15 problems; all were fixed or written up
  (`docs/usability/2026-12-25-walkthrough.md`). A review of those fixes
  found one real layout bug (My week on a small phone at 200% text) and
  five smaller issues, all fixed or documented.

Specialised agents, each on its own branch (all pushed, all merged into
`claude/integration`):

| Branch | Work |
|---|---|
| `claude/speed-timing` | Frame-counted Quick Look, honest web timing note |
| `claude/challenges`, `claude/challenge-fixes` | Today's challenge rotation, five levels, switch cost |
| `claude/photo-of-the-day`, `claude/photo-gallery` | Photo of the day, list of past photos, notes, course |
| `claude/edit-memories` | Editing family photos and stories safely |
| `claude/performance` | Faster saves and Progress with a year of data |
| `claude/new-learning` | Learn a new word: 73 original cards |
| `claude/screen-reader` | Screen-reader semantics and timing |
| `claude/dark-mode` | Dark theme at 7:1, shapes and dots for dark backgrounds |
| `claude/cognikit-docs`, `claude/cognikit-docs-2` | Every public cognikit member documented |
| `claude/plain-results` | Results in plain seconds, early-tap message, countdown |
| `claude/forms` | Errors clear on typing, safe delete dialogs, name autosave, stop question |
| `claude/naming` | Plain wording ("Stop asking about this photo") and consistent names |

Read-only agents: six reviews, two usability walkthroughs (the second
cut short) as a
first-time user aged about 70, and one accessibility review.

## Tests and checks

- **Every push:** `tool/check.sh` ran formatting, analysis and both
  suites first; nothing was pushed red.
- **Accessibility tests:** 7:1 contrast for every colour pair in light
  and dark; 18 pt minimum text; 48 dp targets; every screen at 200% text,
  and now every tab and Settings on a 320 × 568 phone at 200%; screen-
  reader semantics; reduce motion from Kinfold's switch or the phone's.
- **Guard tests:** claims (app, store listing and release drafts),
  British spelling, privacy (no internet permission in the release
  Android app, no network code, a fixed list of dependencies) and the
  data-format document staying complete.
- **Robustness tests:** damaged saved data on every key, a clock set back,
  a new day while open, failing saves, failing copy, photos that fail to
  load.
- **Browser:** a smoke test of the real web build (set-up, reload,
  session) with no console errors, plus screenshots looked at by eye.

## Waiting for the owner

These need a decision, a licence, a device or people. Each has a note in
`docs/decisions/` or `docs/release/` with options and a recommendation.

| Needs | Why it waits | Note |
|---|---|---|
| Encrypted storage | New dependency | `docs/decisions/encrypted-storage.md` |
| Optional reminders, and whether set-up keeps the time-of-day question | New dependency, wording | `docs/decisions/reminders.md` |
| Phone backups setting | Changes what the app promises | `docs/decisions/backups.md` |
| File-based export instead of the clipboard | New dependency | `docs/decisions/export.md` |
| Session lengths | Must be timed with real people | `docs/decisions/session-lengths.md` |
| Photo-of-the-day card order, boosters, quizzes in sessions | Product choices | `docs/decisions/` |
| Visual exercises with a screen reader | Product choice | `docs/decisions/colour-words-screen-readers.md` |
| Glasses and hearing questions | Product choice | `docs/decisions/sight-and-hearing.md` |
| App icon, final name and trademark check | Design and legal | `docs/decisions/app-icon.md` |
| Quick Look timing on real 60 Hz and 120 Hz phones | Needs devices | `ROADMAP.md` |
| An Android build | No Android SDK in this environment | CI builds web only |
| Human review of `claims.md`, store listing, privacy policy and data declarations | Must be a person; legal | `docs/release/` |
| Testing with older people and with screen-reader users | Needs people | `ROADMAP.md` |
| Licensed picture set, pricing, word-list review | Owner decisions | `ROADMAP.md` |
| Merging draft PRs #7–#11 | Owner review; main was not touched tonight | GitHub |

## Known limitations

- **Web storage:** in a browser, photos are kept inside browser storage
  (roughly 30 photos). Kinfold now says when a save fails, and the README
  says so; phones have no such limit.
- **iOS swipe-back** is off on exercise pages so that leaving part-way can
  be confirmed; the back arrow still works (noted in
  `exercise_exit_guard.dart`).
- **Timing on the web** cannot be frame-exact; Quick Look says so.
- **Not covered by automated tests:** the answer clock pausing during the
  stop question (it uses a real stopwatch), and a session crossing
  midnight (the session screen has no test clock). Both are small, and
  reviewed by reading.
- **From the second walkthrough, not yet changed:** a new word is asked
  before it is taught; adding a family photo needs six boxes; icons do
  not grow with text. See `docs/usability/2026-12-25-walkthrough.md`.
- **Words cannot be turned back on** once "Stop asking about this word"
  is tapped; the app says so.

## Suggested next steps

1. Review and merge the draft PRs in order (#7–#11), starting with #10,
   which contains everything.
2. Decide the items in the table above, starting with the name, icon and
   human review of `claims.md`, as they block store submission.
3. Build for Android and iOS on a machine with the SDKs, and time Quick
   Look on real phones.
4. Test with five to eight people aged 55–80, including one or two who use
   a screen reader, using the walkthrough reports as a guide.
5. Then reminders and a file export, if approved.

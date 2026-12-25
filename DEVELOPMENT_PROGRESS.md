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
| 1 | Teach a new word before quizzing it | Product, frontend | Agent: product | In progress |
| 2 | Lighter Add a family photo form | Frontend | Agent: product | In progress |
| 3 | Relationship capitalisation | Frontend | Agent: product | In progress |
| 4 | Undo after deleting a family photo | Frontend | Agent: product | In progress |
| 5 | Practised day vs Today's session card | Product | Agent: product | In progress |
| 6 | Security and privacy audit and fixes | Security | Agent: security | In progress |
| 7 | Performance audit and fixes | Performance | Agent: performance | Done (merged) |
| 8 | Accessibility: dark-mode delete colour, icons in buttons, semantics sweep | Accessibility | Agent: accessibility | In progress |
| 9 | Architecture review of state and persistence | Architecture | Lead | Done |
| 10 | Reassess against the brief after 1–9 | Lead | Lead | To do |

## Completed

_(newest first)_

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
| Start | `0a5f1b3` | CI on `main` passed: format, analyze, both suites, release web build |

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

## Known issues

- On iOS, swipe-back is turned off on exercise pages so that leaving
  part-way can be confirmed. The back arrow still works.
- Browser storage holds about 30 photos.

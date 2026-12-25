# Contributing to Kinfold

Thank you for helping. Kinfold is for adults aged 40 and over, many of
them new to smartphones, so a few rules matter more here than usual.

## Before you push

```bash
tool/check.sh
```

This runs formatting, analysis (no issues, infos included) and both test
suites, exactly as CI does. CI also builds the web app in release mode
with `tool/build_web.sh`, which adds a strict Content Security Policy. Use
that script for any web build that people will use.

## Words

- **British English**, plain and calm: "practise" (verb), "practice"
  (noun), "colour", "programme".
- **No health claims.** Kinfold is practice, not treatment. The claims
  check (`apps/kinfold/test/claims_test.dart`) fails the build if a
  restricted word (for example dementia, prevent, delay, protect, treat,
  detect, risk, decline, diagnose, IQ) appears in the app, the store
  listing or the release drafts, unless the exact sentence is in
  `apps/kinfold/claims.md`, where every sensitive sentence is reviewed by
  a person. Never invent a study or a statistic.
- **No blame or pressure:** no streaks lost, no "you failed". Say what
  happened and what to do next.

## Accessibility

These are tested; please keep them passing and add your screen to the
checks in `apps/kinfold/test/accessibility_test.dart`:

- Text at least 18 pt, and layouts that work at 200% text.
- Text contrast at least 7:1 and graphics at least 3:1, in light **and**
  dark themes.
- Touch targets at least 48 × 48 dp, and a word beside every icon.
- Headings marked with `Heading`, photos described without giving away a
  quiz answer, and feedback announced once.
- Respect Reduce motion (Kinfold's switch or the phone's).

## Privacy

Nothing leaves the device. `apps/kinfold/test/privacy_test.dart` fails if
the release Android app gains internet access, if network code appears,
or if a dependency is added. A new dependency needs a good reason, a
check of what it collects, and an update to
`docs/release/store-data-declarations.md`.

## Saved data

- Data is saved as JSON through `PersistedList` and `KeyValueStore`.
- To change a saved format, add a migration at the end of
  `kinfoldMigrations` in `apps/kinfold/lib/data/migrations.dart`. Never
  edit a migration that has shipped.
- New saved values belong in Copy my data (`exportJson`) and in
  `docs/your-data-format.md` (a test checks this), and must be removed by
  Delete everything.

## Decisions

Product choices that need the owner (anything with cost, legal,
licensing, design direction or new dependencies) are written up in
`docs/decisions/` with options and a recommendation, rather than built.

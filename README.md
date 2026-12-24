# Kinfold

**Family-powered brain health.** Kinfold turns a family's own photos and
stories into gentle memory games for older adults, and quietly tracks how
their thinking skills change over months.

> Kinfold supports brain health. It is not a medical device and does not
> diagnose any condition.

## Why

- **Cognitive stimulation** built from the player's own life, not strangers'
  faces.
- **Social connection**: grandchildren and other family members add photos
  and stories. Loneliness is a known, modifiable dementia risk factor.
- **Reminiscence**: every answer, right or wrong, ends with the story behind
  the photo.
- **A "cognitive weather report"**: each game is compared with the player's
  own early baseline. A sustained dip prompts a gentle suggestion to talk to a
  GP; it never diagnoses.

## What's in this repo

```
apps/kinfold        Flutter app (Android, iOS, web)
packages/cognikit   Open-source cognitive tasks + scoring + trend analysis
```

### App features (v0.1)

| Tab | What it does |
|---|---|
| Today | Mind Garden (one flower per game; nothing is ever lost), streak, suggested games |
| Games | Memory Lane, Quick Reactions, Colour Words (Stroop), Remember the Letter (1-back) |
| Family | Shared memories; add a new one with who, where, when and the story |
| Trends | Sparkline and baseline comparison for every game |

Accessibility: 15% larger text, 56 dp+ touch targets, always-visible tab
labels, screen-reader labels, light and dark themes.

## Run it

Needs Flutter 3.50 or later (Material is imported from `package:material_ui`).

```bash
flutter pub get
cd apps/kinfold
flutter run                                  # sample family + demo history
flutter run --dart-define=KINFOLD_DEMO=false # start empty
```

Tests:

```bash
(cd packages/cognikit && flutter test)
(cd apps/kinfold && flutter test)
```

## Roadmap

1. Photo picker and voice-note captions for memories
2. On-device storage (Drift) and family sync
3. Story Thread: record a daily memory, get quizzed on it later
4. Family Circle: turn-based games with grandchildren
5. Pilot with a university ageing-research group or care home
6. Publish `cognikit` to pub.dev

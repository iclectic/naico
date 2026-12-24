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
- **Delayed recall**: the player tells a short story each day, and Story
  Recall asks about it on later days. Remembering after a delay is one of the
  measures most sensitive to early memory change.
- **A "cognitive weather report"**: each game is compared with the player's
  own early baseline. A sustained dip prompts a gentle suggestion to talk to a
  GP; it never diagnoses.

## What's in this repo

```
apps/kinfold        Flutter app (Android, iOS, web)
packages/cognikit   Open-source cognitive tasks + scoring + trend analysis
```

### App features (v0.2)

| Tab | What it does |
|---|---|
| Today | Mind Garden (one flower per game; nothing is ever lost), streak, "Tell today's story", suggested games |
| Games | Memory Lane, Story Recall, Quick Reactions, Colour Words (Stroop), Remember the Letter (1-back) |
| Family | Shared memories with real photos (gallery or camera); add or remove; try a sample family |
| Trends | Sparkline and baseline comparison for every game |

Everything is saved on the device: memories, stories and every game
session, so trends build up over months. A first-launch screen asks for the
player's name.

Accessibility: 15% larger text, 56 dp+ touch targets, always-visible tab
labels, screen-reader labels, light and dark themes.

## Run it

Needs Flutter 3.50 or later (Material is imported from `package:material_ui`).

```bash
flutter pub get
cd apps/kinfold
flutter run                                 # real app, saved on device
flutter run --dart-define=KINFOLD_DEMO=true # sample family, stories and
                                            # 3 weeks of made-up history
                                            # (kept in memory, never saved)
```

Tests:

```bash
(cd packages/cognikit && flutter test)
(cd apps/kinfold && flutter test)
```

## Roadmap

1. Voice notes with on-device transcription, for stories and photo captions
2. Family sync, so relatives can add memories from their own phones
3. Family Circle: turn-based games with grandchildren
4. Move storage to Drift (SQLite) and add export for research partners
5. Pilot with a university ageing-research group or care home
6. Publish `cognikit` to pub.dev

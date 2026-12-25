# What is in "Copy my data"

Today → Your data → **Copy my data** gives everything Kinfold has saved
about you, as one block of JSON text. This page explains each part, so the person, or
anyone they choose to share it with, can read it.

Photos themselves are not included: only the name of each photo file on
the phone (or "photo (web)" in the web version).

| Part | What it holds |
|---|---|
| `name` | The name given at set-up |
| `memories` | Family photos: `id`, `personName`, `relationship`, `place`, `year`, `caption`, `addedBy`, `scene` (the built-in picture used when there is no photo), `imagePath`, `resting` (true after **Stop asking about this photo**: left out of exercises) |
| `stories` | Stories: `id`, `toldAt` (date and time), `title`, `text`, `who`, `where`, `skipped` (true after **Stop asking about this story**: left out of recall cards) |
| `photosOfTheDay` | `id`, `takenOn` (date), `imagePath`, `note`, `resting` (true after **Stop asking about this photo**) |
| `sessions` | One entry per exercise played: `taskId`, `domain`, `startedAt`, and `trials`. Each trial has `correct`, `rtMs` (time to answer in milliseconds, when timed), `condition`, and `data` (details of what was shown) |
| `weeklyPlans` | My week: `weekStart` (Monday), `habitId`, `timesDone` |
| `recallCards` | One per recall card: `cardId`, `step` (how far along the review intervals), `due` (next review date), `lastRating` (gotIt, partly or notThisTime), `firstSeen`, `lastSeen` |
| `preferences` | Set-up choices: `goals`, `days`, `timeOfDay`, `readingGlasses`, `hearingAid`, `learnWords`, `restedWords` |
| `quickLookDifficulty` | How long Quick Look shows the picture now, and its recent answers |
| `challengeLevels` | The level reached in each of Today's challenges (1 to 5) |
| `photographyCourseWeeksTried` | Weeks of the photography course ticked "I tried week N", as text such as `"1,3"` |
| `settings` | `textSize` and `reduceMotion` |
| `unreadable` | Usually empty. If saved data was ever damaged (for example by the phone switching off part-way through saving), the part Kinfold could not read is kept exactly as it was, so nothing is lost without a word. Each entry is named after where it was saved, such as `stories.v1.unreadable`, and holds the original text |

## Not included

A few values only help Kinfold keep its place, and say nothing about the
person, so they are left out of the copy. **Delete everything** removes
them too.

- The version of the saved data (`schema.version`), used when Kinfold is
  updated.
- Where an unfinished session stopped today, so it can carry on.
- The day the last new word was added, so there is at most one a day.

## Card ids

A recall card id names what it asks about: `memory:<memory id>:who` (or
`:where`), `story:<story id>:what`, `daily:<photo id>:what`, or
`word:<word>:meaning`. A
card whose photo or story was removed no longer appears.

## Keeping this page right

When a new part is added to `exportJson` in
`apps/kinfold/lib/features/your_data/your_data_screen.dart`, add it here.
A test checks that every top-level part is listed on this page.

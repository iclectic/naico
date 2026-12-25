# What is in "Copy my data"

Today → Your data → **Share a copy of my data** makes one zip file with
everything Kinfold has saved about you, photos included, and opens the
phone's share sheet so you choose where it goes (on a computer, the
browser usually saves it to Downloads). This page explains each part, so
the person, or anyone they choose to share it with, can read it.

## The zip file

It is named `kinfold-my-data-YYYY-MM-DD.zip`, after the day it was made,
and holds:

| File | What it is |
|---|---|
| `kinfold-data.json` | Everything as JSON text, described part by part below |
| `photos/family/<n> <name>.<ext>` | Each family photo that has a photo file. `<n>` is its place in `memories` (the first is 1), and `<name>` is who is in it, kept to letters, digits, spaces, hyphens and apostrophes |
| `photos/photos-of-the-day/<YYYY-MM-DD>.<ext>` | Each photo of the day, named after `takenOn` |
| `README.txt` | A short explanation in plain English. If a photo file could not be found or read, it is left out and named here |

Photos are exactly the files Kinfold keeps: on phones, its copies in the
app's own folder; on the web, the photos decoded from where the browser
keeps them. Family photos shown with a drawing have no file.

The zip is written to a folder of Kinfold's own in the app's temporary
folder and deleted when the share sheet closes. Any copy left behind (on
Android the share sheet keeps one until the next share) is removed at the
next share, when Kinfold starts and it is over an hour old, and by
**Delete everything**.

**Copy as text**, below it, copies `kinfold-data.json` alone to the
clipboard, for anyone who cannot share a file. Other apps can read the
clipboard, which the page says.

## kinfold-data.json

In the JSON, photos are named by their file name on the phone (or
"photo (web)" in the web version); the files themselves are in the zip.

| Part | What it holds |
|---|---|
| `name` | The name given at set-up |
| `memories` | Family photos: `id`, `personName`, `relationship`, `place`, `year`, `caption`, `addedBy` (only `personName` is always filled in: the other text is empty and `year` is 0 when not given), `scene` (the built-in picture used when there is no photo), `imagePath`, `resting` (true after **Stop asking about this photo**: left out of exercises) |
| `stories` | Stories: `id`, `toldAt` (date and time), `title`, `text`, `who`, `where`, `skipped` (true after **Stop asking about this story**: left out of recall cards) |
| `photosOfTheDay` | `id`, `takenOn` (date), `imagePath`, `note`, `resting` (true after **Stop asking about this photo**) |
| `sessions` | One entry per exercise played: `taskId`, `domain`, `startedAt`, and `trials`. Each trial has `correct`, `rtMs` (time to answer in milliseconds, when timed), `condition`, and `data` (details of what was shown and the answer given; for Quick Look this includes how long the picture was on screen and the screen's frame timing, which shows how often the phone's screen refreshes) |
| `weeklyPlans` | My week: `weekStart` (Monday), `habitId`, `timesDone` |
| `recallCards` | One per recall card: `cardId`, `step` (how far along the review intervals), `due` (next review date), `lastRating` (gotIt, partly or notThisTime), `firstSeen`, `lastSeen` |
| `preferences` | Set-up choices: `goals`, `days`, `timeOfDay`, `readingGlasses`, `learnWords`, `restedWords`, and `hearingAid` only in data from earlier versions, which asked about hearing aids |
| `reminders` | The optional reminder: `on` (true when reminders are on), `countFrom` (when they were turned on, or the days or time last changed), `suggestionAnsweredAt` (when Today last offered fewer days and you answered; it is not offered again for four weeks), `blockedSince` (when Kinfold found that your phone's settings were not letting it show notifications while the reminder was on; empty when they are allowed or this is not known). The reminders themselves are local notifications kept by the phone, never sent over the internet |
| `quickLookDifficulty` | How long Quick Look shows the picture now, and its recent answers |
| `challengeLevels` | The level reached in each of Today's challenges (1 to 3) |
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

## Ids

The `id` of a family photo, story or photo of the day is the moment it was
added, counted in millionths of a second since 1 January 1970. It says when
the item was added, and nothing else; Kinfold uses it to keep track of the
item, for example to tie a recall card to its photo.

## Card ids

A recall card id names what it asks about: `memory:<memory id>:who` (or
`:where`), `story:<story id>:what`, `daily:<photo id>:what`, or
`word:<word>:meaning`. A
card whose photo or story was removed no longer appears.

## Keeping this page right

When a new part is added to `exportJson` in
`apps/kinfold/lib/features/your_data/your_data_screen.dart`, add it here
and to `exportJsonParts` in `data_export.dart` (which the README in the
zip lists). Tests check both.

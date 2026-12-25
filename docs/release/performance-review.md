# Performance review

Date: 25 December 2026. Branch: `agent/performance`.

Kinfold is for older adults on modest phones, so this review looked for
measurable costs only: work done on every frame, photos decoded larger
than shown, data written more often than needed, and work before the
first frame. Speculative micro-optimisation was left out on purpose.

An earlier pass (`apps/kinfold/test/performance_test.dart`, with a
seeded year of use in `test/fixtures/year_of_use.dart`) already covers the
data paths: start-up decoding, saves, recall sync, Progress scores and
each tab's build. Its timings are printed on every test run (lines
starting `perf:`).

## Summary

| Area | Finding | Status |
|---|---|---|
| Quick Look frame loop (Reduce motion) | Whole task rebuilt on every frame of the pictures and mask: 55 builds per presentation | **Fixed**: 10 builds |
| Quick Look frame loop (normal) | 3 builds per presentation (pictures, mask, question); nothing per frame | Already fine; now tested |
| Photo decoding | Photos decoded at layout width × device pixel ratio, never upscaled | Already fine; now tested |
| Photo size at pick time | 1600 px / quality 85 on phones, 900 px / quality 70 on the web | Already fine; left unchanged |
| Name autosave | Saved 600 ms after the last key press; lost if the app was closed in that moment | **Fixed**: saved when the app is hidden |
| Other saves | Per session, per card rating, per staircase step; item JSON reused | Already fine (earlier pass) |
| Start-up | No photo is decoded before the first frame | Already fine |
| Web bundle | `main.dart.js` 3.14 MB (928 KB gzipped); no app assets; icon font tree-shaken | No action needed |
| Share a copy of my data | The whole zip, and every photo in it, built in memory: about twice the photos' size held at once | **Fixed** on phones: streamed to the file, one photo at a time |

## Measurements

### Quick Look (speed exercise)

`packages/cognikit/lib/src/widgets/speed_task.dart` runs a `Ticker` while
the pictures and mask are shown and counts frames. With Reduce motion
on, the picture fades in over its first frames and a card fades in over
it. The code called `setState` on **every** frame of both phases, though
the opacity only changes for a few of them.

Measured with a widget test that counts how many times the whole task is
rebuilt from the first picture frame to the question, at default timings
(24 frames of pictures, 30 of mask, 60 Hz):

| Mode | Before | After |
|---|---|---|
| Reduce motion on | 55 builds | 10 builds |
| Reduce motion off | 3 builds | 3 builds |

The task now rebuilds only when an opacity actually changes. What is
shown, and for how many frames, is unchanged (the existing frame-exact
tests still pass). Tests: `the pictures and mask do not rebuild the task
every frame` and `reduce motion rebuilds the task only while fading` in
`packages/cognikit/test/speed_test.dart`.

### Photos

`apps/kinfold/lib/widgets/memory_photo.dart` already passes
`cacheWidth` = layout width × device pixel ratio to `Image.file` and
`Image.memory`, which wraps the provider in a `ResizeImage` with
upscaling off. On a 1080-pixel-wide phone a 1600 × 1200 photo is decoded
at 1080 × 810 (about 3.5 MB of pixels instead of 7.7 MB), and a
900-pixel web photo stays at 900. Decoded `data:` URL bytes are kept in a
small (24-entry) cache so rebuilds reuse the same decoded image.

Lists (Family, Photos of the day) use `ListView`, which only builds the
cards on or near the screen, so photos further down are not decoded
until scrolled to.

A test now checks the decode size (`shows a data: URL photo from memory`
in `apps/kinfold/test/screens_test.dart`).

Photos are picked at most 1600 px wide at quality 85 on phones, and 900
px at quality 70 on the web (`apps/kinfold/lib/data/photo_store.dart`).
These were left unchanged: a smaller web size would hold more photos,
but would be visibly softer on a full-width card, and the gain could not
be measured here without a browser and real photos. The README's
"roughly 30 photos" figure was therefore not changed.

### Saving

- `PersistedList` reuses each item's JSON between saves and runs writes
  one at a time, dropping superseded ones. The earlier pass measured one
  small save at 0.2–1.6 ms with a year of data (9 ms with four years).
- Sessions are saved once at the end; Quick Look saves its small
  staircase state after each scored trial; card ratings save once per
  card. None of these is per keystroke or per frame.
- The only autosave text field, the name in Your plan, waits 600 ms after
  the last key press. It already saved when the page was left; it now
  also saves straight away when Kinfold is hidden (put in the background),
  so the name is not lost if the phone then closes the app. Test: `a name
  typed in Your plan is kept when Kinfold is put away` in
  `apps/kinfold/test/onboarding_test.dart` (fails without the change).

### Start-up

Before the first frame, `main.dart` finds the app folders
(`PhotoStore.init`), opens saved preferences, runs migrations and
decodes the saved JSON. Photos are not read or decoded at start: only the
file name or `data:` URL string is loaded. The earlier pass measured
decoding a year of data at about 31 ms (JIT, test machine).

### Web bundle

`flutter build web --release --no-web-resources-cdn -o /tmp/perfweb`:

| File | Size |
|---|---|
| `main.dart.js` | 3,143,365 bytes (927,948 gzipped) |
| `assets/fonts/MaterialIcons-Regular.otf` | 11,380 bytes (tree-shaken from 1,645,184) |
| `assets/fonts/fallback/Roboto-Regular.ttf` | 171,676 bytes |
| `assets/NOTICES` | 1.4 MB (licence text, fetched only by the licences page) |

`apps/kinfold/pubspec.yaml` declares no assets or fonts of its own, so
there is nothing unused to remove. The CanvasKit/Skwasm files are
Flutter's renderer, bundled locally because of `--no-web-resources-cdn`
(Kinfold makes no network requests).

### Share a copy of my data

"Share a copy of my data" used to put every photo's bytes into an
`Archive`, encode the whole zip into a second buffer, send that back to
the main isolate and write it to a file. Everything was held at once:
the photos plus the zip, about twice the photos' size. Someone with a few
hundred photos could see Kinfold closed by Android for using too much
memory.

On phones and tablets the background isolate now writes the zip straight
to its file (`writeDataExportFile` in
`apps/kinfold/lib/features/your_data/data_export.dart`, using `archive`'s
`ZipEncoder.startEncode`/`add`/`endEncode` and an `OutputFileStream`
with a 256 KB buffer). Each photo is read, written and let go before the
next is read, and only a short summary (the photo count and the photos
that could not be read) goes back to the main isolate. The zip is the
same, byte for byte: same entries, names, order, compression and dates.

Measured with 300 generated files of 500 KB each (146.5 MB of photos), a
stand-alone AOT-compiled Dart program doing exactly the old and the new
steps, three runs each, on the shared test machine:

| | Before | After |
|---|---|---|
| Time to make the zip | 487–527 ms | 298–367 ms |
| Photo and zip bytes held at once | 293 MB (all photos + whole zip) | 1 MB at most (one photo + write buffer) |
| Peak memory of the whole process (max RSS) | 450 MB | 40–41 MB |
| Zip | 146.5 MB | 146.5 MB, identical (`cmp`) |

The memory needed no longer grows with the number of photos. The test
`on phones the zip is streamed to its file, one photo at a time, and
reads back exactly` (`apps/kinfold/test/data_export_test.dart`) checks,
with 300 photo files on disk, that before each photo is read every
earlier one is already in the file (at most the write buffer and one
photo behind), and that the file matches the in-memory zip and reads back
exactly. It fails with the old approach, which wrote nothing until the
end.

On the web there are no files: photos are already held as `data:` URLs.
The zip is still made in memory, but each photo is now decoded only when
it is written, and the zip's buffer is sized from the photos up front so
it is not copied as it grows. Previously every photo was decoded at once
and the zip was then encoded into a second buffer. This was not measured
in a browser.

## Not done, and why

- **Parallel start-up platform calls.** `PhotoStore.init` and
  `PrefsStore.open` run one after the other before the first frame. They
  could run together, but the saving could not be measured here, so it
  was left.
- **Web photo storage.** All web photos live inside one saved value
  (`memories.v1`), so any change to a memory rewrites every photo's
  `data:` URL to browser storage. This is bounded by the browser's
  storage limit (roughly 30 photos) and could not be timed without a
  browser; moving web photos to IndexedDB would need a new dependency
  and is a product decision.
- **Timing-based tests under load.** Two timing tests
  (`performance_test.dart`: `data saving after one small change`;
  `recall_quiz_test.dart`: `time away from the app is not counted as
  answer time`) failed once while the machine was heavily loaded (load
  average about 10 on 4 cores) and passed on re-run. They are not
  affected by these changes.

## Verification

- `tool/check.sh`: All checks passed (formatting, analysis, both test
  suites).
- `flutter build web --release --no-web-resources-cdn`: built.

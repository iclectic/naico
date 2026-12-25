# Security and privacy review

> Reviewed 25 December 2026 against the code on branch `agent/security`.
> Not a penetration test, and not legal advice. Repeat before each
> release, and after any change to saved data, photos or the platforms.

Kinfold has no servers, accounts or network code, so the things that
matter are: what stays on the phone, whether damaged or edited saved data
can break the app or lose anything, whether Delete everything really
deletes, and what can be read from outside the app (logs, clipboard,
backups, the web page).

Severity: **High** (data exposed or lost in normal use), **Medium** (could
expose or lose data in a plausible case), **Low** (hardening, or needs
someone who already has the unlocked phone).

## Findings

| # | Area | Finding | Severity | Status |
|---|---|---|---|---|
| 1 | Logging | Release logs could quote personal data: a `FormatException` from `jsonDecode` quotes the damaged saved text (a story, a name), and Flutter's own error reports print messages in full. Logs can be read over USB with developer tools. | Medium | **Fixed.** Every log line goes through `logProblem` (`lib/logging.dart`), which gives only the kind of error in release builds; framework and uncaught errors are reported the same way. `test/logging_test.dart` |
| 2 | Saved data | Damaged data was kept aside again at every start, under a new key each time, until the list next changed: storage grew with every launch. | Medium | **Fixed.** A copy is kept only if the same text is not already kept. `test/persistence_test.dart` |
| 3 | Right of access | Those kept-aside copies hold the person's own words but were not in Copy my data. | Low | **Fixed.** Exported under `unreadable`; described in `docs/your-data-format.md`. |
| 4 | Photos | The picked photo's file extension was used as given in the saved file name. | Low | **Fixed.** Only a short, plain extension is kept, else `.jpg`. `test/photo_test.dart` |
| 5 | Photos | A damaged saved photo value could make Delete photo remove another file in the documents folder, and `..` resolved to the folder itself. | Low | **Fixed.** Only Kinfold's own `photo_…` copies are ever deleted; odd names resolve to nothing. `test/photo_test.dart` |
| 6 | Photos | Picked photos were limited in width only, so a long screenshot stayed very tall and was decoded large each time it was shown. | Low | **Fixed.** Height is limited too (3,200 px on phones, 1,800 on the web). Photos are decoded at display width (`cacheWidth`). |
| 7 | Saved data | An impossible saved reaction time (infinity, from `1e400`) made the whole exercise session unreadable. | Low | **Fixed** in cognikit: the time is dropped, the session kept. |
| 8 | Copy my data | The guide said challenge levels go to 5 (they go to 3), and did not explain ids or the screen timing in Quick Look's details. | Low | **Fixed** in `docs/your-data-format.md`. Ids are the moment an item was added; nothing else is in them. |
| 9 | Web | No Content Security Policy. | Low | **Fixed for release builds.** `tool/build_web.sh` (used by CI) adds a strict policy: own files only, no inline script, no eval, Trusted Types limited to Flutter's loader. Checked in Chromium: starts, shows a saved photo, picks a photo, takes typing; no console errors, no requests to other sites. It is not in `web/index.html` because `flutter run -d chrome` needs inline scripts and its own Trusted Types policies, which the policy blocks (tried). |
| 10 | Delete everything | Checked: every key, list, photo file and photo picker copy is removed, through the real Settings → Your data → Delete everything flow. | — | **Verified.** `test/delete_everything_test.dart` fills every key (a second test scans `lib/` so a new key cannot be missed) and asserts nothing remains. |
| 11 | Saved data | Checked: wrong types, truncated JSON, huge and negative numbers, impossible and far-future dates, 100,000-character text, control characters and 200,000 levels of nesting. The app and every main screen open; readable records are kept and the rest kept aside. | — | **Verified.** `test/damaged_data_test.dart`, `test/extreme_values_test.dart` |
| 12 | Android | Only the launcher activity is exported; the photo picker's and share_plus's file providers (and share_plus's receiver) are the plugins' own and not exported; no internet permission, so no cleartext traffic is possible. | — | **Verified.** `test/privacy_test.dart` |
| 13 | iOS | Photo library and camera reasons exist and say plainly that nothing is uploaded; the documents folder is not shown in Files. | — | **Verified.** `test/privacy_test.dart` |
| 14 | Copy my data | Decided by the owner (25 December 2026): the main way to get a copy is now a zip file shared from the share sheet, so the clipboard is only a second choice. Checked: the zip's file names are made from the person's text, so they keep only letters, digits, spaces, hyphens and apostrophes (no `/`, `\`, `..`, or characters Windows refuses); the zip is written to Kinfold's own `kinfold-export` folder in the temporary folder and deleted after sharing; share_plus's copy on Android (`cache/share_plus`) is removed at the next share, at start-up after an hour and by Delete everything, and a copy still being made when Delete everything starts is never shared; the web's mailto fallback is off; the web download works under the Content Security Policy. | — | **Verified.** `test/data_export_test.dart`, `test/share_data_test.dart`; release web build in Chromium: download and Web Share both work, no console errors, no requests to other sites. |

## Open items (need a decision or a device)

| Area | Item | Severity | Status |
|---|---|---|---|
| Backups | `android:allowBackup` is not set, so Android backs up Kinfold's data, and on Android 12 and later copies it in a phone-to-phone transfer; iCloud backs up the documents folder. The Your data page says so. | Medium | **Decided: backups stay allowed** (option 1 in `docs/decisions/backups.md`); the Your data page, README and privacy policy draft say so. Consider `dataExtractionRules` to choose what is copied, and revisit with encrypted storage. |
| Clipboard | **Copy as text** still puts everything except the photos on the clipboard, where other apps (and clipboard sync to other devices) can read it. Flutter's clipboard cannot mark it as sensitive. It is now the second choice, after sharing a file, and the page says other apps can read it. | Low | Accepted (owner decision, `docs/decisions/export.md`). |
| Shared copy | Once shared, the zip is wherever the person sent it (email, Files, Drive), outside Kinfold's control and not removed by Delete everything. The page says that anyone with the file can read it. | — | Accepted; inherent in giving people their data. |
| Encryption at rest | Saved data is plain JSON in the app's private storage; it relies on the phone's own encryption and app sandbox. | Low | **Owner decision** (needs a dependency), listed in `privacy-checklist.md`. |
| Web storage | On the web, everything (photos too, as `data:` URLs) is in the browser's local storage for the site, readable by any script on the same site (the policy above limits scripts to Kinfold's own). Browsers allow about 5 MB, so a few dozen photos fill it; Kinfold then says that saving failed. | Low | Known. Serve the web app on its own origin. |
| Older photo files | A photo file already on the phone that is very large (not made by Kinfold's picker) is still decoded at full height for its width. Only someone with the unlocked phone could put one there. | Low | Accepted. |
| Downgrades | Data saved by a newer version is read as far as this version understands it; if it is then changed, fields this version does not know are not kept. | Low | Accepted; migrations only go forwards. |
| Partial saves | Each saved value is written whole by the platform; a value interrupted mid-write is kept aside and the readable records kept (finding 2). Values are saved separately, so after a crash a recall card may briefly outlive its photo; cards are brought back in line the next time recall cards are worked out. A failed save is counted and the person is told. | Low | Accepted. |
| Release error reports | Because of finding 1, release logs say only the kind of error. There is no crash reporting, so this costs little, but a person's report of a problem will need steps to reproduce it. | — | Accepted trade-off. |
| Real devices | Check on a real Android and iPhone that Delete everything leaves no copies elsewhere (for example in the system photo picker's cache), and that the release Android app makes no network requests. | — | To do before release (also in `privacy-checklist.md`). |

## How to repeat this review

- `tool/check.sh` runs every test named above.
- `tool/build_web.sh /tmp/web`, serve the folder, open it in a browser
  with developer tools, and check the console has no Content Security
  Policy errors while adding a family photo.
- Read `apps/kinfold/android/app/src/main/AndroidManifest.xml` and
  `apps/kinfold/ios/Runner/Info.plist` after any plugin is added, and the
  merged release manifest (`build/app/intermediates/merged_manifests/`)
  once Android can be built: share_plus adds a file provider and a
  receiver, both `exported="false"`, and no permissions.

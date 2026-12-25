# App store data declarations (draft answers)

> **Status:** draft answers written from the code. A person must check them
> against the current store forms before submitting, and again whenever a
> dependency is added.

## Google Play: Data safety

| Question | Draft answer | Why |
|---|---|---|
| Does your app collect or share any of the required user data types? | **No** | Google counts data as "collected" only when it is sent off the device. Kinfold sends nothing, and the release app has no internet permission. |
| Is all user data encrypted in transit? | Not applicable | Nothing is sent. |
| Do you provide a way for users to request that their data is deleted? | Yes, in the app | Today → Your data → Delete everything. |
| Independent security review | No | |

Check that `image_picker`, `shared_preferences`, `path_provider`,
`flutter_local_notifications`, `timezone` and `flutter_timezone` add no
network activity or SDK data collection in the versions shipped.

`share_plus` and `archive` add no network activity or SDK data collection
in the versions shipped. `share_plus` (13.3.1) only opens the system share
sheet (on the web, the browser's share or a download) and has no
analytics; its Android part adds a file provider and a receiver, neither
exported, and no permissions. `archive` (4.8.0) is Dart only.

**Share a copy of my data** sends the person's own data only where they
choose, from the share sheet, each time they ask. Kinfold receives none
of it, so it is not "collected" or "shared" in Google's or Apple's sense;
Google's guidance lists user-initiated transfers like this as an
exception to sharing. Check the current wording of both forms.

**Reminders** are local notifications, scheduled and shown by the phone
itself. They are never sent over the internet and use no push service
(no Firebase Cloud Messaging, no Apple Push Notification service), so
they are not "collected" or "shared" data. `flutter_timezone` reads the
phone's time zone name on the phone, only to show the reminder at the
right local time; it is not sent anywhere.

Permissions the release Android app declares, for the Play Console's
permissions list: `POST_NOTIFICATIONS` and `VIBRATE` (reminders, from
the notifications plugin), `RECEIVE_BOOT_COMPLETED` (to put reminders
back after a restart). No internet, no exact alarms.

## Apple: App Privacy ("nutrition label")

| Question | Draft answer |
|---|---|
| Do you or your third-party partners collect data from this app? | **No, we do not collect data from this app.** |
| Tracking | None |

Apple defines "collect" as transmitting data off the device in a way that
lets the developer or partners access it. Kinfold does not.

### Privacy manifest (PrivacyInfo.xcprivacy)

Apple requires declared reasons for some APIs. Flutter plugins ship their
own manifests; check the built app's combined privacy report in Xcode
(Product → Archive → Generate Privacy Report) before submitting. Expected
entries:

- `NSPrivacyAccessedAPICategoryUserDefaults` (shared_preferences), reason
  `CA92.1` (the app's own settings).
- File timestamp APIs, if reported by path_provider or image_picker.

## Both stores

- **Category:** Health & Fitness, or Education. Decide with the store
  listing; avoid "Medical".
- **Health claims:** the description must follow `claims.md`. The claims
  check already reads `store-listing.md`.
- **Age rating:** no objectionable content; suitable for all ages, though
  the app is made for adults.

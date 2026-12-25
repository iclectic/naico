# Privacy checklist (UK GDPR and app stores)

> **Status:** prepared from the code as it is today. A person with legal
> knowledge must review it before release. Nothing here is legal advice.

## What Kinfold keeps

| Data | Where | Why |
|---|---|---|
| First name | On the phone (app settings storage) | To greet the person |
| Set-up choices: goals, days, time of day, reading glasses (and a hearing aid answer, only if given to an earlier version) | On the phone | To order suggestions, set the weekly goal and adjust advice |
| Family photos the person adds, with names, places and years they type | Photos in the app's own folder; details in app storage | To make recall questions and cards |
| Stories the person types | On the phone | Story questions and cards |
| Photos of the day and their notes | On the phone | Recall cards a few days later |
| Exercise results (answers, times) | On the phone | Progress per exercise |
| Weekly habits plan | On the phone | My week |
| Recall card schedule | On the phone | Spaced reviews |
| Settings: text size, reduce motion | On the phone | Accessibility |
| "Learn a new word" choice and words Kinfold stopped asking about | On the phone | Word cards |
| Photography course weeks ticked | On the phone | Shows progress through the course |
| Reminder: on or off, when it was turned on, when Today last offered fewer days, and when the phone's settings were found blocking it | On the phone | The optional reminder, and not offering fewer days too often |

**Nothing is sent anywhere.** The app makes no network requests: no
accounts, no analytics, no crash reporting, no advertising. On Android the
release app does not even ask for internet access (only debug builds do,
for developer tools). `apps/kinfold/test/privacy_test.dart` fails if the
release manifest gains internet access, if network code appears, or if a
dependency is added without updating the store declarations. Still check
before every release.

## Reminders

The optional reminder (off unless the person turns it on in Settings →
Your plan) is a **local notification**: Kinfold asks the phone's own
notification system to show it at the chosen time on the chosen days.
It is never sent over the internet; there is no server and no push
service. The reminder's words are fixed ("Kinfold: a good day for a short
session, if it suits you.") and say nothing about the person or their
results. Whether exercise was done after a reminder is worked out on the
phone from the saved results. Kinfold also asks the phone, on the phone,
whether its notifications are still allowed, so it does not count
reminders that could not arrive.

Delete everything, and turning the reminder off, remove every scheduled
reminder from the phone.

## Permissions

| Permission | When it is asked | Purpose text |
|---|---|---|
| Notifications (iOS; Android 13 and later) | Only when the person turns the reminder on, after Kinfold explains what it will show | Kinfold's own explanation first; the phone's standard question then |
| Photos (iOS: photo library) | When the person chooses a photo | "Kinfold uses the photos you choose to make recall exercises. Kinfold does not upload them." |
| Camera | When the person takes a photo | "Kinfold uses the camera when you photograph a family print or take a photo of the day. Kinfold does not upload your photos." |

Android uses the system photo picker through `image_picker`, which needs no
storage permission on current Android versions. Check this on a real device.

For reminders, Android also lists "run at start-up"
(`RECEIVE_BOOT_COMPLETED`, so reminders are put back after the phone
restarts) and "control vibration" (`VIBRATE`, added by the notifications
plugin). Kinfold does not ask for exact alarms: a reminder may come a few
minutes after the chosen time.

## The person's rights

- **Access and portability:** Your data → **Share a copy of my data**
  makes one zip file (`kinfold-my-data-YYYY-MM-DD.zip`) with the JSON,
  every photo file Kinfold keeps and a plain-English README, and opens the
  phone's share sheet so the person chooses where it goes; on the web the
  browser shares or downloads it. It includes any saved data Kinfold could
  not read, kept as it was. The zip is deleted from the temporary folder
  after sharing, and any leftover copy by Delete everything. **Copy as
  text** (the JSON on the clipboard) remains for anyone who cannot share a
  file; the page says other apps can read the clipboard. Decided by the
  owner on 25 December 2026 (`docs/decisions/export.md`).
- **Erasure:** Your data → Delete everything removes every record, the
  stored photo files, every image the photo picker left in the app's
  own temporary folder, including subfolders, and any copy of the data
  zip left from sharing. *Check on a real Android
  and iOS phone* that no copies remain elsewhere.
- **Rectification:** set-up choices can be changed in Settings → Your
  plan. In Family photos and stories, each family photo has **Edit**,
  which opens the same form used to add it, filled in: who is in it, how
  they are related, where, the year, the story, who shared it and the kind
  of moment can all be corrected, and the photo itself can be replaced (the
  old photo file is deleted once the change is saved, unless another family
  photo uses it). Each family photo also has **Delete photo**, which after
  a confirmation deletes it, its photo file and its recall cards. In Family
  photos and stories → Your stories, each story has **Edit** (title, what
  happened, who and where; it keeps the day it was told) and **Delete**,
  which after a
  confirmation removes the story and its recall card. Edits keep the
  record's id, so recall card progress carries over. Photos of the day can
  be deleted, and their notes edited. The person's name can
  be changed in Settings → Your plan.

## Backups

Phone backups (iCloud, Google) may include Kinfold's data, as the Your data
page explains. **Decided:** backups stay allowed, so a new phone restores
family photos' details and progress; the copy goes only to the person's own
backup account ([decision](../decisions/backups.md)). Revisit together
with encrypted storage.

## Special category data

The app does not ask about health conditions. The reading glasses answer
is optional, stays on the phone and is only used to adjust advice.
Set-up and Your plan no longer ask about hearing aids
([decision](../decisions/sight-and-hearing.md)); an answer given to an
earlier version is kept as it was, appears in Copy my data, and is removed
by Delete everything.

## Store data declarations

Because no data leaves the device, the expected answers are:

- **Apple App Privacy:** "Data Not Collected".
- **Google Play Data safety:** no data collected, no data shared; data is
  not encrypted in transit because none is transmitted. *Encryption at rest
  is not yet in place (a decision on adding a dependency is pending).*

## Logs and the web page

Release builds never write what the person typed to the device log: only
the kind of error (see `docs/release/security-review.md`). Web builds made
with `tool/build_web.sh` carry a strict Content Security Policy.

## Before release

- [ ] Legal review of this checklist and a short privacy policy page
- [ ] Decide on encrypted storage
- [x] Decide on backups (allowed, see `docs/decisions/backups.md`)
- [ ] On a real Android phone and iPhone (and an iPad), share a copy of
  the data to Files and to email, open the zip, and check that the photos
  and README are there and no copy is left after Delete everything
- [ ] Confirm no network calls in the release build (proxy test)
- [ ] Confirm the Android photo picker needs no extra permissions
- [ ] On a real Android and iOS phone: turn the reminder on, see it
      arrive on a chosen day, refuse permission once, and check Delete
      everything leaves nothing scheduled
- [ ] On a real Android and iOS phone, with the reminder on: turn
      Kinfold's notifications off in the phone's settings, return to
      Kinfold and see the calm note in Your plan (and no "Fewer
      reminders?" on Today); turn them on again, return, and see the note
      go. On Android 8 and later, repeat by turning off only the
      "Reminders" category
- [ ] Check the store listing passes the claims check and human review

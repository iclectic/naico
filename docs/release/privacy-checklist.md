# Privacy checklist (UK GDPR and app stores)

> **Status:** prepared from the code as it is today. A person with legal
> knowledge must review it before release. Nothing here is legal advice.

## What Kinfold keeps

| Data | Where | Why |
|---|---|---|
| First name | On the phone (app settings storage) | To greet the person |
| Set-up choices: goals, days, time of day, glasses, hearing aid | On the phone | To order suggestions and set the weekly goal |
| Family photos the person adds, with names, places and years they type | Photos in the app's own folder; details in app storage | To make recall questions and cards |
| Stories the person types | On the phone | Story questions and cards |
| Photos of the day and their notes | On the phone | Recall cards a few days later |
| Exercise results (answers, times) | On the phone | Progress per exercise |
| Weekly habits plan | On the phone | My week |
| Recall card schedule | On the phone | Spaced reviews |
| Settings: text size, reduce motion | On the phone | Accessibility |
| "Learn a new word" choice and words Kinfold stopped asking about | On the phone | Word cards |
| Photography course weeks ticked | On the phone | Shows progress through the course |
| Reminder: on or off, when it was turned on, and when Today last offered fewer days | On the phone | The optional reminder, and not offering fewer days too often |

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
phone from the saved results.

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

- **Access and portability:** Your data → Copy my data (JSON copied to the
  clipboard), including any saved data Kinfold could not read, kept as it
  was. *Decision needed:* the clipboard may be read by other apps;
  consider a file share instead.
- **Erasure:** Your data → Delete everything removes every record, the
  stored photo files and every image the photo picker left in the app's
  own temporary folder, including subfolders. *Check on a real Android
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
page explains. *Decision needed:* whether to exclude the app from backups.

## Special category data

The app does not ask about health conditions. Glasses and hearing aid
answers are optional, stay on the phone and are only used to adjust advice.
*Decision needed:* whether to keep asking them at all.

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
- [ ] Decide on backups and the clipboard export
- [ ] Confirm no network calls in the release build (proxy test)
- [ ] Confirm the Android photo picker needs no extra permissions
- [ ] On a real Android and iOS phone: turn the reminder on, see it
      arrive on a chosen day, refuse permission once, and check Delete
      everything leaves nothing scheduled
- [ ] Check the store listing passes the claims check and human review

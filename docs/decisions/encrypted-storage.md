# Encrypting saved data

**Question:** should Kinfold encrypt what it saves on the phone?

**Today:** text data (names, stories, notes, results) is saved with
`shared_preferences`, which is not encrypted by the app. Both iOS and
Android encrypt the whole device when a passcode is set, so the data is
protected when the phone is locked, but another app with root access, or
an unencrypted backup, could read it.

**Options**

1. **Leave as is.** No new dependency. Rely on device encryption. Say so in
   the privacy policy.
2. **Encrypt text data with a key in the platform keystore.** Use a small,
   widely used package (for example one that stores a key in the iOS
   Keychain or Android Keystore) and encrypt each saved value. Adds one or
   two dependencies; needs a migration (`lib/data/migrations.dart` is
   ready for it) and a plan for a lost key (start fresh, with a message).
3. **Move to an encrypted database.** Larger dependency and a bigger
   rewrite; only worth it if the data grows far beyond what we expect.

**Recommendation:** option 2 for text data. Photos stay as files, protected
by the phone's own encryption, because encrypting images costs battery and
time for little gain on a passcode-protected phone.

**Needs:** approval for the dependency, then about a day's work with tests.

# Phone backups

**Decided (25 December 2026):** option 1. Backups stay allowed, with no
change to the app. The Your data page, the README FAQ, the privacy
checklist, the privacy policy draft and the security review all say that
the phone's own backup may include Kinfold's data, which goes only to the
person's own account. Revisit with encrypted storage.

**Question:** should Kinfold's data be included in iCloud and Google
backups?

**Today:** both platforms back up app data by default, and the Your data
page says so.

**Options**

1. **Allow backups (now).** A new phone restores everything. Data leaves
   the device, but only to the person's own backup account.
2. **Exclude from backups.** Data never leaves the phone, but is lost with
   the phone. Android: `android:allowBackup="false"`; iOS: mark files as
   excluded from backup.
3. **A setting**, defaulting to allow.

**Recommendation:** option 1 for now, as older users often change phones
and losing family photos' details would be upsetting. Revisit with
encryption (backups of encrypted data are safer).

**Needs:** a decision; option 2 or 3 is a small change.

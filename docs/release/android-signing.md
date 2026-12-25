# Android release signing

Google Play only accepts builds signed with the owner's upload key. Kinfold's
Gradle file reads that key from `apps/kinfold/android/key.properties`, which
git ignores. Without the file, release builds use the debug key: fine for
testing on a phone, but they cannot be uploaded.

## One-time set-up (owner)

1. Create an upload key, on your own computer, and keep it out of the
   repository:

   ```bash
   keytool -genkey -v -keystore ~/kinfold-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Create `apps/kinfold/android/key.properties`:

   ```properties
   storeFile=/full/path/to/kinfold-upload.jks
   storePassword=…
   keyAlias=upload
   keyPassword=…
   ```

3. Build: `flutter build appbundle --release` in `apps/kinfold`.

Keep a backup of the keystore and passwords somewhere safe. Use Play App
Signing so that a lost upload key can be replaced.

## Not yet done

- The application ID `app.kinfold.kinfold` waits for the decision on the
  app's name. It cannot be changed after the first upload.
- This set-up has not been built here: this environment has no Android SDK.
  The Gradle change follows Flutter's documented pattern; the first Android
  build should confirm it.

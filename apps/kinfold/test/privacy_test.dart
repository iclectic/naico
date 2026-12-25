// Kinfold promises that nothing leaves the device. These checks keep the
// promise from being broken by accident.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the release Android app does not ask for internet access', () {
    // Debug and profile builds add it for developer tools only.
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, isNot(contains('android.permission.INTERNET')));
    expect(manifest, isNot(contains('ACCESS_NETWORK_STATE')));
  });

  test('phone backups stay as the Your data page describes them', () {
    // docs/decisions/backups.md: backups are left on, and the Your data
    // page says so. If either changes, the other must too.
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, isNot(contains('android:allowBackup="false"')));
    final page = File('lib/features/your_data/your_data_screen.dart')
        .readAsStringSync();
    expect(page, contains('own backup (Google or iCloud) may include'));
  });

  test('the Android app opens nothing to other apps', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    // Only the launcher activity is exported, as Android requires.
    expect('android:exported="true"'.allMatches(manifest), hasLength(1));
    expect(manifest, contains('android.intent.category.LAUNCHER'));
    expect(manifest, isNot(contains('<provider')));
    expect(manifest, isNot(contains('<service')));
    // Only the reminder plugin's two receivers, which show scheduled
    // reminders and put them back after a restart. Neither is exported.
    final receivers = RegExp(r'<receiver[^>]*>').allMatches(manifest).toList();
    expect(
      receivers.map(
        (m) =>
            RegExp(r'android:name="([^"]+)"').firstMatch(m.group(0)!)!.group(1),
      ),
      [
        'com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver',
        'com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver',
      ],
    );
    for (final r in receivers) {
      expect(r.group(0), contains('android:exported="false"'));
    }
    expect(manifest, isNot(contains('usesCleartextTraffic="true"')));
    expect(manifest, isNot(contains('android:debuggable')));
  });

  test('reminders are inexact: no exact-alarm or full-screen permission', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    for (final permission in [
      'SCHEDULE_EXACT_ALARM',
      'USE_EXACT_ALARM',
      'USE_FULL_SCREEN_INTENT',
      'ACCESS_NOTIFICATION_POLICY',
    ]) {
      expect(manifest, isNot(contains(permission)));
    }
    final code = File('lib/data/local_notification_scheduler.dart')
        .readAsStringSync();
    expect(code, contains('AndroidScheduleMode.inexactAllowWhileIdle'));
    expect(code, isNot(contains('AndroidScheduleMode.exact')));
  });

  test('iOS explains in plain words why it needs photos and the camera', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    for (final key in [
      'NSPhotoLibraryUsageDescription',
      'NSCameraUsageDescription',
    ]) {
      final value = RegExp('<key>$key</key>\\s*<string>([^<]+)</string>')
          .firstMatch(plist)
          ?.group(1);
      expect(value, contains('does not upload'), reason: key);
    }
    // The documents folder, where photos are kept, is not shown in Files.
    expect(plist, isNot(contains('UIFileSharingEnabled')));
  });

  test('no network code in the app or cognikit', () {
    final pattern = RegExp(
      r"dart:io'.*show.*(HttpClient|Socket)|HttpClient\(|Socket\.connect|"
      r'package:http/|WebSocket|launchUrl',
    );
    for (final root in ['lib', '../../packages/cognikit/lib']) {
      for (final f in Directory(root).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        expect(pattern.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
      }
    }
  });

  test('only the expected plugins are used', () {
    // A new dependency must be checked for data collection and added to
    // docs/release/store-data-declarations.md before it is listed here.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final deps = RegExp(
      r'^dependencies:\n((?:  .*\n|\n)*)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1)!;
    final names = RegExp(
      r'^  ([a-z_]+):',
      multiLine: true,
    ).allMatches(deps).map((m) => m.group(1)).toSet();
    expect(names, {
      'flutter',
      'material_ui',
      'cognikit',
      'shared_preferences',
      'image_picker',
      'path_provider',
      // Opens the phone's share sheet for "Share a copy of my data".
      'share_plus',
      // Makes the zip file for it, in Dart only.
      'archive',
      // Reminders: local notifications, scheduled on the phone. Nothing is
      // sent over the internet.
      'flutter_local_notifications',
      'timezone',
      'flutter_timezone',
    });
  });
}

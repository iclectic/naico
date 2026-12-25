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

  test('the Android app opens nothing to other apps', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    // Only the launcher activity is exported, as Android requires.
    expect('android:exported="true"'.allMatches(manifest), hasLength(1));
    expect(manifest, contains('android.intent.category.LAUNCHER'));
    expect(manifest, isNot(contains('<provider')));
    expect(manifest, isNot(contains('<receiver')));
    expect(manifest, isNot(contains('<service')));
    expect(manifest, isNot(contains('usesCleartextTraffic="true"')));
    expect(manifest, isNot(contains('android:debuggable')));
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
    });
  });
}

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
    });
  });
}

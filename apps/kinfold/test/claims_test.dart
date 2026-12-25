// Fails the build if user-facing text makes a health claim that has not been
// written down and reviewed in claims.md.
//
// A string containing a restricted word is allowed only if it appears word
// for word in claims.md. This keeps every sensitive sentence in one place
// for human review.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Words and phrases that may imply diagnosis, prevention or risk.
final restricted = RegExp(
  r'dementia|alzheimer|memory loss|prevent|delay|fight|combat|'
  r'protect|treat|detect|screen(s|ing)? for|predict|\brisk|brain age|'
  r'diagnos|declin|intelligen|\bIQ\b|cure',
  caseSensitive: false,
);

/// Single-line string literals, single or double quoted.
final literal = RegExp(
  r"'((?:[^'\\]|\\.)*)'"
  '|'
  r'"((?:[^"\\]|\\.)*)"',
);

String unescape(String s) => s.replaceAll(r"\'", "'").replaceAll(r'\"', '"');

void main() {
  // Tests run from apps/kinfold.
  final claims = File('claims.md').readAsStringSync();

  List<String> violations(Iterable<(String, String)> texts) => [
    for (final (where, text) in texts)
      if (restricted.hasMatch(text) && !claims.contains(text))
        '$where: "$text"',
  ];

  test('every sensitive string in the app is listed in claims.md', () {
    final texts = <(String, String)>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        if (line.startsWith('//') || line.startsWith('import ')) continue;
        for (final m in literal.allMatches(line)) {
          final text = unescape(m.group(1) ?? m.group(2)!);
          texts.add(('${file.path}:${i + 1}', text));
        }
      }
    }
    expect(texts, isNotEmpty);
    expect(violations(texts), isEmpty);
  });

  test('store-facing text and release drafts have no restricted words', () {
    final files = [
      'web/index.html',
      'web/manifest.json',
      'ios/Runner/Info.plist',
      'android/app/src/main/AndroidManifest.xml',
      '../../docs/release/store-listing.md',
      '../../docs/release/privacy-policy-draft.md',
      '../../docs/release/store-data-declarations.md',
    ];
    final texts = [
      for (final f in files)
        for (final (i, line) in File(f).readAsLinesSync().indexed)
          ('$f:${i + 1}', line.trim()),
    ];
    expect(violations(texts), isEmpty);
  });

  test('the check catches a banned phrase', () {
    expect(
      violations([('example', 'Kinfold helps prevent dementia.')]),
      hasLength(1),
    );
    expect(violations([('example', 'Tap the ink colour.')]), isEmpty);
  });
}

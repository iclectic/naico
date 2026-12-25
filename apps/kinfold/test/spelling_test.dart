// Kinfold is written in British English. This catches the American
// spellings that slip in most often, in the words people read.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final american = RegExp(
  r'\b(color|colors|colored|favorite|favorites|center|centered|organize|'
  r'organized|realize|realized|recognize|recognized|behavior|gray|analyze|'
  r'memorize|memorized|practicing|practiced|canceled|canceling|'
  r'traveling|neighbor|neighbors|honor|labeled|mom)\b',
  caseSensitive: false,
);

final literal = RegExp(r"'((?:[^'\\]|\\.)*)'");

void main() {
  test('words people read use British spelling', () {
    final found = <String>[];
    for (final root in ['lib', '../../packages/cognikit/lib']) {
      for (final f in Directory(root).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        for (final (i, raw) in f.readAsLinesSync().indexed) {
          final line = raw.trim();
          if (line.startsWith('//') || line.startsWith('import ')) continue;
          for (final m in literal.allMatches(line)) {
            final text = m.group(1)!;
            // Only sentences: skip keys and identifiers such as 'colour.x'.
            if (!text.contains(' ')) continue;
            if (american.hasMatch(text)) found.add('${f.path}:${i + 1} $text');
          }
        }
      }
    }
    expect(found, isEmpty);
  });

  test('the check catches an American spelling', () {
    expect(american.hasMatch('Tap the color you see'), isTrue);
    expect(american.hasMatch('Tap the colour you see'), isFalse);
  });
}

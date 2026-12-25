import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/features/settings/about_screen.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:kinfold/widgets/calm_error.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show pumpApp, tapVisible;

void main() {
  test('the About version matches pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    expect(line, startsWith('version: ${AboutKinfoldScreen.version}+'));
  });

  testWidgets('About opens from Settings and shows the licences', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('About Kinfold'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapVisible(tester, 'About Kinfold');
    expect(find.textContaining('not a medical device'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Open-source software used'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapVisible(tester, 'Open-source software used');
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('Your data opens from Settings too', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Your data'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapVisible(tester, 'Your data');
    expect(find.byType(YourDataScreen), findsOneWidget);
    expect(find.text('Copy my data'), findsWidgets);
  });

  testWidgets('the calm error reads well even without a theme', (tester) async {
    await tester.pumpWidget(const CalmError());
    // Nothing to go back to here.
    expect(find.text(CalmError.firstPageMessage), findsOneWidget);
    final text = tester.widget<Text>(find.text(CalmError.firstPageMessage));
    expect(text.style!.fontSize, greaterThanOrEqualTo(18));
  });

  testWidgets('on a later page, the calm error says to go back', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const CalmError())),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text(CalmError.message), findsOneWidget);
  });
}

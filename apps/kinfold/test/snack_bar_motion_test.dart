// Snack bars follow Reduce motion, as pages and dialogs do.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'accessibility_test.dart' show pumpApp, openTab, tapFirstInList;

/// Deletes a family photo, which shows "Family photo deleted." with Undo.
Future<void> _deleteAPhoto(WidgetTester tester) async {
  await tapFirstInList(tester, find.widgetWithText(TextButton, 'Delete photo'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Delete'));
  // The first frame of the snack bar.
  await tester.pump();
}

double _height(WidgetTester tester) =>
    tester.getSize(find.byType(SnackBar)).height;

void main() {
  testWidgets('with Reduce motion on, a snack bar appears and goes at once', (
    tester,
  ) async {
    final settings = await pumpApp(tester);
    settings.reduceMotion = true;
    await tester.pumpAndSettle();
    await openTab(tester, 'Family');
    await _deleteAPhoto(tester);
    final first = _height(tester);
    await tester.pumpAndSettle();
    expect(first, _height(tester));
    expect(first, greaterThan(40));

    ScaffoldMessenger.of(tester.element(find.byType(SnackBar)))
        .hideCurrentSnackBar();
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('with Reduce motion off, a snack bar grows into place', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Family');
    await _deleteAPhoto(tester);
    await tester.pump(const Duration(milliseconds: 50));
    final early = _height(tester);
    await tester.pumpAndSettle();
    expect(early, lessThan(_height(tester)));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
  });

  testWidgets('turning Reduce motion on while a snack bar shows is safe', (
    tester,
  ) async {
    final settings = await pumpApp(tester);
    await openTab(tester, 'Family');
    await _deleteAPhoto(tester);
    await tester.pumpAndSettle();
    expect(find.text('Family photo deleted.'), findsOneWidget);

    settings.reduceMotion = true;
    await tester.pumpAndSettle();
    await _deleteAPhoto(tester);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.text('Family photo deleted.'), findsOneWidget);
    // And back again.
    settings.reduceMotion = false;
    await tester.pumpAndSettle();
    await _deleteAPhoto(tester);
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });
}

import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Hosts [task] on a phone-sized screen with text at [scale].
Future<void> _pump(WidgetTester tester, Widget task, double scale) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: SafeArea(child: task)),
    ),
  );
}

void main() {
  group('StroopTask colour buttons', () {
    for (final (scale, perRow) in [(1.0, 2), (2.0, 1)]) {
      testWidgets('at ${(scale * 100).round()}% text, $perRow per row', (
        tester,
      ) async {
        await _pump(
          tester,
          StroopTask(onComplete: (_) {}, random: Random(1)),
          scale,
        );
        await tester.ensureVisible(find.text('Start'));
        await tester.tap(find.text('Start'));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final red = tester.getTopLeft(
          find.widgetWithText(OutlinedButton, 'RED'),
        );
        final blue = tester.getTopLeft(
          find.widgetWithText(OutlinedButton, 'BLUE'),
        );
        expect(red.dy == blue.dy, perRow == 2);
        // The word on screen is the first stimulus; all four buttons work.
        expect(
          tester
              .widgetList<OutlinedButton>(find.byType(OutlinedButton))
              .where((b) => b.onPressed != null),
          hasLength(4),
        );
      });
    }
  });

  testWidgets('colour dots grow with the button icons', (tester) async {
    for (final (iconSize, dot) in [(null, 28.0), (27.0, 37.0)]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: ButtonStyle(
                iconSize: iconSize == null
                    ? null
                    : WidgetStatePropertyAll(iconSize),
              ),
            ),
          ),
          home: Scaffold(
            body: StroopTask(onComplete: (_) {}, random: Random(1)),
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(tester.getSize(find.byType(StroopSwatch).first).width, dot);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('tasks fit on a phone at 200% text', (tester) async {
    for (final task in <Widget>[
      ReactionTimeTask(onComplete: (_) {}, random: Random(1)),
      NBackTask(onComplete: (_) {}, random: Random(1)),
      StroopTask(onComplete: (_) {}, random: Random(1)),
    ]) {
      await _pump(tester, task, 2);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Start'));
      await tester.tap(find.text('Start'));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: '${task.runtimeType}');
      }
      expect(find.text('Start'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('reduceMotion defaults to off and can be set', () {
    expect(StroopTask(onComplete: (_) {}).reduceMotion, isFalse);
    expect(
      NBackTask(onComplete: (_) {}, reduceMotion: true).reduceMotion,
      isTrue,
    );
    expect(
      ReactionTimeTask(onComplete: (_) {}, reduceMotion: true).reduceMotion,
      isTrue,
    );
  });
}

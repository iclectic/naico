import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget task) => MaterialApp(home: Scaffold(body: task));

void main() {
  testWidgets('ReactionTimeTask records a response and finishes', (
    tester,
  ) async {
    TaskSession? result;
    await tester.pumpWidget(
      _host(
        ReactionTimeTask(
          trialCount: 2,
          random: Random(0),
          onComplete: (s) => result = s,
        ),
      ),
    );

    await tester.tap(find.text('Start'));
    for (var i = 0; i < 2; i++) {
      await tester.pump(const Duration(seconds: 4)); // circle is showing
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 1100));
    }

    expect(result, isNotNull);
    expect(result!.taskId, ReactionTimeTask.taskId);
    expect(result!.trials, hasLength(2));
  });

  testWidgets('StroopTask scores answers against the ink colour', (
    tester,
  ) async {
    TaskSession? result;
    const count = 4;
    final stimuli = StroopSequence.generate(count: count, random: Random(7));
    await tester.pumpWidget(
      _host(
        StroopTask(
          trialCount: count,
          random: Random(7),
          onComplete: (s) => result = s,
        ),
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pump();

    for (final s in stimuli) {
      // Always answer correctly by tapping the ink colour's button.
      await tester.tap(find.widgetWithText(OutlinedButton, s.ink.name));
      await tester.pump(const Duration(milliseconds: 450));
    }

    expect(result, isNotNull);
    expect(result!.accuracy, 1);
  });

  testWidgets('NBackTask scores misses and correct rejections', (tester) async {
    TaskSession? result;
    await tester.pumpWidget(
      _host(
        NBackTask(length: 6, random: Random(3), onComplete: (s) => result = s),
      ),
    );
    await tester.tap(find.text('Start'));
    // Never press "Same": every target is a miss, every non-target correct.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 2000));
      await tester.pump(const Duration(milliseconds: 500));
    }

    expect(result, isNotNull);
    expect(result!.trials, hasLength(5));
    for (final t in result!.trials) {
      expect(t.correct, t.condition == 'nontarget');
    }
  });
}

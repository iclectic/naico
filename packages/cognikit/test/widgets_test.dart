import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget task) => MaterialApp(home: Scaffold(body: task));

/// Sends the app to the background (a phone call, switching apps) and back.
Future<void> _leaveAndReturn(WidgetTester tester, Duration away) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump(away);
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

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

  group('leaving the app mid-task', () {
    testWidgets('ReactionTimeTask drops the interrupted trial', (tester) async {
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
      await tester.pump(const Duration(seconds: 4)); // circle is showing
      await _leaveAndReturn(tester, const Duration(minutes: 1));
      expect(result, isNull);

      for (var i = 0; i < 2; i++) {
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tapAt(const Offset(400, 300));
        await tester.pump(const Duration(milliseconds: 1100));
      }

      expect(result, isNotNull);
      expect(result!.trials, hasLength(2));
      expect(result!.accuracy, 1);
      for (final t in result!.trials) {
        expect(t.reactionTime, lessThan(const Duration(seconds: 1)));
      }
    });

    testWidgets('StroopTask does not mark missed answers while away', (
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
      await _leaveAndReturn(tester, const Duration(minutes: 1));
      expect(result, isNull);
      await tester.pump(const Duration(seconds: 1));

      for (final s in stimuli) {
        await tester.tap(find.widgetWithText(OutlinedButton, s.ink.name));
        await tester.pump(const Duration(milliseconds: 450));
      }

      expect(result, isNotNull);
      expect(result!.trials, hasLength(count));
      expect(result!.accuracy, 1);
    });

    testWidgets('NBackTask shows the interrupted letter again', (tester) async {
      TaskSession? result;
      await tester.pumpWidget(
        _host(
          NBackTask(
            length: 6,
            random: Random(3),
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 2500)); // second letter
      await tester.pump(const Duration(milliseconds: 1000));
      await _leaveAndReturn(tester, const Duration(minutes: 1));
      expect(result, isNull);
      expect(find.text('2 of 6'), findsNothing);

      // The second letter and the four after it are each judged once.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 2000));
      }
      await tester.pump(const Duration(milliseconds: 500));

      expect(result, isNotNull);
      expect(result!.trials, hasLength(5));
    });

    testWidgets('a finished task ignores later lifecycle changes', (
      tester,
    ) async {
      var completions = 0;
      await tester.pumpWidget(
        _host(
          NBackTask(
            length: 2,
            random: Random(3),
            onComplete: (_) => completions++,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: 2500));
      await tester.pump(const Duration(milliseconds: 2500));
      expect(completions, 1);
      await _leaveAndReturn(tester, const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      expect(completions, 1);
    });
  });

  test('tasks reject settings that leave nothing to play', () {
    void done(TaskSession _) {}
    expect(
      () => ReactionTimeTask(trialCount: 0, onComplete: done),
      throwsAssertionError,
    );
    expect(
      () => StroopTask(trialCount: 0, onComplete: done),
      throwsAssertionError,
    );
    expect(() => NBackTask(length: 1, onComplete: done), throwsAssertionError);
    expect(() => NBackTask(n: 0, onComplete: done), throwsAssertionError);
  });

  testWidgets('NBackTask "Got it" is readable on the tertiary colour', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(NBackTask(length: 4, random: Random(3), onComplete: (_) {})),
    );
    await tester.tap(find.text('Start'));
    await tester.pump(const Duration(milliseconds: 2500)); // second letter
    await tester.tap(find.text('Same'));
    await tester.pump();
    final context = tester.element(find.text('Got it'));
    expect(
      tester.widget<Text>(find.text('Got it')).style?.color,
      Theme.of(context).colorScheme.onTertiary,
    );
  });
}

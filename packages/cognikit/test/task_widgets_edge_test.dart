import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget task) => MaterialApp(home: Scaffold(body: task));

/// A Random whose nextInt always returns 0, so ReactionTimeTask waits
/// exactly 1500 ms before each circle.
class _ZeroRandom implements Random {
  @override
  int nextInt(int max) => 0;
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
}

const _waitMs = 1500;

/// The "go" circle.
final _circle = find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == 'Tap now',
);

void main() {
  group('ReactionTimeTask', () {
    Future<TaskSession? Function()> start(
      WidgetTester tester, {
      int trials = 1,
      Duration window = const Duration(seconds: 3),
    }) async {
      TaskSession? result;
      await tester.pumpWidget(
        _host(
          ReactionTimeTask(
            trialCount: trials,
            random: _ZeroRandom(),
            responseWindow: window,
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      return () => result;
    }

    testWidgets('with a screen reader, the circle is a button to tap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final result = await start(tester);
      await tester.pump(const Duration(milliseconds: _waitMs + 300));
      expect(
        tester.getSemantics(_circle),
        isSemantics(
          label: 'Tap now',
          isButton: true,
          isLiveRegion: true,
          hasTapAction: true,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel('Tap now'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      final trial = result()!.trials.single;
      expect(trial.correct, isTrue);
      expect(trial.reactionTime, isNotNull);
      handle.dispose();
    });

    testWidgets('tapping before the circle is a false start', (tester) async {
      final result = await start(tester);
      expect(find.text('Wait for it…'), findsOneWidget);
      expect(find.text('1 of 1'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: _waitMs - 100));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump();
      expect(find.text('Too soon. Wait for the circle.'), findsOneWidget);

      // The pending "go" timer was cancelled: no circle appears.
      await tester.pump(const Duration(milliseconds: 200));
      expect(_circle, findsNothing);

      await tester.pump(const Duration(milliseconds: 1000));
      final trial = result()!.trials.single;
      expect(trial.correct, isFalse);
      expect(trial.condition, 'false_start');
      expect(trial.reactionTime, isNull);
    });

    testWidgets('an early tap says so for about a second, to screen readers '
        'too, before the next go', (tester) async {
      final handle = tester.ensureSemantics();
      await start(tester, trials: 2);
      await tester.pump(const Duration(milliseconds: _waitMs - 100));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump();

      final message = find.text(ReactionTimeTask.tooSoonMessage);
      expect(message, findsOneWidget);
      expect(
        tester.getSemantics(message),
        isSemantics(
          label: 'Too soon. Wait for the circle.',
          isLiveRegion: true,
        ),
      );

      // Still showing just before the second is up, then the next go.
      await tester.pump(const Duration(milliseconds: 950));
      expect(message, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 50));
      expect(message, findsNothing);
      expect(find.text('Wait for it…'), findsOneWidget);
      expect(find.text('2 of 2'), findsOneWidget);

      await tester.pump(const Duration(seconds: 10));
      handle.dispose();
    });

    testWidgets('no tap within the response window is a miss', (tester) async {
      final result = await start(
        tester,
        window: const Duration(milliseconds: 800),
      );
      await tester.pump(const Duration(milliseconds: _waitMs));
      expect(_circle, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 799));
      expect(_circle, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.text('Missed that one. Ready?'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1000));
      final trial = result()!.trials.single;
      expect(trial.correct, isFalse);
      expect(trial.reactionTime, isNull);
      expect(trial.condition, isNull);
    });

    testWidgets('a hit records a reaction time; taps during feedback are '
        'ignored', (tester) async {
      final result = await start(tester, trials: 2);
      await tester.pump(const Duration(milliseconds: _waitMs));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump();
      // Shown in seconds in plain words, never in milliseconds.
      expect(find.textContaining(' second'), findsOneWidget);
      expect(find.textContaining('ms'), findsNothing);

      // Extra taps while feedback shows must not add trials.
      await tester.tapAt(const Offset(400, 300));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 1000));
      expect(result(), isNull);
      expect(find.text('2 of 2'), findsOneWidget);

      // Second trial: a miss.
      await tester.pump(const Duration(milliseconds: _waitMs));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 1000));

      final trials = result()!.trials;
      expect(trials, hasLength(2));
      expect(trials.first.correct, isTrue);
      expect(trials.first.reactionTime, isNotNull);
      expect(trials.last.correct, isFalse);
      expect(result()!.domain, CognitiveDomain.processingSpeed);
    });

    testWidgets('leaving mid-trial cancels its timers', (tester) async {
      var completed = false;
      await tester.pumpWidget(
        _host(
          ReactionTimeTask(
            random: _ZeroRandom(),
            onComplete: (_) => completed = true,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(milliseconds: _waitMs));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
      expect(completed, isFalse);
    });
  });

  group('NBackTask', () {
    const n = 1;
    const length = 12;
    const seed = 3;
    final sequence = NBackSequence.generate(
      n: n,
      length: length,
      random: Random(seed),
      alphabetSize: NBackTask.letters.length,
    );
    bool isTarget(int i) => NBackSequence.isTarget(sequence, i, n);

    /// Plays the whole task, tapping "Same" 100 ms into each letter for
    /// which [tapWhen] returns true.
    Future<TaskSession> play(
      WidgetTester tester,
      bool Function(int index) tapWhen, {
      int tapsPerLetter = 1,
    }) async {
      TaskSession? result;
      await tester.pumpWidget(
        _host(
          NBackTask(
            n: n,
            length: length,
            random: Random(seed),
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      for (var i = 0; i < length; i++) {
        expect(find.text(NBackTask.letters[sequence[i]]), findsOneWidget);
        var used = 0;
        if (tapWhen(i)) {
          await tester.pump(const Duration(milliseconds: 100));
          used = 100;
          for (var t = 0; t < tapsPerLetter; t++) {
            await tester.tap(find.byType(FilledButton));
            await tester.pump();
          }
        }
        await tester.pump(Duration(milliseconds: 2000 - used));
        await tester.pump(const Duration(milliseconds: 500));
      }
      return result!;
    }

    test('the seeded sequence has both targets and non-targets', () {
      final targets = [for (var i = n; i < length; i++) isTarget(i)];
      expect(targets, contains(true));
      expect(targets, contains(false));
    });

    testWidgets('tapping Same on every target scores all hits', (tester) async {
      final session = await play(tester, isTarget);
      expect(session.trials, hasLength(length - n));
      expect(session.accuracy, 1);
      for (final t in session.trials) {
        if (t.condition == 'target') {
          expect(t.reactionTime, isNotNull);
        } else {
          expect(t.reactionTime, isNull);
        }
      }
    });

    testWidgets('tapping Same on every letter gives false alarms', (
      tester,
    ) async {
      final session = await play(tester, (i) => i >= n);
      for (final t in session.trials) {
        expect(t.correct, t.condition == 'target');
        expect(t.reactionTime, isNotNull);
      }
    });

    testWidgets('a double tap on one letter counts once', (tester) async {
      final session = await play(tester, isTarget, tapsPerLetter: 2);
      expect(session.trials, hasLength(length - n));
      expect(session.accuracy, 1);
    });

    testWidgets('Same is disabled for the first n letters and between '
        'letters, and confirms a response', (tester) async {
      await tester.pumpWidget(
        _host(
          NBackTask(n: 2, length: 4, random: Random(1), onComplete: (_) {}),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      FilledButton button() => tester.widget(find.byType(FilledButton));

      expect(find.text('2 letters to go'), findsOneWidget);
      expect(button().onPressed, isNull); // letter 1
      await tester.pump(const Duration(milliseconds: 2500));
      expect(button().onPressed, isNull); // letter 2
      await tester.pump(const Duration(milliseconds: 2000));
      expect(button().onPressed, isNull); // gap
      await tester.pump(const Duration(milliseconds: 500));
      expect(button().onPressed, isNotNull); // letter 3
      expect(find.text('3 of 4'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(find.text('Got it'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('the number of letters left counts down', (tester) async {
      TaskSession? result;
      await tester.pumpWidget(
        _host(
          NBackTask(
            length: 4,
            random: Random(1),
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      // The first letter is not judged, so all three are still to go.
      expect(find.text('3 letters to go'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2500));
      expect(find.text('3 letters to go'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2000));
      expect(find.text('2 letters to go'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2500));
      expect(find.text('1 letter to go'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2500));
      expect(find.text('No letters to go'), findsOneWidget);
      expect(result, isNull);
      await tester.pump(const Duration(milliseconds: 500));
      expect(result!.trials, hasLength(3));
    });

    testWidgets('instructions mention how far back to look', (tester) async {
      await tester.pumpWidget(_host(NBackTask(n: 3, onComplete: (_) {})));
      expect(find.textContaining('3 letters back'), findsOneWidget);
    });
  });

  group('StroopTask', () {
    const count = 5;
    const seed = 4;
    final stimuli = StroopSequence.generate(count: count, random: Random(seed));

    Future<TaskSession? Function()> start(
      WidgetTester tester, {
      Duration window = const Duration(seconds: 5),
    }) async {
      TaskSession? result;
      await tester.pumpWidget(
        _host(
          StroopTask(
            trialCount: count,
            random: Random(seed),
            responseWindow: window,
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      return () => result;
    }

    testWidgets('unanswered stimuli time out as incorrect with no RT', (
      tester,
    ) async {
      final result = await start(tester, window: const Duration(seconds: 2));
      for (var i = 0; i < count; i++) {
        expect(find.text('${i + 1} of $count'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(milliseconds: 400));
      }
      final session = result()!;
      expect(session.trials, hasLength(count));
      expect(session.accuracy, 0);
      for (var i = 0; i < count; i++) {
        expect(session.trials[i].reactionTime, isNull);
        expect(
          session.trials[i].condition,
          stimuli[i].congruent ? 'congruent' : 'incongruent',
        );
      }
    });

    testWidgets('choosing the word instead of the ink is wrong', (
      tester,
    ) async {
      final result = await start(tester);
      for (final s in stimuli) {
        final wrong = StroopColor.defaults.firstWhere(
          (c) => c.name != s.ink.name,
        );
        await tester.tap(find.widgetWithText(OutlinedButton, wrong.name));
        await tester.pump(const Duration(milliseconds: 400));
      }
      final session = result()!;
      expect(session.accuracy, 0);
      expect(session.trials.every((t) => t.reactionTime != null), isTrue);
    });

    testWidgets('buttons are disabled between stimuli', (tester) async {
      await start(tester);
      await tester.tap(
        find.widgetWithText(OutlinedButton, stimuli.first.ink.name),
      );
      await tester.pump();
      final buttons = tester.widgetList<ButtonStyleButton>(
        find.byType(OutlinedButton),
      );
      expect(buttons.every((b) => b.onPressed == null), isTrue);
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester
            .widgetList<ButtonStyleButton>(find.byType(OutlinedButton))
            .every((b) => b.onPressed != null),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox());
    });
  });
}

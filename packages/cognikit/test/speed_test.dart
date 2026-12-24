import 'dart:convert';
import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget task) => MaterialApp(home: Scaffold(body: task));

/// Probability of a correct answer at [frames] for a simulated person:
/// a logistic curve from 50% (guessing between two pictures) up to 98%.
double _pCorrect(double frames, {required double mid, required double slope}) {
  const guess = 0.5, lapse = 0.02;
  return guess + (1 - guess - lapse) / (1 + exp(-(frames - mid) / slope));
}

/// Display time at which [_pCorrect] is 79.4%, where 3-down 1-up settles.
double _trueThreshold({required double mid, required double slope}) {
  final q = (0.7937 - 0.5) / 0.48;
  return mid - slope * log(1 / q - 1);
}

void main() {
  group('SpeedConfig', () {
    test('defaults are valid', () {
      expect(const SpeedConfig().problems(), isEmpty);
      const SpeedConfig().validate();
    });

    test('reports every problem', () {
      const bad = SpeedConfig(
        minFrames: 0,
        maxFrames: 10,
        startFrames: 12,
        stepFrames: 0,
        droppedFrameFactor: 1,
        stages: [],
      );
      final problems = bad.problems();
      expect(problems, hasLength(5));
      expect(bad.validate, throwsArgumentError);
      expect(() => SpeedStaircase(config: bad), throwsArgumentError);
    });

    test('has four stages that build on each other', () {
      const stages = SpeedConfig.defaultStages;
      expect(stages, hasLength(4));
      expect(stages[0].outerTarget, isFalse);
      expect(stages[1].outerTarget, isTrue);
      expect(stages[2].similarPictures, isTrue);
      expect(stages[3].distractors, isTrue);
    });
  });

  group('SpeedStaircase', () {
    const config = SpeedConfig(
      startFrames: 20,
      initialStepFrames: 4,
      stepFrames: 2,
      largeStepReversals: 1,
    );

    test('three correct in a row step down; one error steps up', () {
      final s = SpeedStaircase(config: config);
      expect(s.record(correct: true), SpeedStaircaseChange.none);
      expect(s.record(correct: true), SpeedStaircaseChange.none);
      expect(s.displayFrames, 20);
      expect(s.record(correct: true), SpeedStaircaseChange.shorter);
      expect(s.displayFrames, 16);
      expect(s.reversals, isEmpty);

      // An error reverses direction at 16 and steps up by the smaller step.
      expect(s.record(correct: false), SpeedStaircaseChange.longer);
      expect(s.reversals, [16]);
      expect(s.displayFrames, 18);

      // An error resets the run of correct answers.
      s
        ..record(correct: true)
        ..record(correct: true)
        ..record(correct: false);
      expect(s.displayFrames, 20);
      expect(s.reversals, [16]);
      s
        ..record(correct: true)
        ..record(correct: true)
        ..record(correct: true);
      expect(s.displayFrames, 18);
      expect(s.reversals, [16, 20]);
      expect(s.thresholdEstimate, 18);
      expect(s.trialCount, 10);
    });

    test('stays within the floor and ceiling', () {
      final s = SpeedStaircase(
        config: const SpeedConfig(
          startFrames: 2,
          minFrames: 1,
          maxFrames: 4,
          initialStepFrames: 3,
          advanceAtOrBelowFrames: 1,
          reversalsToAdvance: 99,
        ),
      );
      for (var i = 0; i < 9; i++) {
        s.record(correct: true);
      }
      expect(s.displayFrames, 1);
      for (var i = 0; i < 5; i++) {
        s.record(correct: false);
      }
      expect(s.displayFrames, 4);
    });

    test('moves on a stage after reversals near the floor', () {
      final s = SpeedStaircase(
        config: const SpeedConfig(
          startFrames: 3,
          initialStepFrames: 1,
          advanceAtOrBelowFrames: 2,
          reversalsToAdvance: 2,
        ),
      );
      void down() {
        for (var i = 0; i < 3; i++) {
          s.record(correct: true);
        }
      }

      down(); // 3 -> 2
      s.record(correct: false); // reversal at 2 -> 3
      down(); // reversal at 3 (not counted) -> 2
      expect(s.stage, 1);
      final change = s.record(correct: false); // reversal at 2: second one
      expect(change, SpeedStaircaseChange.stageUp);
      expect(s.stage, 2);
      expect(s.displayFrames, 3);
      expect(s.reversals, isEmpty);
    });

    test('moves back a stage after repeated errors at the ceiling', () {
      final s = SpeedStaircase(
        config: const SpeedConfig(errorsAtCeilingToStepBack: 2),
        state: SpeedStaircaseState(stage: 3, displayFrames: 30),
      );
      expect(s.record(correct: false), SpeedStaircaseChange.longer);
      expect(s.record(correct: false), SpeedStaircaseChange.stageDown);
      expect(s.stage, 2);
      expect(s.displayFrames, const SpeedConfig().startFrames);
      // Never below stage 1.
      final first = SpeedStaircase(
        config: const SpeedConfig(errorsAtCeilingToStepBack: 1),
        state: SpeedStaircaseState(stage: 1, displayFrames: 30),
      );
      expect(first.record(correct: false), SpeedStaircaseChange.longer);
      expect(first.stage, 1);
    });

    test('state survives a JSON round trip', () {
      final s = SpeedStaircase(config: config);
      for (final c in [true, true, true, false, true, false, false]) {
        s.record(correct: c);
      }
      final json = jsonDecode(jsonEncode(s.state.toJson()));
      final restored = SpeedStaircaseState.fromJson(
        json as Map<String, Object?>,
      );
      expect(restored.toJson(), s.state.toJson());
      final resumed = SpeedStaircase(config: config, state: restored);
      resumed.record(correct: true);
      s.record(correct: true);
      expect(resumed.state.toJson(), s.state.toJson());
    });

    test('the next session starts just above the last threshold', () {
      final state = SpeedStaircaseState(
        stage: 2,
        displayFrames: 9,
        reversals: [8, 12, 10, 14],
        correctRun: 2,
        trialCount: 40,
      );
      final next = state.forNextSession(
        const SpeedConfig(thresholdReversals: 2),
      );
      expect(next.stage, 2);
      expect(next.displayFrames, 12 + 2);
      expect(next.reversals, isEmpty);
      expect(next.correctRun, 0);
      expect(next.trialCount, 40);
      // No reversals yet: carry on from the current display time.
      expect(
        SpeedStaircaseState(
          stage: 1,
          displayFrames: 9,
        ).forNextSession().displayFrames,
        11,
      );
    });

    for (final seed in [1, 2, 3, 4, 5]) {
      test('a simulated player settles near 79% correct (seed $seed)', () {
        const mid = 10.0, slope = 2.0;
        final truth = _trueThreshold(mid: mid, slope: slope);
        final random = Random(seed);
        // No stage changes: this checks the staircase alone.
        final s = SpeedStaircase(
          config: const SpeedConfig(reversalsToAdvance: 1000),
        );
        var correct = 0;
        const trials = 300;
        for (var i = 0; i < trials; i++) {
          final p = _pCorrect(
            s.displayFrames.toDouble(),
            mid: mid,
            slope: slope,
          );
          final ok = random.nextDouble() < p;
          if (ok) correct++;
          s.record(correct: ok);
        }
        final accuracy = correct / trials;
        expect(accuracy, inInclusiveRange(0.75, 0.83));
        expect(s.thresholdEstimate, closeTo(truth, 2.5));
        expect(s.stage, 1);
      });
    }
  });

  group('SpeedTrial', () {
    test('generates trials to match each stage', () {
      final random = Random(3);
      for (final (i, stage) in SpeedConfig.defaultStages.indexed) {
        final t = SpeedTrial.generate(
          stage: i + 1,
          stageConfig: stage,
          displayFrames: 5,
          random: random,
        );
        expect(t.options, hasLength(2));
        expect(t.options, contains(t.centre));
        expect(t.options.toSet(), hasLength(2));
        expect(t.outerPosition != null, stage.outerTarget);
        if (t.outerPosition case final p?) expect(p, inInclusiveRange(0, 7));
        expect(t.distractors, stage.distractors);
        final similar = SpeedPicture.similarPairs.any(
          (pair) => pair.contains(t.options.first),
        );
        expect(similar, stage.similarPictures);
      }
    });

    test('needs both answers right, and round-trips through JSON', () {
      final t = SpeedTrial.generate(
        stage: 2,
        stageConfig: SpeedConfig.defaultStages[1],
        displayFrames: 7,
        random: Random(1),
      )..centreAnswer = null;
      t.centreAnswer = t.centre;
      t.positionAnswer = (t.outerPosition! + 1) % 8;
      expect(t.centreCorrect, isTrue);
      expect(t.correct, isFalse);
      t.positionAnswer = t.outerPosition;
      t
        ..measuredFrames = 7
        ..measuredDuration = const Duration(microseconds: 116669);
      expect(t.correct, isTrue);

      final trial = t.toTrial();
      expect(trial.condition, 'stage_2');
      expect(trial.reactionTime, isNull);
      final back = Trial.fromJson(
        jsonDecode(jsonEncode(trial.toJson())) as Map<String, Object?>,
      );
      expect(back.data, trial.data);
      final restored = SpeedTrial.fromJson(back.data!)!;
      expect(restored.toJson(), t.toJson());
    });

    test('older trials without data still load and save the same', () {
      final old = {'correct': true, 'rtMs': 250.0, 'condition': null};
      final trial = Trial.fromJson(old);
      expect(trial.data, isNull);
      expect(trial.toJson(), old);
    });
  });

  group('SpeedTask', () {
    const frame = Duration(microseconds: 16667);
    const focus = Duration(milliseconds: 100);
    const feedback = Duration(milliseconds: 200);
    const config = SpeedConfig(startFrames: 3, maskFrames: 2);

    final centre = find.byKey(const ValueKey('speed-centre'));
    final mask = find.byKey(const ValueKey('speed-mask'));
    final focusPoint = find.byKey(const ValueKey('speed-focus'));

    late List<SpeedTaskDebug> debug;
    late List<SpeedStaircaseState> states;

    Future<TaskSession? Function()> start(
      WidgetTester tester, {
      int trials = 1,
      SpeedStaircaseState? state,
      bool reduceMotion = false,
    }) async {
      debug = [];
      states = [];
      TaskSession? result;
      await tester.pumpWidget(
        _host(
          SpeedTask(
            trialCount: trials,
            config: config,
            initialState: state,
            random: Random(4),
            reduceMotion: reduceMotion,
            focusDelay: focus,
            feedbackDuration: feedback,
            frameInterval: frame,
            onDebug: debug.add,
            onStaircaseChanged: states.add,
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      return () => result;
    }

    /// Taps the focus cross and waits until the pictures are drawn.
    Future<IconData> present(WidgetTester tester) async {
      expect(find.text('Look at the cross, then tap it to begin.'), findsOne);
      await tester.tap(focusPoint);
      await tester.pump();
      expect(centre, findsNothing);
      await tester.pump(focus);
      expect(centre, findsOneWidget);
      return tester.widget<Icon>(centre).icon!;
    }

    Future<void> frames(WidgetTester tester, int n) async {
      for (var i = 0; i < n; i++) {
        await tester.pump(frame);
      }
    }

    Future<void> answerPicture(WidgetTester tester, IconData icon) async {
      final option = find.ancestor(
        of: find.byIcon(icon),
        matching: find.byType(FilledButton),
      );
      await tester.tap(option);
      await tester.pump();
    }

    testWidgets('shows the picture for exactly the set number of frames', (
      tester,
    ) async {
      final result = await start(tester);
      final icon = await present(tester);

      await frames(tester, 2);
      expect(centre, findsOneWidget);
      await frames(tester, 1);
      expect(centre, findsNothing);
      expect(mask, findsOneWidget);
      expect(debug.single.measuredFrames, 3);
      expect(debug.single.droppedFrames, isFalse);
      expect(debug.single.displayFrames, 3);
      expect(debug.single.stage, 1);

      await frames(tester, 1);
      expect(mask, findsOneWidget);
      await frames(tester, 1);
      expect(find.text('Which picture was in the middle?'), findsOneWidget);
      // Untimed: the question waits.
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Which picture was in the middle?'), findsOneWidget);
      // Answers carry a text label, not just an icon, and are large.
      final buttons = find.byType(FilledButton);
      expect(buttons, findsNWidgets(2));
      for (final b in buttons.evaluate()) {
        final size = tester.getSize(find.byWidget(b.widget));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }

      await answerPicture(tester, icon);
      expect(find.text('Correct'), findsOneWidget);
      expect(result(), isNull);
      await tester.pump(feedback);

      final session = result()!;
      expect(session.taskId, 'speed');
      expect(session.domain, CognitiveDomain.processingSpeed);
      final trial = session.trials.single;
      expect(trial.correct, isTrue);
      expect(trial.condition, 'stage_1');
      expect(trial.reactionTime, isNull);
      expect(trial.data!['displayFrames'], 3);
      expect(trial.data!['measuredFrames'], 3);
      expect(trial.data!['droppedFrames'], false);
      expect(states, hasLength(1));
    });

    testWidgets('from stage 2 also asks where the dot was', (tester) async {
      final result = await start(
        tester,
        state: SpeedStaircaseState(stage: 2, displayFrames: 2),
      );
      final icon = await present(tester);
      await frames(tester, 2 + 2);
      await answerPicture(tester, icon);

      expect(find.text('Where was the dot?'), findsOneWidget);
      for (var i = 0; i < 8; i++) {
        final target = find.byKey(ValueKey('speed-position-$i'));
        expect(tester.getSize(target).width, greaterThanOrEqualTo(48));
      }
      expect(find.bySemanticsLabel('Top right'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('speed-position-3')));
      await tester.pump();
      await tester.pump(feedback);

      final data = result()!.trials.single.data!;
      expect(data['stage'], 2);
      expect(data['centreAnswer'], data['centre']);
      expect(data['positionAnswer'], 3);
      expect(result()!.trials.single.correct, data['outerPosition'] == 3);
    });

    testWidgets('a late frame repeats the trial without scoring it', (
      tester,
    ) async {
      final result = await start(tester);
      final icon = await present(tester);
      await tester.pump(frame);
      // A stall: this frame comes six frames late.
      await tester.pump(frame * 6);
      await frames(tester, 1);
      expect(mask, findsOneWidget);
      expect(debug.single.droppedFrames, isTrue);
      expect(debug.single.measuredFrames, greaterThan(3));
      await frames(tester, 2);

      expect(find.textContaining('Let’s look again'), findsOneWidget);
      expect(find.text('Which picture was in the middle?'), findsNothing);
      expect(states, isEmpty);
      await tester.pump(feedback);

      // The same picture is shown again, at the same display time.
      expect(await present(tester), icon);
      await frames(tester, 3 + 2);
      await answerPicture(tester, icon);
      await tester.pump(feedback);

      final session = result()!;
      expect(session.trials, hasLength(1));
      expect(session.trials.single.data!['droppedFrames'], false);
      expect(debug.map((d) => d.droppedFrames), [true, false]);
      expect(debug.last.repeatedTrials, 1);
      expect(states, hasLength(1));
    });

    testWidgets('ends early if frames keep dropping', (tester) async {
      TaskSession? result;
      await tester.pumpWidget(
        _host(
          SpeedTask(
            config: config,
            maxRepeats: 0,
            focusDelay: focus,
            feedbackDuration: feedback,
            frameInterval: frame,
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(focusPoint);
      await tester.pump(focus);
      await tester.pump(frame * 3);
      await frames(tester, 2 + 2);
      expect(result!.trials, isEmpty);
    });

    testWidgets('leaving the app discards the trial in progress', (
      tester,
    ) async {
      final result = await start(tester);
      await present(tester);
      await frames(tester, 1);

      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();
      expect(find.text('Paused'), findsOneWidget);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text('Paused'), findsOneWidget);
      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pump();
      expect(states, isEmpty);

      // A fresh trial, still the first of one.
      expect(find.text('1 of 1'), findsOneWidget);
      final icon = await present(tester);
      await frames(tester, 3 + 2);
      await answerPicture(tester, icon);
      await tester.pump(feedback);
      expect(result()!.trials, hasLength(1));
      expect(states, hasLength(1));
    });

    testWidgets('leaving during the questions discards the trial too', (
      tester,
    ) async {
      final result = await start(tester);
      await present(tester);
      await frames(tester, 3 + 2);
      expect(find.text('Which picture was in the middle?'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('Which picture was in the middle?'), findsNothing);
      expect(focusPoint, findsOneWidget);
      expect(result(), isNull);
      expect(states, isEmpty);
    });

    testWidgets('expects frames at the display refresh rate by default', (
      tester,
    ) async {
      final seen = <SpeedTaskDebug>[];
      await tester.pumpWidget(
        _host(
          SpeedTask(
            config: config,
            focusDelay: focus,
            onDebug: seen.add,
            onComplete: (_) {},
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(focusPoint);
      await tester.pump(focus);
      await frames(tester, 3);
      final rate = tester.view.display.refreshRate;
      final hz = rate > 1 ? rate : 60;
      expect(seen.single.frameInterval.inMicroseconds, closeTo(1e6 / hz, 1));
      expect(seen.single.toString(), contains('stage 1, frames 3'));
    });

    testWidgets('reduce motion uses a plain grey mask', (tester) async {
      await start(tester, reduceMotion: true);
      await present(tester);
      await frames(tester, 3);
      expect(mask, findsOneWidget);
      final card = find.descendant(
        of: mask,
        matching: find.byType(DecoratedBox),
      );
      final box = tester.widget<DecoratedBox>(card).decoration as BoxDecoration;
      expect(box.color, Colors.grey.shade500);
      expect(
        find.descendant(of: mask, matching: find.byType(CustomPaint)),
        findsNothing,
      );
    });

    testWidgets('the staircase carries on across trials', (tester) async {
      final result = await start(tester, trials: 3);
      for (var i = 0; i < 3; i++) {
        final icon = await present(tester);
        await frames(tester, 3 + 2);
        await answerPicture(tester, icon);
        await tester.pump(feedback);
      }
      expect(result()!.trials, hasLength(3));
      // Three right in a row: shorter, down to the floor of one frame.
      expect(states.last.displayFrames, 1);
      expect(states.last.trialCount, 3);
    });
  });
}

import 'dart:convert';
import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget task) => MaterialApp(home: Scaffold(body: task));

/// Frame numbers from the frame time stamp, and timings sent by the test.
class _FakeTimings extends SpeedFrameTimings {
  final frames = <int>[];
  TimingsCallback? _listener;

  @override
  int? get currentFrameNumber {
    final n = SchedulerBinding.instance.currentFrameTimeStamp.inMicroseconds;
    if (!frames.contains(n)) frames.add(n);
    return n;
  }

  @override
  void addListener(TimingsCallback callback) => _listener = callback;

  @override
  void removeListener(TimingsCallback callback) => _listener = null;

  /// Reports [frame] as drawn [span] after its vsync started.
  void report(int frame, Duration span) => _listener!([
    FrameTiming(
      vsyncStart: 1000,
      buildStart: 1000,
      buildFinish: 2000,
      rasterStart: 2000,
      rasterFinish: 1000 + span.inMicroseconds,
      rasterFinishWallTime: 1000 + span.inMicroseconds,
      frameNumber: frame,
    ),
  ]);
}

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

    test('defaults are whole 60 Hz frames, as before', () {
      const c = SpeedConfig();
      expect(c.startMs / msPer60HzFrame, closeTo(24, 1e-9));
      expect(c.minMs / msPer60HzFrame, closeTo(1, 1e-9));
      expect(c.maxMs / msPer60HzFrame, closeTo(30, 1e-9));
      expect(c.maskMs, closeTo(500, 1e-9));
    });

    test('reports every problem', () {
      const bad = SpeedConfig(
        minMs: 0,
        maxMs: 10,
        startMs: 12,
        stepMs: 0,
        advanceAtOrBelowMs: 5,
        droppedFrameFactor: 1,
        stages: [],
      );
      final problems = bad.problems();
      expect(problems, hasLength(5));
      expect(bad.validate, throwsArgumentError);
      expect(() => SpeedStaircase(config: bad), throwsArgumentError);
    });

    test('turns milliseconds into whole frames at 60, 90 and 120 Hz', () {
      Duration hz(double rate) => Duration(microseconds: (1e6 / rate).round());
      final cases = {
        // ms: [60 Hz, 90 Hz, 120 Hz]
        400.0: [24, 36, 48],
        100.0: [6, 9, 12],
        50.0: [3, 5, 6],
        msPer60HzFrame: [1, 2, 2],
        5.0: [1, 1, 1],
      };
      cases.forEach((ms, frames) {
        expect(
          [
            for (final rate in [60.0, 90.0, 120.0])
              SpeedConfig.framesFor(ms, hz(rate)),
          ],
          frames,
          reason: '$ms ms',
        );
      });
      // Never zero frames, even with no usable interval.
      expect(SpeedConfig.framesFor(1, Duration.zero), 1);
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
      startMs: 200,
      initialStepMs: 40,
      stepMs: 20,
      largeStepReversals: 1,
    );

    test('three correct in a row step down; one error steps up', () {
      final s = SpeedStaircase(config: config);
      expect(s.record(correct: true), SpeedStaircaseChange.none);
      expect(s.record(correct: true), SpeedStaircaseChange.none);
      expect(s.displayMs, 200);
      expect(s.record(correct: true), SpeedStaircaseChange.shorter);
      expect(s.displayMs, 160);
      expect(s.reversals, isEmpty);

      // An error reverses direction at 160 and steps up by the smaller step.
      expect(s.record(correct: false), SpeedStaircaseChange.longer);
      expect(s.reversals, [160]);
      expect(s.displayMs, 180);

      // An error resets the run of correct answers.
      s
        ..record(correct: true)
        ..record(correct: true)
        ..record(correct: false);
      expect(s.displayMs, 200);
      expect(s.reversals, [160]);
      s
        ..record(correct: true)
        ..record(correct: true)
        ..record(correct: true);
      expect(s.displayMs, 180);
      expect(s.reversals, [160, 200]);
      expect(s.thresholdEstimate, 180);
      expect(s.trialCount, 10);
    });

    test('stays within the floor and ceiling', () {
      final s = SpeedStaircase(
        config: const SpeedConfig(
          startMs: 20,
          minMs: 10,
          maxMs: 40,
          initialStepMs: 30,
          advanceAtOrBelowMs: 10,
          reversalsToAdvance: 99,
        ),
      );
      for (var i = 0; i < 9; i++) {
        s.record(correct: true);
      }
      expect(s.displayMs, 10);
      for (var i = 0; i < 5; i++) {
        s.record(correct: false);
      }
      expect(s.displayMs, 40);
    });

    test('moves on a stage after reversals near the floor, '
        'but only on a correct answer', () {
      final s = SpeedStaircase(
        config: const SpeedConfig(
          startMs: 30,
          minMs: 10,
          initialStepMs: 10,
          advanceAtOrBelowMs: 20,
          reversalsToAdvance: 2,
        ),
      );
      void down() {
        for (var i = 0; i < 3; i++) {
          s.record(correct: true);
        }
      }

      down(); // 30 -> 20
      s.record(correct: false); // reversal at 20 -> 30
      down(); // reversal at 30 (not counted) -> 20
      expect(s.stage, 1);
      // The second reversal near the floor comes with a wrong answer: the
      // stage waits.
      expect(s.record(correct: false), SpeedStaircaseChange.longer);
      expect(s.stage, 1);
      // The next correct answer moves on.
      expect(s.record(correct: true), SpeedStaircaseChange.stageUp);
      expect(s.stage, 2);
      expect(s.displayMs, 30);
      expect(s.reversals, isEmpty);
    });

    test('the stage never goes up straight after a wrong answer', () {
      final random = Random(11);
      final s = SpeedStaircase(
        config: const SpeedConfig(
          startMs: 60,
          advanceAtOrBelowMs: 60,
          reversalsToAdvance: 1,
        ),
      );
      var ups = 0;
      for (var i = 0; i < 2000; i++) {
        final ok = random.nextDouble() < 0.7;
        final before = s.stage;
        final change = s.record(correct: ok);
        if (!ok) {
          expect(change, isNot(SpeedStaircaseChange.stageUp));
          expect(s.stage, lessThanOrEqualTo(before));
        }
        if (change == SpeedStaircaseChange.stageUp) ups++;
      }
      expect(ups, greaterThan(0));
    });

    test('moves back a stage after repeated errors at the ceiling', () {
      final s = SpeedStaircase(
        config: const SpeedConfig(errorsAtCeilingToStepBack: 2),
        state: SpeedStaircaseState(stage: 3, displayMs: 500),
      );
      expect(s.record(correct: false), SpeedStaircaseChange.longer);
      expect(s.record(correct: false), SpeedStaircaseChange.stageDown);
      expect(s.stage, 2);
      expect(s.displayMs, const SpeedConfig().startMs);
      // Never below stage 1.
      final first = SpeedStaircase(
        config: const SpeedConfig(errorsAtCeilingToStepBack: 1),
        state: SpeedStaircaseState(stage: 1, displayMs: 500),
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

    test('states saved in 60 Hz frames by older versions still load', () {
      final old = jsonDecode(
        '{"stage":2,"displayFrames":9,"correctRun":1,"lastDirection":-1,'
        '"reversals":[8,12],"advanceReversals":0,"ceilingErrors":0,'
        '"trialCount":40}',
      );
      final state = SpeedStaircaseState.fromJson(old as Map<String, Object?>);
      expect(state.stage, 2);
      expect(state.displayMs, closeTo(150, 0.001));
      expect(state.reversals[0], closeTo(133.333, 0.001));
      expect(state.reversals[1], closeTo(200, 0.001));
      expect(state.correctRun, 1);
      expect(state.lastDirection, -1);
      expect(state.trialCount, 40);
      // It carries on as before, and saves in the new form.
      final s = SpeedStaircase(state: state.forNextSession());
      expect(s.displayMs, closeTo(166.667 + 33.333, 0.01));
      expect(s.state.toJson(), contains('displayMs'));
      expect(s.state.toJson(), isNot(contains('displayFrames')));
    });

    test('the next session starts just above the last threshold', () {
      final state = SpeedStaircaseState(
        stage: 2,
        displayMs: 90,
        reversals: [80, 120, 100, 140],
        correctRun: 2,
        trialCount: 40,
      );
      final next = state.forNextSession(
        const SpeedConfig(thresholdReversals: 2),
      );
      expect(next.stage, 2);
      expect(next.displayMs, closeTo(120 + 2 * msPer60HzFrame, 0.001));
      expect(next.reversals, isEmpty);
      expect(next.correctRun, 0);
      expect(next.trialCount, 40);
      // No reversals yet: carry on from the current display time.
      expect(
        SpeedStaircaseState(stage: 1, displayMs: 90).forNextSession().displayMs,
        closeTo(90 + 2 * msPer60HzFrame, 0.001),
      );
    });

    for (final seed in [1, 2, 3, 4, 5]) {
      test('a simulated player settles near 79% correct (seed $seed)', () {
        // The simulated person is described in 60 Hz frames, as before.
        const mid = 10.0, slope = 2.0;
        final truth = _trueThreshold(mid: mid, slope: slope) * msPer60HzFrame;
        final random = Random(seed);
        // No stage changes: this checks the staircase alone.
        final s = SpeedStaircase(
          config: const SpeedConfig(reversalsToAdvance: 1000),
        );
        var correct = 0;
        const trials = 300;
        for (var i = 0; i < trials; i++) {
          final p = _pCorrect(
            s.displayMs / msPer60HzFrame,
            mid: mid,
            slope: slope,
          );
          final ok = random.nextDouble() < p;
          if (ok) correct++;
          s.record(correct: ok);
        }
        final accuracy = correct / trials;
        expect(accuracy, inInclusiveRange(0.75, 0.83));
        expect(s.thresholdEstimate, closeTo(truth, 2.5 * msPer60HzFrame));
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
          displayMs: 80,
          random: random,
        );
        expect(t.displayMs, 80);
        expect(t.displayFrames, isNull);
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
        displayMs: 7 * msPer60HzFrame,
        random: Random(1),
      )..centreAnswer = null;
      t.centreAnswer = t.centre;
      t.positionAnswer = (t.outerPosition! + 1) % 8;
      expect(t.centreCorrect, isTrue);
      expect(t.correct, isFalse);
      t.positionAnswer = t.outerPosition;
      t
        ..displayFrames = 14
        ..frameInterval = const Duration(microseconds: 8333)
        ..measuredFrames = 14
        ..measuredDuration = const Duration(microseconds: 116669);
      expect(t.correct, isTrue);

      final trial = t.toTrial();
      expect(trial.condition, 'stage_2');
      expect(trial.reactionTime, isNull);
      expect(trial.data!['displayMs'], closeTo(116.667, 0.001));
      expect(trial.data!['displayFrames'], 14);
      expect(trial.data!['frameIntervalMs'], 8.333);
      expect(trial.data!['measuredMs'], 116.669);
      final back = Trial.fromJson(
        jsonDecode(jsonEncode(trial.toJson())) as Map<String, Object?>,
      );
      expect(back.data, trial.data);
      final restored = SpeedTrial.fromJson(back.data!)!;
      expect(restored.toJson(), t.toJson());
    });

    test('trials saved in 60 Hz frames by older versions still load', () {
      final old = {
        'stage': 1,
        'centre': 'cup',
        'options': ['cup', 'key'],
        'outerPosition': null,
        'distractors': false,
        'displayFrames': 6,
        'measuredFrames': 6,
        'measuredMs': 100.2,
        'droppedFrames': false,
        'centreAnswer': 'cup',
        'positionAnswer': null,
        'correct': true,
      };
      final t = SpeedTrial.fromJson(old)!;
      expect(t.displayMs, closeTo(100, 1e-9));
      expect(t.displayFrames, 6);
      expect(t.frameInterval, isNull);
      expect(t.correct, isTrue);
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
    const config = SpeedConfig(
      startMs: 3 * msPer60HzFrame,
      maskMs: 2 * msPer60HzFrame,
    );

    final centre = find.byKey(const ValueKey('speed-centre'));
    final mask = find.byKey(const ValueKey('speed-mask'));
    final focusPoint = find.byKey(const ValueKey('speed-focus'));

    late List<SpeedTaskDebug> debug;
    late List<SpeedStaircaseState> states;
    late int endedEarly;

    Future<TaskSession? Function()> start(
      WidgetTester tester, {
      int trials = 1,
      SpeedStaircaseState? state,
      bool reduceMotion = false,
      Duration? interval = frame,
      SpeedFrameTimings timings = const PlatformSpeedFrameTimings(),
      int maxRepeats = 10,
      Duration focusDelay = focus,
    }) async {
      debug = [];
      states = [];
      endedEarly = 0;
      TaskSession? result;
      await tester.pumpWidget(
        _host(
          SpeedTask(
            trialCount: trials,
            config: config,
            initialState: state,
            random: Random(4),
            reduceMotion: reduceMotion,
            focusDelay: focusDelay,
            feedbackDuration: feedback,
            frameInterval: interval,
            frameTimings: timings,
            maxRepeats: maxRepeats,
            onDebug: debug.add,
            onStaircaseChanged: states.add,
            onComplete: (s) => result = s,
            onEndedEarly: () => endedEarly++,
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
      expect(debug.single.displayMs, closeTo(50, 0.001));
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
      expect(trial.data!['displayMs'], closeTo(50, 0.001));
      expect(trial.data!['displayFrames'], 3);
      expect(trial.data!['frameIntervalMs'], 16.667);
      expect(trial.data!['measuredFrames'], 3);
      expect(trial.data!['measuredMs'], 50.001);
      expect(trial.data!['droppedFrames'], false);
      expect(states, hasLength(1));
    });

    testWidgets('from stage 2 also asks where the dot was', (tester) async {
      final result = await start(
        tester,
        state: SpeedStaircaseState(stage: 2, displayMs: 2 * msPer60HzFrame),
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

    testWidgets('stage 4 draws outline shapes around the ring', (tester) async {
      final result = await start(
        tester,
        state: SpeedStaircaseState(stage: 4, displayMs: 2 * msPer60HzFrame),
      );
      final icon = await present(tester);
      // The shapes are painted with the picture: the frame must draw cleanly.
      expect(tester.takeException(), isNull);
      await frames(tester, 2 + 2);
      await answerPicture(tester, icon);
      expect(find.text('Where was the dot?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('speed-position-0')));
      await tester.pump();
      await tester.pump(feedback);

      final data = result()!.trials.single.data!;
      expect(data['stage'], 4);
      expect(data['distractors'], isTrue);
      expect(tester.takeException(), isNull);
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

    testWidgets('a session with nothing scored ends early, not complete', (
      tester,
    ) async {
      final result = await start(tester, maxRepeats: 0);
      await present(tester);
      await tester.pump(frame * 4); // A stall while the picture shows.
      await frames(tester, 2 + 2);
      expect(debug.single.droppedFrames, isTrue);
      expect(result(), isNull);
      expect(endedEarly, 1);
      expect(find.text(SpeedTask.endedEarlyMessage), findsOneWidget);
      expect(states, isEmpty);
      // Nothing more happens, even on leaving and coming back.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text(SpeedTask.endedEarlyMessage), findsOneWidget);
      expect(endedEarly, 1);
    });

    testWidgets('ends early with the trials so far if any were scored', (
      tester,
    ) async {
      final result = await start(tester, trials: 3, maxRepeats: 0);
      final icon = await present(tester);
      await frames(tester, 3 + 2);
      await answerPicture(tester, icon);
      await tester.pump(feedback);
      await present(tester);
      await tester.pump(frame * 4);
      await frames(tester, 2 + 2);
      expect(result()!.trials, hasLength(1));
      expect(endedEarly, 0);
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

    /// Runs one trial with frames [actual] apart and no fixed interval,
    /// while the screen reports [reportedHz].
    Future<void> mismatch(
      WidgetTester tester, {
      required double reportedHz,
      required Duration actual,
    }) async {
      tester.view.display.refreshRate = reportedHz;
      addTearDown(tester.view.display.resetRefreshRate);
      final result = await start(
        tester,
        interval: null,
        focusDelay: const Duration(milliseconds: 300),
      );
      await tester.tap(focusPoint);
      await tester.pump();
      var waited = 0;
      while (centre.evaluate().isEmpty) {
        await tester.pump(actual);
        expect(++waited, lessThan(100));
      }
      final icon = tester.widget<Icon>(centre).icon!;
      var shown = 0;
      while (centre.evaluate().isNotEmpty) {
        await tester.pump(actual);
        shown++;
      }
      expect(mask, findsOneWidget);
      while (find.text('Which picture was in the middle?').evaluate().isEmpty) {
        await tester.pump(actual);
        expect(find.textContaining('look again'), findsNothing);
      }
      await answerPicture(tester, icon);
      await tester.pump(feedback);

      final d = debug.single;
      expect(d.droppedFrames, isFalse);
      expect(d.frameInterval.inMicroseconds, closeTo(actual.inMicroseconds, 1));
      final expectedFrames = (50 / (actual.inMicroseconds / 1000)).round();
      expect(shown, expectedFrames);
      expect(d.displayFrames, expectedFrames);
      final data = result()!.trials.single.data!;
      expect(data['displayMs'], closeTo(50, 0.001));
      expect(data['measuredMs'] as double, closeTo(50, 0.01));
      expect(
        data['frameIntervalMs'] as double,
        closeTo(actual.inMicroseconds / 1000, 0.002),
      );
      expect(data['droppedFrames'], false);
    }

    testWidgets('measures frames: reported 120 Hz but running at 60 Hz', (
      tester,
    ) async {
      await mismatch(tester, reportedHz: 120, actual: frame);
    });

    testWidgets('measures frames: reported 60 Hz but running at 120 Hz', (
      tester,
    ) async {
      await mismatch(
        tester,
        reportedHz: 60,
        actual: const Duration(microseconds: 8333),
      );
    });

    testWidgets('uses the reported refresh rate until it has measured', (
      tester,
    ) async {
      tester.view.display.refreshRate = 90;
      addTearDown(tester.view.display.resetRefreshRate);
      await start(tester, interval: null);
      await present(tester); // Too few frames to measure.
      await frames(tester, 6);
      expect(debug.single.frameInterval.inMicroseconds, closeTo(11111, 1));
      expect(debug.single.toString(), contains('stage 1, 50.0 ms = 5 frames'));
    });

    testWidgets('a picture frame drawn late repeats the trial', (tester) async {
      final timings = _FakeTimings();
      final result = await start(tester, timings: timings);
      final icon = await present(tester);
      await frames(tester, 3);
      expect(mask, findsOneWidget);
      // Three picture frames and the first mask frame are watched.
      expect(timings.frames, hasLength(4));
      timings
        ..report(timings.frames[0], frame)
        ..report(timings.frames[1], frame * 3); // Missed its slot.
      await frames(tester, 2);
      expect(find.textContaining('Let’s look again'), findsOneWidget);
      expect(states, isEmpty);
      await tester.pump(feedback);

      expect(await present(tester), icon);
      await frames(tester, 3 + 2);
      await answerPicture(tester, icon);
      await tester.pump(feedback);
      expect(result()!.trials.single.data!['lateRaster'], false);
      expect(states, hasLength(1));
    });

    testWidgets('late timings that arrive during the question still count', (
      tester,
    ) async {
      final timings = _FakeTimings();
      final result = await start(tester, timings: timings);
      final icon = await present(tester);
      await frames(tester, 3 + 2);
      expect(find.text('Which picture was in the middle?'), findsOneWidget);
      // Timings for frames that were not pictures are ignored.
      timings.report(12345, frame * 10);
      timings.report(timings.frames.last, frame); // On time.
      timings.report(timings.frames.first, frame * 4); // Late.
      await answerPicture(tester, icon);
      expect(find.textContaining('Let’s look again'), findsOneWidget);
      expect(states, isEmpty);
      await tester.pump(feedback);
      await present(tester);
      await frames(tester, 3 + 2);
      await answerPicture(tester, icon);
      await tester.pump(feedback);
      expect(result()!.trials, hasLength(1));
      expect(debug.last.repeatedTrials, 1);
    });

    testWidgets('timings on time do not repeat anything', (tester) async {
      final timings = _FakeTimings();
      final result = await start(tester, timings: timings);
      final icon = await present(tester);
      await frames(tester, 3);
      for (final f in timings.frames) {
        timings.report(f, frame * 1.5);
      }
      await frames(tester, 2);
      await answerPicture(tester, icon);
      await tester.pump(feedback);
      expect(result()!.trials, hasLength(1));
    });

    testWidgets('reduce motion fades gently with no flash', (tester) async {
      await start(tester, reduceMotion: true);
      Color field() =>
          (tester
                      .widget<DecoratedBox>(
                        find
                            .ancestor(
                              of: focusPoint.evaluate().isNotEmpty
                                  ? find.byIcon(Icons.add)
                                  : find.byKey(
                                      const ValueKey('speed-picture-opacity'),
                                    ),
                              matching: find.byType(DecoratedBox),
                            )
                            .first,
                      )
                      .decoration
                  as BoxDecoration)
              .color!;
      final calm = field();
      await present(tester);
      expect(field(), calm);
      double picture() => tester
          .widget<Opacity>(find.byKey(const ValueKey('speed-picture-opacity')))
          .opacity;
      // The picture fades in over its first frames.
      expect(picture(), 0.5);
      await frames(tester, 1);
      expect(picture(), 1);
      await frames(tester, 2);
      // Then fades out under a plain card on the same calm field.
      expect(mask, findsOneWidget);
      expect(picture(), 0.5);
      expect(field(), calm);
      final card = find.byKey(const ValueKey('speed-mask-card'));
      final cardOpacity = tester
          .widget<Opacity>(
            find.ancestor(of: card, matching: find.byType(Opacity)).first,
          )
          .opacity;
      expect(cardOpacity, 0.5);
      final box = tester.widget<DecoratedBox>(card).decoration as BoxDecoration;
      final scheme = Theme.of(tester.element(card)).colorScheme;
      expect(box.color, scheme.surfaceContainerHigh);
      await frames(tester, 1);
      // Fully covered: only the card on the calm field.
      expect(centre, findsNothing);
      expect(card, findsOneWidget);
      await frames(tester, 1);
      expect(find.text('Which picture was in the middle?'), findsOneWidget);
    });

    /// How many times the whole task is built from the first picture frame
    /// to the question, at default timings: 24 frames of pictures, then 30
    /// of the mask.
    Future<int> buildsPerPresentation(
      WidgetTester tester, {
      required bool reduceMotion,
    }) async {
      await tester.pumpWidget(
        _host(
          SpeedTask(
            trialCount: 1,
            random: Random(4),
            reduceMotion: reduceMotion,
            focusDelay: focus,
            frameInterval: frame,
            onComplete: (_) {},
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(focusPoint);
      await tester.pump();
      await tester.pump(focus);
      expect(centre, findsOneWidget);
      // The progress bar is made afresh each time the whole task is built.
      final progress = find.byType(TaskProgress);
      final builds = <Widget>{tester.widget(progress)};
      var frameCount = 0;
      while (find.text('Which picture was in the middle?').evaluate().isEmpty) {
        await tester.pump(frame);
        builds.add(tester.widget(progress));
        frameCount++;
      }
      expect(frameCount, greaterThanOrEqualTo(24 + 30));
      return builds.length;
    }

    testWidgets('the pictures and mask do not rebuild the task every frame', (
      tester,
    ) async {
      // Pictures, mask, question.
      expect(await buildsPerPresentation(tester, reduceMotion: false), 3);
    });

    testWidgets('reduce motion rebuilds the task only while fading', (
      tester,
    ) async {
      // Only the frames where an opacity changes rebuild: three steps of
      // the fade-in, six of the fade-out, and the change to the question.
      expect(
        await buildsPerPresentation(tester, reduceMotion: true),
        lessThanOrEqualTo(3 + 6 + 2),
      );
    });

    testWidgets('the intro mentions Reduce motion for flashing images', (
      tester,
    ) async {
      await tester.pumpWidget(_host(SpeedTask(onComplete: (_) {})));
      expect(
        find.textContaining('If flashing images bother you'),
        findsOneWidget,
      );
      await tester.pumpWidget(
        _host(SpeedTask(reduceMotion: true, onComplete: (_) {})),
      );
      expect(find.textContaining('fade in and out gently'), findsOneWidget);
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
      expect(states.last.displayMs, closeTo(msPer60HzFrame, 0.001));
      expect(states.last.trialCount, 3);
    });
  });

  testWidgets('an intro note is shown on the start screen', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SpeedTask(onComplete: (_) {}, introNote: 'A note.'),
        ),
      ),
    );
    expect(find.textContaining('A note.'), findsOneWidget);
  });
}

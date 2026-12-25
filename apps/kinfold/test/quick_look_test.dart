import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/features/games/game_catalog.dart';
import 'package:kinfold/features/speed/quick_look_game.dart';

import 'app_test.dart' show openGame, pumpApp;

/// A session saved by an older version, with display time in 60 Hz frames.
TaskSession _session(List<(int stage, int frames)> trials) => TaskSession(
  taskId: QuickLookGame.taskId,
  domain: CognitiveDomain.processingSpeed,
  startedAt: DateTime(2026, 12, 24),
  trials: [
    for (final (stage, frames) in trials)
      Trial(
        correct: true,
        condition: 'stage_$stage',
        data: {
          'stage': stage,
          'centre': SpeedPicture.distinct.first.id,
          'options': [
            SpeedPicture.distinct.first.id,
            SpeedPicture.distinct.last.id,
          ],
          'distractors': false,
          'displayFrames': frames,
        },
      ),
  ],
);

/// A session as saved now, from trials at [interval].
TaskSession _msSession(
  List<(int stage, double ms, bool correct)> trials, {
  Duration interval = const Duration(microseconds: 16667),
}) => TaskSession(
  taskId: QuickLookGame.taskId,
  domain: CognitiveDomain.processingSpeed,
  startedAt: DateTime(2026, 12, 24),
  trials: [
    for (final (stage, ms, correct) in trials)
      (SpeedTrial(
              stage: stage,
              centre: SpeedPicture.distinct.first,
              options: [
                SpeedPicture.distinct.first,
                SpeedPicture.distinct.last,
              ],
              outerPosition: null,
              distractors: false,
              displayMs: ms,
              displayFrames: SpeedConfig.framesFor(ms, interval),
              frameInterval: interval,
            )
            ..centreAnswer = correct
                ? SpeedPicture.distinct.first
                : SpeedPicture.distinct.last)
          .toTrial(),
  ],
);

void main() {
  test('level rises with shorter display times and higher stages', () {
    const config = SpeedConfig();
    final slowest = quickLookLevel(_session([(1, 30)]))!;
    final faster = quickLookLevel(_session([(1, 10)]))!;
    final nextStage = quickLookLevel(_session([(2, 30)]))!;
    expect(slowest, closeTo(1, 1e-9));
    expect(faster, closeTo(21, 1e-9));
    expect(nextStage, greaterThan(quickLookLevel(_session([(1, 1)]))!));
    expect(
      quickLookLevel(_msSession([(1, config.maxMs, true)])),
      closeTo(1, 1e-9),
    );
    // The mean of the last trials at the final stage decides the level.
    expect(quickLookLevel(_session([(1, 5), (1, 20)])), closeTo(18.5, 1e-9));
    expect(
      quickLookLevel(_session([(1, 2), (2, 20), (2, 24)])),
      closeTo(30 + 9, 1e-9),
    );
  });

  test('one late mistake barely moves the level', () {
    // Settled near 100 ms, then a mistake on the second-to-last trial
    // lengthens the last one by a step.
    final steady = [
      for (var i = 0; i < 12; i++) (3, i.isEven ? 100.0 : 116.667, true),
    ];
    final withSlip = [
      ...steady.take(11),
      (3, 116.667, false),
      (3, 133.333, true),
    ];
    final before = quickLookLevel(_msSession(steady))!;
    final after = quickLookLevel(_msSession(withSlip))!;
    expect((before - after).abs(), lessThan(0.5));
    expect(before.round(), after.round());
  });

  test('the level is the same at 60 Hz and 120 Hz', () {
    final trials = [(2, 150.0, true), (2, 133.333, true), (2, 116.667, false)];
    final at60 = quickLookLevel(_msSession(trials))!;
    final at120 = quickLookLevel(
      _msSession(trials, interval: const Duration(microseconds: 8333)),
    )!;
    expect(at120, at60);
  });

  test('unreadable trials do not replace readable ones', () {
    final good = _session([(1, 10)]);
    final withOdd = TaskSession(
      taskId: QuickLookGame.taskId,
      domain: CognitiveDomain.processingSpeed,
      startedAt: DateTime(2026, 12, 24),
      trials: [
        ...good.trials,
        const Trial(
          correct: true,
          data: {
            'stage': 1,
            'centre': 'not_a_picture',
            'options': ['not_a_picture'],
            'displayFrames': 30,
          },
        ),
        const Trial(correct: true, data: {'stage': 'one'}),
      ],
    );
    expect(quickLookLevel(withOdd), quickLookLevel(good));
  });

  test('sessions without usable trials have no level', () {
    expect(quickLookLevel(_session([])), isNull);
    final odd = TaskSession(
      taskId: QuickLookGame.taskId,
      domain: CognitiveDomain.processingSpeed,
      startedAt: DateTime(2026, 12, 24),
      trials: const [
        Trial(correct: true, data: {'stage': 'one'}),
        Trial(correct: true),
      ],
    );
    expect(quickLookLevel(odd), isNull);
  });

  test('saved difficulty is read back, and bad data is ignored', () {
    final state = SpeedStaircaseState.initial(const SpeedConfig());
    final store = InMemoryStore({
      QuickLookGame.stateKey: jsonEncode(state.toJson()),
    });
    expect(QuickLookGame.savedState(store)?.displayMs, state.displayMs);
    // Difficulty saved in 60 Hz frames by an older version still loads.
    final old = InMemoryStore({
      QuickLookGame.stateKey: '{"stage":2,"displayFrames":12,"reversals":[9]}',
    });
    expect(QuickLookGame.savedState(old)?.stage, 2);
    expect(QuickLookGame.savedState(old)?.displayMs, closeTo(200, 0.001));
    expect(QuickLookGame.savedState(InMemoryStore()), isNull);
    expect(
      QuickLookGame.savedState(
        InMemoryStore({QuickLookGame.stateKey: 'not json'}),
      ),
      isNull,
    );
  });

  test('Quick Look is in the catalogue and leads the speed exercises', () {
    final ids = gameCatalog.map((g) => g.taskId).toList();
    expect(ids, contains(QuickLookGame.taskId));
    expect(
      ids.indexOf(QuickLookGame.taskId),
      lessThan(ids.indexOf(ReactionTimeTask.taskId)),
    );
  });

  testWidgets('Quick Look opens from Exercises', (tester) async {
    await pumpApp(tester);
    await openGame(tester, 'Quick Look');
    expect(find.text('Start'), findsOneWidget);
    expect(find.textContaining('KINFOLD'), findsNothing);
  });

  testWidgets('a session that could not be timed saves nothing', (
    tester,
  ) async {
    final progress = ProgressStore();
    await pumpApp(tester, progress: progress);
    await openGame(tester, 'Quick Look');
    expect(
      find.textContaining('If flashing images bother you'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pump();
    const frame = Duration(microseconds: 16667);
    final centre = find.byKey(const ValueKey('speed-centre'));
    // Every presentation stalls while the picture shows, until the
    // exercise gives up.
    for (var i = 0; i < 11; i++) {
      await tester.tap(find.byKey(const ValueKey('speed-focus')));
      await tester.pump();
      while (centre.evaluate().isEmpty) {
        await tester.pump(frame);
      }
      await tester.pump(frame * 6);
      for (var f = 0; f < 80; f++) {
        await tester.pump(frame);
      }
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text(SpeedTask.endedEarlyMessage), findsOneWidget);
    expect(progress.sessions, isEmpty);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text(SpeedTask.endedEarlyMessage), findsNothing);
    expect(progress.sessions, isEmpty);
  });

  testWidgets('in a session, an untimed Quick Look moves on to the next', (
    tester,
  ) async {
    var skipped = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuickLookGame(
            store: InMemoryStore(),
            onComplete: (_) => fail('nothing should be saved'),
            onSkip: () => skipped++,
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pump();
    const frame = Duration(microseconds: 16667);
    final centre = find.byKey(const ValueKey('speed-centre'));
    for (var i = 0; i < 11; i++) {
      await tester.tap(find.byKey(const ValueKey('speed-focus')));
      await tester.pump();
      while (centre.evaluate().isEmpty) {
        await tester.pump(frame);
      }
      await tester.pump(frame * 6);
      for (var f = 0; f < 80; f++) {
        await tester.pump(frame);
      }
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text(SpeedTask.endedEarlyMessage), findsOneWidget);
    await tester.tap(find.text('Continue'));
    expect(skipped, 1);
  });

  testWidgets('the hidden developer view shows stage, display time and '
      'frames, and is off unless asked for', (tester) async {
    Future<void> pumpGame({required bool debug}) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuickLookGame(
            key: ValueKey(debug),
            store: InMemoryStore(),
            onComplete: (_) {},
            showDebug: debug,
          ),
        ),
      ),
    );
    // Off in ordinary builds: only --dart-define=KINFOLD_DEV=true turns it
    // on.
    await pumpGame(debug: false);
    expect(find.textContaining('Developer'), findsNothing);
    expect(find.textContaining(' frames (measured '), findsNothing);

    await pumpGame(debug: true);
    expect(find.text('Developer: waiting for the first trial'), findsOneWidget);
    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pump();
    const frame = Duration(microseconds: 16667);
    final focus = find.byKey(const ValueKey('speed-focus'));
    final details = find.textContaining(
      RegExp(
        r'^stage 1, [\d.]+ ms = \d+ '
        r'frames \(measured \d+',
      ),
    );
    for (var i = 0; i < 200 && details.evaluate().isEmpty; i++) {
      if (focus.evaluate().isNotEmpty) {
        await tester.tap(focus, warnIfMissed: false);
      }
      await tester.pump(frame);
    }
    expect(details, findsOneWidget);
  });
}

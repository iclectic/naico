import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/features/challenges/todays_challenge.dart';
import 'package:kinfold/features/games/game_catalog.dart';
import 'package:kinfold/features/home/home_screen.dart';
import 'package:kinfold/features/memory_lane/memory_lane_game.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';
import 'package:kinfold/features/session/session_plan.dart';
import 'package:kinfold/features/speed/quick_look_game.dart';
import 'package:kinfold/features/stories/story_recall_game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';

import 'app_test.dart' show tapVisible;

void main() {
  group('SessionProgress', () {
    final now = DateTime(2026, 12, 24, 15);

    test('an unfinished session today can be carried on', () async {
      final store = InMemoryStore();
      SessionProgress(
        kind: SessionKind.short,
        day: SessionProgress.dayOf(now),
        nextIndex: 1,
      ).save(store);
      await Future<void>.delayed(Duration.zero);
      final back = SessionProgress.unfinishedToday(store, now: now)!;
      expect(back.kind, SessionKind.short);
      expect(back.nextIndex, 1);
    });

    test(
      'yesterday\'s, finished and damaged sessions are not offered',
      () async {
        final store = InMemoryStore();
        SessionProgress(
          kind: SessionKind.short,
          day: DateTime(2026, 12, 23),
          nextIndex: 1,
        ).save(store);
        await Future<void>.delayed(Duration.zero);
        expect(SessionProgress.unfinishedToday(store, now: now), isNull);

        SessionProgress(
          kind: SessionKind.short,
          day: SessionProgress.dayOf(now),
          nextIndex: SessionKind.short.taskIds.length,
        ).save(store);
        await Future<void>.delayed(Duration.zero);
        expect(SessionProgress.unfinishedToday(store, now: now), isNull);

        expect(
          SessionProgress.unfinishedToday(
            InMemoryStore({SessionProgress.storageKey: '{"kind": "huge"}'}),
            now: now,
          ),
          isNull,
        );
        // Saved before the next exercise was recorded: still offered.
        expect(
          SessionProgress.unfinishedToday(
            InMemoryStore({
              SessionProgress.storageKey:
                  '{"kind": "short", "day": "2026-12-24", "nextIndex": 1}',
            }),
            now: now,
          ),
          isNotNull,
        );
        // Saved by a version whose short session had a different order.
        expect(
          SessionProgress.unfinishedToday(
            InMemoryStore({
              SessionProgress.storageKey:
                  '{"kind": "short", "day": "2026-12-24", "nextIndex": 1, '
                  '"next": "stroop"}',
            }),
            now: now,
          ),
          isNull,
        );
      },
    );

    test('a session left with an exercise to do is never read as done, '
        'even when an update made the session shorter', () {
      // Saved by the version whose standard session had Memory Lane fifth:
      // Colour Words, the sixth, was still to do.
      final store = InMemoryStore({
        SessionProgress.storageKey:
            '{"kind": "standard", "day": "2026-12-24", "nextIndex": 5, '
            '"next": "stroop"}',
      });
      expect(SessionProgress.finishedToday(store, now: now), isNull);
      expect(SessionProgress.unfinishedToday(store, now: now), isNull);
    });

    test('every exercise in a session is in the catalogue', () {
      for (final kind in SessionKind.values) {
        for (final id in kind.taskIds) {
          expect(gameById(id), isNotNull, reason: id);
        }
      }
      expect(SessionKind.short.taskIds.first, 'speed');
    });
  });

  group('Today\'s challenge', () {
    test('appears once in Exercises; each challenge has its own progress', () {
      final listed = gameCatalog
          .where((g) => g.inExercises)
          .map((g) => g.taskId);
      final progress = gameCatalog
          .where((g) => g.inProgress)
          .map((g) => g.taskId);
      expect(listed, contains(TodaysChallenge.taskId));
      expect(progress, isNot(contains(TodaysChallenge.taskId)));
      for (final kind in ChallengeKind.values) {
        expect(listed, isNot(contains(kind.taskId)));
        expect(progress, contains(kind.taskId));
      }
    });

    test('saved levels are read back, with safe defaults', () {
      expect(TodaysChallenge.savedLevel(InMemoryStore(), 'challenge_maths'), 1);
      final store = InMemoryStore({
        TodaysChallenge.levelKey('challenge_maths'): '3',
        TodaysChallenge.levelKey('challenge_words'): '9',
        TodaysChallenge.levelKey('challenge_patterns'): 'x',
      });
      expect(TodaysChallenge.savedLevel(store, 'challenge_maths'), 3);
      expect(TodaysChallenge.savedLevel(store, 'challenge_words'), 3);
      expect(TodaysChallenge.savedLevel(store, 'challenge_patterns'), 1);
    });

    testWidgets('shows the challenge for the given day', (tester) async {
      for (final kind in ChallengeKind.values) {
        // Find a date that rotates to this kind.
        var day = DateTime(2026, 12, 21);
        while (ChallengeRotation.forDate(day) != kind) {
          day = DateTime(day.year, day.month, day.day + 1);
        }
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TodaysChallenge(
                store: InMemoryStore(),
                date: day,
                onComplete: (_) {},
              ),
            ),
          ),
        );
        final expected = switch (kind) {
          ChallengeKind.maths => EverydayMathsChallenge,
          ChallengeKind.patterns => PatternsChallenge,
          ChallengeKind.words => WordsChallenge,
          ChallengeKind.switching => SwitchingChallenge,
        };
        expect(find.byType(expected), findsOneWidget, reason: kind.name);
      }
    });

    testWidgets('the challenge stays the same while it is open', (
      tester,
    ) async {
      var completed = 0;
      Widget host(Key key) => MaterialApp(
        home: Scaffold(
          body: KeyedSubtree(
            key: key,
            child: TodaysChallenge(
              store: InMemoryStore(),
              onComplete: (_) => completed++,
            ),
          ),
        ),
      );
      const key = ValueKey('today');
      await tester.pumpWidget(host(key));
      final state = tester.state(find.byType(TodaysChallenge));
      final child = tester.widget(
        find.descendant(
          of: find.byType(TodaysChallenge),
          matching: find.byWidgetPredicate(
            (w) =>
                w is EverydayMathsChallenge ||
                w is PatternsChallenge ||
                w is WordsChallenge ||
                w is SwitchingChallenge,
          ),
        ),
      );
      // Rebuilding, as a clock tick past midnight would, keeps the same
      // state and the same challenge.
      await tester.pumpWidget(host(key));
      expect(tester.state(find.byType(TodaysChallenge)), same(state));
      expect(find.byType(child.runtimeType), findsOneWidget);
      expect(completed, 0);
    });

    testWidgets('a different day asked for by the caller is followed', (
      tester,
    ) async {
      Widget host(ChallengeKind kind) => MaterialApp(
        home: Scaffold(
          body: TodaysChallenge(
            store: InMemoryStore(),
            kind: kind,
            onComplete: (_) {},
          ),
        ),
      );
      await tester.pumpWidget(host(ChallengeKind.words));
      expect(find.byType(WordsChallenge), findsOneWidget);
      await tester.pumpWidget(host(ChallengeKind.maths));
      expect(find.byType(EverydayMathsChallenge), findsOneWidget);
    });

    test('a switch cost at or below zero shows as no extra time', () {
      final metric = gameCatalog
          .firstWhere((g) => g.taskId == ChallengeKind.switching.taskId)
          .metric;
      expect(metric.higherIsBetter, isFalse);
      expect(metric.format(-120), 'No extra time');
      expect(metric.format(0), 'No extra time');
      expect(metric.format(250), 'about 0.3 seconds');
    });

    test('times in results are in seconds in plain words, not ms', () {
      String format(String taskId, double ms) =>
          gameCatalog.firstWhere((g) => g.taskId == taskId).metric.format(ms);
      expect(format(ReactionTimeTask.taskId, 196), 'about 0.2 seconds');
      expect(format(StroopTask.taskId, 1506), 'about 1.5 seconds');
      expect(format(StroopTask.taskId, 1000), 'about 1 second');
      for (final game in gameCatalog) {
        for (final v in [0.4, 196.0, 1506.0, 12400.0]) {
          expect(game.metric.format(v), isNot(contains('ms')));
        }
      }
    });
  });

  testWidgets('a session can stop between exercises and carry on later', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final store = InMemoryStore();
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(),
        stories: StoryRepository(),
        progress: ProgressStore(),
        store: store,
      ),
    );
    expect(find.text('Today\'s session'), findsOneWidget);
    await tapVisible(tester, 'Short session (about 12 minutes)');
    expect(find.text('1 of 3: Quick Look'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Pretend Quick Look is done: carry on from recall cards.
    SessionProgress(
      kind: SessionKind.short,
      day: SessionProgress.dayOf(DateTime.now()),
      nextIndex: 1,
    ).save(store);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(),
        stories: StoryRepository(),
        progress: ProgressStore(),
        store: store,
      ),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, 'Carry on with Recall cards (2 of 3)');
    expect(find.text('2 of 3: Recall cards'), findsOneWidget);
    // No family photos or stories yet, so there is nothing to review.
    expect(find.text('Nothing to review today.'), findsOneWidget);
    await tapVisible(tester, 'Continue');
    expect(
      find.text('That\'s 2 of 3 done. Next: Today\'s challenge.'),
      findsOneWidget,
    );
    await tapVisible(tester, 'Stop for now');
    expect(
      find.text('Carry on with Today\'s challenge (3 of 3)'),
      findsOneWidget,
    );
  });

  test('sessions use recall cards, not the multiple-choice quizzes', () {
    // docs/decisions/quizzes-and-cards.md: the quizzes stay in Exercises.
    for (final kind in SessionKind.values) {
      for (final reader in [false, true]) {
        final ids = kind.taskIdsFor(screenReader: reader);
        expect(ids, contains(RecallCardsScreen.taskId));
        expect(ids, isNot(contains(MemoryLaneGame.taskId)));
        expect(ids, isNot(contains(StoryRecallGame.taskId)));
      }
    }
    final listed = gameCatalog.where((g) => g.inExercises).map((g) => g.taskId);
    expect(
      listed,
      containsAll([MemoryLaneGame.taskId, StoryRecallGame.taskId]),
    );
  });

  testWidgets('a standard session ends with Colour Words', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final store = InMemoryStore();
    SessionProgress(
      kind: SessionKind.standard,
      day: SessionProgress.dayOf(DateTime.now()),
      nextIndex: 4,
    ).save(store);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(),
        stories: StoryRepository(),
        progress: ProgressStore(),
        store: store,
      ),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, 'Carry on with Colour Words (5 of 5)');
    expect(find.text('5 of 5: Colour Words'), findsOneWidget);
  });

  test('Progress names each challenge as part of Today\'s challenge', () {
    expect(
      {
        for (final k in ChallengeKind.values)
          k.taskId: gameById(k.taskId)!.title,
      },
      {
        'challenge_maths': 'Today\'s challenge: everyday maths',
        'challenge_patterns': 'Today\'s challenge: patterns',
        'challenge_words': 'Today\'s challenge: words',
        'challenge_switching': 'Today\'s challenge: switching',
      },
    );
  });

  test('Today\'s challenge counts as done after any challenge', () {
    final progress = ProgressStore();
    final card = gameById(TodaysChallenge.taskId)!;
    expect(playedToday(progress, card), isFalse);
    progress.add(
      TaskSession(
        taskId: ChallengeKind.words.taskId,
        domain: CognitiveDomain.executiveFunction,
        startedAt: DateTime.now(),
        trials: const [],
      ),
    );
    expect(playedToday(progress, card), isTrue);
  });

  testWidgets('finishing the last exercise ends the session and saves it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final store = InMemoryStore();
    final progress = ProgressStore();
    SessionProgress(
      kind: SessionKind.short,
      day: SessionProgress.dayOf(DateTime.now()),
      nextIndex: 2,
    ).save(store);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(),
        stories: StoryRepository(),
        progress: progress,
        store: store,
      ),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, 'Carry on with Today\'s challenge (3 of 3)');
    expect(find.text('3 of 3: Today\'s challenge'), findsOneWidget);

    // Answer whatever today's challenge asks, with the first choice.
    final finished = find.text('Done. That\'s today\'s session finished.');
    for (var i = 0; i < 80 && finished.evaluate().isEmpty; i++) {
      final buttons = find.descendant(
        of: find.byType(Scaffold).last,
        matching: find.byWidgetPredicate(
          (w) => w is ButtonStyleButton && w.onPressed != null,
        ),
      );
      if (buttons.evaluate().isNotEmpty) {
        await tester.ensureVisible(buttons.first);
        await tester.pump();
        await tester.tap(buttons.first, warnIfMissed: false);
      }
      await tester.pump(const Duration(milliseconds: 700));
    }
    await tester.pumpAndSettle();
    expect(finished, findsOneWidget);
    expect(progress.sessions, hasLength(1));
    expect(progress.sessions.single.taskId, startsWith('challenge_'));
    expect(SessionProgress.unfinishedToday(store), isNull);

    await tapVisible(tester, 'Back to Today');
    expect(find.textContaining('Carry on'), findsNothing);
    // Today says the session is done, and no longer pushes another.
    expect(find.textContaining('Today\'s session is done.'), findsOneWidget);
    expect(SessionProgress.finishedToday(store), SessionKind.short);
    expect(
      find.widgetWithText(FilledButton, 'Short session (about 12 minutes)'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  group('practised today without a session', () {
    Future<ProgressStore> pumpToday(
      WidgetTester tester,
      List<DateTime> practisedOn,
    ) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final progress = ProgressStore(
        initial: [
          for (final at in practisedOn)
            TaskSession(
              taskId: 'recall_cards',
              domain: CognitiveDomain.episodicMemory,
              startedAt: at,
              trials: const [Trial(correct: true)],
            ),
        ],
      );
      await tester.pumpWidget(
        KinfoldApp(
          profile: Profile(name: 'Ngozi'),
          memories: MemoryRepository(),
          stories: StoryRepository(),
          progress: progress,
          store: InMemoryStore(),
        ),
      );
      await tester.pumpAndSettle();
      return progress;
    }

    testWidgets('recall cards alone: the session card agrees the day counts', (
      tester,
    ) async {
      await pumpToday(tester, [DateTime.now()]);
      expect(
        find.textContaining('Days practised this week: 1'),
        findsOneWidget,
      );
      expect(find.text(SessionCard.practisedText), findsOneWidget);
      expect(find.textContaining('Speed first, then recall'), findsNothing);
      // A session is still there for anyone who wants more.
      expect(find.text('Short session (about 12 minutes)'), findsOneWidget);
    });

    testWidgets('nothing today: the usual invitation', (tester) async {
      final now = DateTime.now();
      await pumpToday(tester, [DateTime(now.year, now.month, now.day - 1, 9)]);
      expect(find.text(SessionCard.practisedText), findsNothing);
      expect(
        find.text(
          'Speed first, then recall, then a challenge. You can stop '
          'between exercises.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('updates as soon as an exercise is saved', (tester) async {
      final progress = await pumpToday(tester, const []);
      expect(find.text(SessionCard.practisedText), findsNothing);
      progress.add(
        TaskSession(
          taskId: 'recall_cards',
          domain: CognitiveDomain.episodicMemory,
          startedAt: DateTime.now(),
          trials: const [Trial(correct: false)],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(SessionCard.practisedText), findsOneWidget);
    });
  });

  test('a session finished on another day is not today\'s', () {
    final store = InMemoryStore();
    SessionProgress(
      kind: SessionKind.standard,
      day: DateTime(2026, 3, 1),
      nextIndex: SessionKind.standard.taskIds.length,
    ).save(store);
    expect(
      SessionProgress.finishedToday(store, now: DateTime(2026, 3, 1, 20)),
      SessionKind.standard,
    );
    expect(
      SessionProgress.finishedToday(store, now: DateTime(2026, 3, 2, 8)),
      isNull,
    );
    store.write(SessionProgress.storageKey, 'not json');
    expect(SessionProgress.finishedToday(store), isNull);
  });

  group('With a screen reader', () {
    void readerOn(WidgetTester tester) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }

    const visual = ['speed', 'reaction_time', 'stroop'];

    test('sessions leave out the exercises that need sight', () {
      expect(visualOnlyTaskIds, {
        QuickLookGame.taskId,
        ReactionTimeTask.taskId,
        StroopTask.taskId,
      });
      for (final kind in SessionKind.values) {
        final ids = kind.taskIdsFor(screenReader: true);
        expect(ids, isNotEmpty);
        for (final id in ids) {
          expect(visualOnlyTaskIds, isNot(contains(id)), reason: id);
        }
        expect(kind.taskIdsFor(screenReader: false), kind.taskIds);
      }
      expect(SessionKind.short.taskIdsFor(screenReader: true), [
        RecallCardsScreen.taskId,
        TodaysChallenge.taskId,
      ]);
    });

    test('a session planned for a screen reader keeps its own order', () {
      final store = InMemoryStore();
      final now = DateTime(2026, 12, 24, 15);
      SessionProgress(
        kind: SessionKind.short,
        day: SessionProgress.dayOf(now),
        nextIndex: 1,
        screenReader: true,
      ).save(store);
      final back = SessionProgress.unfinishedToday(
        store,
        now: now,
        screenReader: true,
      )!;
      expect(back.screenReader, isTrue);
      expect(back.taskIds[back.nextIndex], TodaysChallenge.taskId);

      // A session started without a screen reader may have Quick Look or
      // Colour Words still to come: a new one is offered instead.
      SessionProgress(
        kind: SessionKind.standard,
        day: SessionProgress.dayOf(now),
        nextIndex: 2,
      ).save(store);
      expect(
        SessionProgress.unfinishedToday(store, now: now, screenReader: true),
        isNull,
      );
      expect(SessionProgress.unfinishedToday(store, now: now), isNotNull);
    });

    testWidgets('Today and Exercises hide the exercises that need sight', (
      tester,
    ) async {
      readerOn(tester);
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KinfoldApp(
          profile: Profile(name: 'Ngozi'),
          memories: MemoryRepository(),
          stories: StoryRepository(),
          progress: ProgressStore(),
          store: InMemoryStore(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Recall first, then a challenge. You can stop between exercises.',
        ),
        findsOneWidget,
      );
      for (final id in visual) {
        expect(
          find.text(gameById(id)!.title, skipOffstage: false),
          findsNothing,
          reason: id,
        );
      }

      await tester.tap(find.text('Exercises'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(visualOnlyNote),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text(visualOnlyNote), findsOneWidget);
      for (final id in visual) {
        expect(
          find.text(gameById(id)!.title, skipOffstage: false),
          findsNothing,
          reason: id,
        );
      }
    });

    testWidgets('a session starts with recall cards', (tester) async {
      readerOn(tester);
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final store = InMemoryStore();
      await tester.pumpWidget(
        KinfoldApp(
          profile: Profile(name: 'Ngozi'),
          memories: MemoryRepository(),
          stories: StoryRepository(),
          progress: ProgressStore(),
          store: store,
        ),
      );
      await tester.pumpAndSettle();
      // Without the quizzes and sight-only exercises, the standard session
      // would be the short one again, so only one is offered.
      expect(
        find.text('Standard session (about 30 minutes)', skipOffstage: false),
        findsNothing,
      );
      await tapVisible(tester, 'Short session (about 12 minutes)');
      expect(find.text('1 of 2: Recall cards'), findsOneWidget);
      await tapVisible(tester, 'Continue');
      expect(
        find.text('That\'s 1 of 2 done. Next: Today\'s challenge.'),
        findsOneWidget,
      );
      await tapVisible(tester, 'Stop for now');
      expect(
        find.text('Carry on with Today\'s challenge (2 of 2)'),
        findsOneWidget,
      );
    });
  });
}

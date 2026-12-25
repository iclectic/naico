import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:kinfold/features/games/game_catalog.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';
import 'package:material_ui/material_ui.dart';

FamilyMemory _memory(
  String id, {
  String name = 'Amara',
  bool resting = false,
  bool photo = true,
}) => FamilyMemory(
  id: id,
  personName: name,
  relationship: 'your granddaughter',
  place: 'Brighton beach',
  year: 2019,
  caption: 'A sandcastle.',
  addedBy: 'Tunde',
  resting: resting,
  imagePath: photo ? 'photo_$id.jpg' : null,
);

Story _story(String id) => Story(
  id: id,
  toldAt: DateTime(2026, 6, 1),
  title: 'Lunch with Grace',
  text: 'We had soup and talked about the garden.',
  who: 'Grace',
  where: 'the café',
);

final _today = DateTime(2026, 6, 10, 10);

void main() {
  test('memories without a photo get no who or where cards', () {
    final ids = RecallStore.cardIdsFor([
      _memory('m1', photo: false),
      _memory('m2'),
    ], const []);
    expect(ids.where((id) => id.contains('m1')), isEmpty);
    expect(ids.where((id) => id.contains('m2')), hasLength(2));
  });

  test('a story card already started is kept if the clock goes back', () {
    final story = _story('s1');
    final recall = RecallStore();
    final nextDay = DateTime(2026, 6, 2, 9);
    recall.sync(const [], [story], now: nextDay);
    final id = recall.cards.single.cardId;
    recall.rate(id, RecallRating.gotIt, nextDay);
    // The phone's date is corrected back to the day the story was told.
    recall.sync(const [], [story], now: DateTime(2026, 6, 1, 22));
    expect(recall.cards.single.cardId, id);
    expect(recall.cards.single.isNew, isFalse);
    // A skipped story's card still goes.
    recall.sync(const [], [story.withSkipped(true)], now: DateTime(2026, 6, 3));
    expect(recall.cards, isEmpty);
  });

  test('a story has a card from the day after it was told', () {
    final story = _story('s1');
    final ids = RecallStore.cardIdsFor(const [], [
      story,
    ], now: DateTime(2026, 6, 1, 21));
    expect(ids, isEmpty);
    expect(
      RecallStore.cardIdsFor(const [], [story], now: DateTime(2026, 6, 2, 8)),
      hasLength(1),
    );
  });

  group('FamilyMemory.resting', () {
    test('defaults to false and reads older saves without it', () {
      final json = _memory('m1').toJson()..remove('resting');
      expect(FamilyMemory.fromJson(json).resting, isFalse);
    });

    test('round-trips and copies', () {
      final resting = _memory('m1').withResting(true);
      expect(FamilyMemory.fromJson(resting.toJson()).resting, isTrue);
      expect(resting.withResting(false).resting, isFalse);
      expect(resting.personName, 'Amara');
    });

    test('setResting saves the change', () async {
      final store = InMemoryStore();
      final repo = MemoryRepository(store: store, initial: [_memory('m1')]);
      repo.setResting('m1', resting: true);
      await repo.saved;
      expect(MemoryRepository(store: store).memories.single.resting, isTrue);
    });
  });

  group('RecallCardRef', () {
    test('parses and rebuilds ids', () {
      final ref = RecallCardRef.parse('memory:m:1:where')!;
      expect(ref.fromStory, isFalse);
      expect(ref.sourceId, 'm:1');
      expect(ref.kind, RecallCardKind.where);
      expect(ref.cardId, 'memory:m:1:where');
      expect(RecallCardRef.parse('story:s1:what')!.fromStory, isTrue);
    });

    test('rejects ids it does not understand', () {
      for (final id in [
        '',
        'memory',
        'memory:m1',
        'photo:m1:who',
        'memory:m1:why',
      ]) {
        expect(RecallCardRef.parse(id), isNull, reason: id);
      }
    });
  });

  group('RecallStore', () {
    test('makes who and where cards per photo and one per story', () {
      final recall = RecallStore();
      recall.sync([_memory('m1'), _memory('m2')], [_story('s1')]);
      expect(recall.cards.map((c) => c.cardId), [
        'memory:m1:who',
        'memory:m2:who',
        'story:s1:what',
        'memory:m1:where',
        'memory:m2:where',
      ]);
      expect(recall.cards.every((c) => c.isNew), isTrue);
    });

    test('skips resting photos', () {
      final recall = RecallStore();
      recall.sync([_memory('m1', resting: true), _memory('m2')], const []);
      expect(recall.cards.map((c) => c.cardId), [
        'memory:m2:who',
        'memory:m2:where',
      ]);
    });

    test('removes cards for deleted memories, keeps progress on others', () {
      final recall = RecallStore();
      recall.sync([_memory('m1'), _memory('m2')], const []);
      recall.rate('memory:m2:who', RecallRating.gotIt, _today);
      recall.sync([_memory('m2')], const []);
      expect(recall.cards.map((c) => c.cardId), [
        'memory:m2:who',
        'memory:m2:where',
      ]);
      expect(recall.cards.first.step, 0);
    });

    test('sync does not save when nothing changed', () async {
      final recall = RecallStore();
      recall.sync([_memory('m1')], const []);
      var notified = 0;
      recall.addListener(() => notified++);
      recall.sync([_memory('m1')], const []);
      expect(notified, 0);
    });

    test('saves under recall.v1 and loads again', () async {
      final store = InMemoryStore();
      final recall = RecallStore(store: store);
      recall.sync([_memory('m1')], const []);
      recall.rate('memory:m1:who', RecallRating.partly, _today);
      await recall.saved;
      expect(store.read('recall.v1'), isNotNull);
      final saved = jsonDecode(store.read('recall.v1')!) as List<Object?>;
      expect(saved, hasLength(2));
      final loaded = RecallStore(store: store);
      expect(loaded.cards.first.lastRating, RecallRating.partly);
      expect(loaded.cards.first.dueDate, DateTime(2026, 6, 11));
    });

    test('today gives at most five new cards', () {
      final recall = RecallStore();
      recall.sync([for (var i = 0; i < 6; i++) _memory('m$i')], const []);
      expect(recall.cards, hasLength(12));
      expect(recall.today(_today), hasLength(5));
    });

    test('one new-card place a day is kept for a photo of the day', () {
      final recall = RecallStore();
      final photos = [
        for (var i = 1; i <= 2; i++)
          DailyPhoto(
            id: 'p$i',
            takenOn: DateTime(2026, 6, i),
            imagePath: 'photo_p$i.jpg',
            note: 'A robin',
          ),
      ];
      // Twenty family photos added first fill many days of new cards.
      recall.sync(
        [for (var i = 0; i < 20; i++) _memory('m$i')],
        const [],
        dailyPhotos: photos,
        now: _today,
      );
      List<String> ids(DateTime now) => [
        for (final c in recall.today(now)) c.cardId,
      ];
      final first = ids(_today);
      expect(first, hasLength(5));
      expect(first.first, 'daily:p1:what');
      expect(first.where((id) => id.startsWith('daily:')), hasLength(1));
      expect(first.skip(1), everyElement(startsWith('memory:')));

      // Seeing it uses up the kept place for today: the next photo of the
      // day waits until tomorrow.
      recall.rate('daily:p1:what', RecallRating.gotIt, _today);
      final later = ids(_today);
      expect(later, hasLength(4));
      expect(later, isNot(contains('daily:p2:what')));
      final tomorrow = ids(_today.add(const Duration(days: 1)));
      expect(tomorrow, contains('daily:p2:what'));
    });

    test('removeMemory drops only that photo\'s cards', () {
      final recall = RecallStore();
      recall.sync([_memory('m1'), _memory('m2')], [_story('m1')]);
      recall.removeMemory('m1');
      expect(recall.cards.map((c) => c.cardId), [
        'memory:m2:who',
        'story:m1:what',
        'memory:m2:where',
      ]);
    });
  });

  group('RecallCardsScreen', () {
    late MemoryRepository memories;
    late StoryRepository stories;
    late ProgressStore progress;
    late RecallStore recall;
    late InMemoryStore store;

    setUp(() {
      store = InMemoryStore();
      memories = MemoryRepository(store: store, initial: [_memory('m1')]);
      stories = StoryRepository(initial: [_story('s1')]);
      progress = ProgressStore();
      recall = RecallStore(store: store);
    });

    Future<void> pump(WidgetTester tester, Widget child) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          memories: memories,
          progress: progress,
          stories: stories,
          profile: Profile(name: 'Ada'),
          recall: recall,
          child: MaterialApp(home: Scaffold(body: child)),
        ),
      );
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      final finder = find.text(text);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('asks first, then shows the answer, then the next card', (
      tester,
    ) async {
      await pump(tester, RecallCardsScreen(clock: () => _today));

      expect(find.text('Card 1 of 3'), findsOneWidget);
      expect(find.text('Who is this?'), findsOneWidget);
      expect(find.text('Amara, your granddaughter'), findsNothing);
      expect(find.text('I remembered'), findsNothing);

      await tapText(tester, 'Show me');
      expect(find.text('Amara, your granddaughter'), findsOneWidget);
      expect(find.text('Show me'), findsNothing);

      await tapText(tester, 'I remembered');
      expect(find.text('Card 2 of 3'), findsOneWidget);
      expect(find.text('What happened?'), findsOneWidget);
      expect(find.text('Lunch with Grace'), findsOneWidget);
      // Stories have no photo to rest.
      expect(find.text('Stop asking about this photo'), findsNothing);

      await tapText(tester, 'Show me');
      expect(
        find.text('We had soup and talked about the garden.'),
        findsOneWidget,
      );
      await tapText(tester, 'I partly remembered');

      expect(find.text('Where was this taken?'), findsOneWidget);
      await tapText(tester, 'Show me');
      expect(find.text('Brighton beach, 2019'), findsOneWidget);
      await tapText(tester, 'I did not remember');

      expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);

      // Ratings are saved to the schedule.
      final byId = {for (final c in recall.cards) c.cardId: c};
      expect(byId['memory:m1:who']!.lastRating, RecallRating.gotIt);
      expect(byId['story:s1:what']!.lastRating, RecallRating.partly);
      expect(byId['memory:m1:where']!.lastRating, RecallRating.notThisTime);
      expect(
        byId.values.every((c) => c.dueDate == DateTime(2026, 6, 11)),
        isTrue,
      );

      // The session counts towards the weekly goal.
      final session = progress.sessions.single;
      expect(session.taskId, RecallCardsScreen.taskId);
      expect(session.domain, CognitiveDomain.episodicMemory);
      expect(session.trials.map((t) => t.correct), [true, false, false]);
      expect(session.trials.map((t) => t.condition), [
        'gotIt',
        'partly',
        'notThisTime',
      ]);
      expect(progress.daysPlayedThisWeek(now: _today), 1);
    });

    testWidgets('nothing due shows a calm message and saves no session', (
      tester,
    ) async {
      await pump(tester, RecallCardsScreen(clock: () => _today));
      await tapText(tester, 'Show me');
      await tapText(tester, 'I remembered');
      await tapText(tester, 'Show me');
      await tapText(tester, 'I remembered');
      await tapText(tester, 'Show me');
      await tapText(tester, 'I remembered');
      expect(progress.sessions, hasLength(1));

      // Same day again: all three are due tomorrow.
      await pump(tester, const SizedBox());
      await pump(tester, RecallCardsScreen(clock: () => _today));
      expect(find.text('Nothing to review today.'), findsOneWidget);
      expect(progress.sessions, hasLength(1));

      // Tomorrow they are back.
      await pump(tester, const SizedBox());
      await pump(
        tester,
        RecallCardsScreen(clock: () => DateTime(2026, 6, 11, 8)),
      );
      expect(find.text('Card 1 of 3'), findsOneWidget);
    });

    testWidgets('shows at most five new cards a day', (tester) async {
      memories = MemoryRepository(
        initial: [for (var i = 0; i < 4; i++) _memory('m$i', name: 'P$i')],
      );
      await pump(tester, RecallCardsScreen(clock: () => _today));
      expect(find.text('Card 1 of 5'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        await tapText(tester, 'Show me');
        await tapText(tester, 'I remembered');
      }
      expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);

      // A second visit the same day brings no more new cards.
      await pump(tester, const SizedBox());
      await pump(tester, RecallCardsScreen(clock: () => _today));
      expect(find.text('Nothing to review today.'), findsOneWidget);
    });

    testWidgets(
      'Stop asking about this photo removes its cards at once and is saved',
      (tester) async {
        await pump(tester, RecallCardsScreen(clock: () => _today));
        expect(find.text('Who is this?'), findsOneWidget);
        // The way back is named before the button is tapped.
        expect(
          find.text(
            'You can undo this in Family photos and stories, under Exercises.',
          ),
          findsOneWidget,
        );

        await tapText(tester, 'Stop asking about this photo');
        expect(
          find.textContaining('Kinfold will not ask about this photo again'),
          findsOneWidget,
        );
        // The where card for the same photo is gone too.
        expect(find.text('Card 1 of 1'), findsOneWidget);
        expect(find.text('What happened?'), findsOneWidget);
        expect(find.text('Stop asking about this photo'), findsNothing);

        expect(memories.memories.single.resting, isTrue);
        expect(recall.cards.map((c) => c.cardId), ['story:s1:what']);
        await memories.saved;
        await recall.saved;
        expect(MemoryRepository(store: store).memories.single.resting, isTrue);
        expect(RecallStore(store: store).cards.map((c) => c.cardId), [
          'story:s1:what',
        ]);
      },
    );

    testWidgets('resting the last photo ends the session calmly', (
      tester,
    ) async {
      stories = StoryRepository();
      await pump(tester, RecallCardsScreen(clock: () => _today));
      await tapText(tester, 'Stop asking about this photo');
      expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);
      expect(progress.sessions, isEmpty);
    });

    testWidgets('a resting photo can be used again from the Family tab', (
      tester,
    ) async {
      memories = MemoryRepository(
        store: store,
        initial: [
          _memory('m1', resting: true),
          _memory('m2', name: 'Grace'),
        ],
      );
      await pump(tester, const FamilyScreen());
      await tester.scrollUntilVisible(
        find.text('Kinfold does not ask about this photo'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(
        find.text('Kinfold does not ask about this photo'),
        findsOneWidget,
      );
      await tapText(tester, 'Start asking again');

      expect(find.text('Kinfold does not ask about this photo'), findsNothing);
      expect(memories.memories.first.resting, isFalse);
      expect(
        recall.cards.map((c) => c.cardId),
        containsAll(['memory:m1:who', 'memory:m1:where']),
      );
      await memories.saved;
      expect(MemoryRepository(store: store).memories.first.resting, isFalse);
    });

    testWidgets(
      'Stop asking about this story removes its card but keeps the story',
      (tester) async {
        stories = StoryRepository(store: store, initial: [_story('s1')]);
        memories = MemoryRepository(store: store);
        await pump(tester, RecallCardsScreen(clock: () => _today));
        expect(find.text('What happened?'), findsOneWidget);
        // Only the story's own button is offered, with its way back.
        expect(find.text('Stop asking about this photo'), findsNothing);
        expect(
          find.textContaining('You can undo this in Your stories'),
          findsOneWidget,
        );

        await tapText(tester, 'Stop asking about this story');
        expect(
          find.textContaining('This story will not come up in recall cards'),
          findsOneWidget,
        );
        expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);
        expect(stories.stories.single.skipped, isTrue);
        expect(recall.cards, isEmpty);
        expect(progress.sessions, isEmpty);

        // Saved, and not brought back by a later visit.
        await stories.saved;
        expect(StoryRepository(store: store).stories.single.skipped, isTrue);
        await pump(tester, const SizedBox());
        await pump(
          tester,
          RecallCardsScreen(clock: () => DateTime(2026, 6, 12, 9)),
        );
        expect(find.text('Nothing to review today.'), findsOneWidget);
      },
    );

    testWidgets('a skipped story can be used in recall cards again', (
      tester,
    ) async {
      memories = MemoryRepository(store: store);
      stories = StoryRepository(
        store: store,
        initial: [_story('s1').withSkipped(true)],
      );
      await pump(tester, const FamilyScreen());
      await tapText(tester, 'Your stories');

      // The skipped story is still there to read, in full.
      expect(find.text('Lunch with Grace'), findsOneWidget);
      expect(
        find.text('We had soup and talked about the garden.'),
        findsOneWidget,
      );
      expect(find.text('Told on Monday 1 June'), findsOneWidget);
      expect(find.text('Not in recall cards'), findsOneWidget);
      expect(recall.cards, isEmpty);

      await tapText(tester, 'Use in recall cards again');
      expect(stories.stories.single.skipped, isFalse);
      expect(recall.cards.map((c) => c.cardId), ['story:s1:what']);
      expect(find.text('Not in recall cards'), findsNothing);
      expect(find.text('Use in recall cards again'), findsNothing);
      expect(find.text('Lunch with Grace'), findsOneWidget);
      await stories.saved;
      expect(StoryRepository(store: store).stories.single.skipped, isFalse);
    });

    testWidgets('Your stories shows a calm message when there are none', (
      tester,
    ) async {
      stories = StoryRepository();
      await pump(tester, const FamilyScreen());
      await tapText(tester, 'Your stories');
      expect(find.text('No stories yet'), findsOneWidget);
    });

    test('Story.skipped defaults to false and round-trips', () {
      final json = _story('s1').toJson()..remove('skipped');
      expect(Story.fromJson(json).skipped, isFalse);
      final skipped = _story('s1').withSkipped(true);
      expect(Story.fromJson(skipped.toJson()).skipped, isTrue);
      expect(skipped.title, 'Lunch with Grace');
    });

    testWidgets('Show me announces the answer and moves focus to it', (
      tester,
    ) async {
      await pump(tester, RecallCardsScreen(clock: () => _today));
      tester.takeAnnouncements();
      await tapText(tester, 'Show me');

      final said = tester.takeAnnouncements();
      expect(said, hasLength(1));
      expect(
        said.single.message,
        'The answer: Amara, your granddaughter. A sandcastle.',
      );
      // Focus is on the answer, not on the Show me button that has gone.
      expect(
        tester.binding.focusManager.primaryFocus?.debugLabel,
        'Recall answer',
      );
    });

    testWidgets('leaving part-way saves the cards rated so far, once', (
      tester,
    ) async {
      await pump(tester, RecallCardsScreen(clock: () => _today));
      await tapText(tester, 'Show me');
      await tapText(tester, 'I remembered');
      expect(progress.sessions, isEmpty);

      // Leave after one of three cards.
      await pump(tester, const SizedBox());
      await tester.pump();
      final session = progress.sessions.single;
      expect(session.taskId, RecallCardsScreen.taskId);
      expect(session.trials, hasLength(1));
      expect(progress.daysPlayedThisWeek(now: _today), 1);

      // Nothing more is saved afterwards.
      await tester.pump();
      expect(progress.sessions, hasLength(1));
    });

    testWidgets('leaving before rating any card saves nothing', (tester) async {
      await pump(tester, RecallCardsScreen(clock: () => _today));
      await tapText(tester, 'Show me');
      await pump(tester, const SizedBox());
      await tester.pump();
      expect(progress.sessions, isEmpty);
    });

    testWidgets('finishing then leaving saves one session', (tester) async {
      stories = StoryRepository();
      await pump(tester, RecallCardsScreen(clock: () => _today));
      for (var i = 0; i < 2; i++) {
        await tapText(tester, 'Show me');
        await tapText(tester, 'I partly remembered');
      }
      expect(progress.sessions, hasLength(1));
      await pump(tester, const SizedBox());
      await tester.pump();
      expect(progress.sessions, hasLength(1));
      expect(progress.sessions.single.trials, hasLength(2));
    });

    testWidgets('buttons are large enough to tap', (tester) async {
      await pump(tester, RecallCardsScreen(clock: () => _today));
      for (final label in ['Show me', 'Stop asking about this photo']) {
        final size = tester.getSize(
          find.ancestor(
            of: find.text(label),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        );
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
      }
      await tapText(tester, 'Show me');
      for (final label in [
        'I remembered',
        'I partly remembered',
        'I did not remember',
      ]) {
        final size = tester.getSize(
          find.ancestor(
            of: find.text(label),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        );
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
      }
    });
  });

  test('Recall cards is in the catalogue alongside the other games', () {
    final ids = gameCatalog.map((g) => g.taskId).toList();
    expect(ids, contains(RecallCardsScreen.taskId));
    expect(ids, contains('memory_lane'));
    expect(
      gameCatalog.firstWhere((g) => g.taskId == 'recall_cards').title,
      'Recall cards',
    );
  });
}

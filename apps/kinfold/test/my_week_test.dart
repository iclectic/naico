import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/content/habit_suggestions.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/my_week/my_week_screen.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:material_ui/material_ui.dart';

// Thursday 24 December 2026; the week started on Monday 21 December.
final now = DateTime(2026, 12, 24, 20);
final monday = DateTime(2026, 12, 21);

void main() {
  group('HabitStore', () {
    test('plans this week and keeps progress on actions that stay', () {
      final habits = HabitStore()
        ..plan(['move.walk', 'learn.read', 'connect.call'], now: now)
        ..markDone('move.walk', now: now);
      habits.plan(['move.walk', 'eat.fish', 'connect.call'], now: now);
      final week = habits.thisWeek(now: now);
      expect(week.map((h) => h.habitId), [
        'move.walk',
        'eat.fish',
        'connect.call',
      ]);
      expect(week.first.timesDone, 1);
    });

    test('done counts up to the weekly target and undo counts down', () {
      final habits = HabitStore()..plan(['connect.call'], now: now);
      for (var i = 0; i < 4; i++) {
        habits.markDone('connect.call', now: now);
      }
      final h = habits.thisWeek(now: now).single;
      expect(h.timesDone, h.target);
      expect(h.done, isTrue);
      habits.undo('connect.call', now: now);
      expect(habits.thisWeek(now: now).single.done, isFalse);
    });

    test('weeks are separate, and last week is kept', () {
      final habits = HabitStore()..plan(['move.walk'], now: now);
      final nextWeek = DateTime(2026, 12, 28, 9);
      expect(habits.thisWeek(now: nextWeek), isEmpty);
      expect(habits.lastWeek(now: nextWeek).single.habitId, 'move.walk');
      expect(HabitStore.weekStartOf(now), monday);
    });

    test('survives a restart; unknown actions are ignored', () async {
      final store = InMemoryStore();
      final habits = HabitStore(store: store)
        ..plan(['move.walk', 'check.eyes'], now: now)
        ..markDone('move.walk', now: now);
      await habits.saved;
      final reloaded = HabitStore(store: store);
      expect(reloaded.thisWeek(now: now).first.timesDone, 1);
      final odd = HabitStore(
        initial: [PlannedHabit(weekStart: monday, habitId: 'gone')],
      );
      expect(odd.thisWeek(now: now), isEmpty);
    });

    test('every suggestion has a unique id and a sensible target', () {
      final ids = habitSuggestions.map((h) => h.id).toSet();
      expect(ids, hasLength(habitSuggestions.length));
      for (final c in HabitCategory.values) {
        expect(habitSuggestions.where((h) => h.category == c), isNotEmpty);
      }
      for (final h in habitSuggestions) {
        expect(h.timesPerWeek, inInclusiveRange(1, 7));
      }
    });
  });

  Future<void> pump(
    WidgetTester tester, {
    HabitStore? habits,
    KeyValueStore? store,
    Profile? profile,
    MemoryRepository? memories,
  }) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KinfoldApp(
        profile: profile ?? Profile(name: 'Ngozi'),
        memories: memories ?? MemoryRepository(initial: demoMemories),
        stories: StoryRepository(),
        progress: ProgressStore(),
        habits: habits,
        store: store,
      ),
    );
    await tester.tap(find.widgetWithText(NavigationDestination, 'My week'));
    await tester.pumpAndSettle();
  }

  Finder scrollable() => find
      .descendant(
        of: find.byType(MyWeekScreen),
        matching: find.byType(Scrollable),
      )
      .first;

  testWidgets('choosing three actions starts the week', (tester) async {
    final habits = HabitStore();
    await pump(tester, habits: habits);
    expect(find.text('Choose 3 to 5 things to do this week.'), findsOneWidget);
    for (final id in ['move.walk', 'learn.read', 'connect.call']) {
      final text = find.text(habitById(id)!.text);
      await tester.scrollUntilVisible(text, 200, scrollable: scrollable());
      await tester.ensureVisible(text);
      await tester.pumpAndSettle();
      await tester.tap(text);
      await tester.pump();
    }
    final save = find.text('Save my week');
    await tester.scrollUntilVisible(save, 300, scrollable: scrollable());
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(habits.thisWeek(), hasLength(3));
    expect(find.text('Habits done this week: 0 of 3.'), findsOneWidget);
    await tester.tap(find.text('I did this').first);
    await tester.pumpAndSettle();
    expect(habits.thisWeek().first.timesDone, 1);
    expect(find.text('1 of 3 times.'), findsOneWidget);
  });

  testWidgets('on a small phone at 200% text, the list still has room', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(),
        stories: StoryRepository(),
        progress: ProgressStore(),
        settings: AppSettings(textScale: 2),
      ),
    );
    await tester.tap(find.widgetWithText(NavigationDestination, 'My week'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // A habit can be seen and ticked, and the count and Save follow it.
    final first = find.text(habitSuggestions.first.text);
    await tester.scrollUntilVisible(first, 200, scrollable: scrollable());
    await tester.ensureVisible(first);
    await tester.pumpAndSettle();
    await tester.tap(first);
    await tester.pump();
    final count = find.text('Chosen: 1 of 3 to 5.');
    await tester.scrollUntilVisible(count, 300, scrollable: scrollable());
    expect(count, findsOneWidget);
  });

  testWidgets('Save too early says what is needed', (tester) async {
    final habits = HabitStore();
    await pump(tester, habits: habits);
    final save = find.text('Save my week');
    await tester.scrollUntilVisible(save, 300, scrollable: scrollable());
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pump();
    expect(find.text('Please choose at least 3 things first.'), findsOneWidget);
    expect(habits.thisWeek(), isEmpty);
    // Said beside the button, not in a message that covers it: Save and
    // the count can still be seen and tapped straight away.
    await tester.pump(const Duration(milliseconds: 500));
    expect(save.hitTestable(), findsOneWidget);
    expect(find.text('Chosen: 0 of 3 to 5.').hitTestable(), findsOneWidget);
    // Announced by itself when it appears.
    expect(
      tester
          .getSemantics(find.text('Please choose at least 3 things first.'))
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
  });

  testWidgets('no more than five can be chosen', (tester) async {
    await pump(tester);
    for (final s in habitSuggestions.take(6)) {
      final text = find.text(s.text);
      await tester.scrollUntilVisible(text, 200, scrollable: scrollable());
      await tester.ensureVisible(text);
      await tester.pumpAndSettle();
      await tester.tap(text);
      await tester.pump();
    }
    final summary = find.text('You have chosen 5, the most for one week.');
    await tester.scrollUntilVisible(summary, 300, scrollable: scrollable());
    expect(summary, findsOneWidget);
  });

  testWidgets('last week\'s plan can be reused', (tester) async {
    final start = HabitStore.weekStartOf(DateTime.now());
    final habits = HabitStore(
      initial: [
        for (final id in ['move.walk', 'learn.read', 'eat.fish'])
          PlannedHabit(
            weekStart: DateTime(start.year, start.month, start.day - 7),
            habitId: id,
            timesDone: 1,
          ),
      ],
    );
    await pump(tester, habits: habits);
    await tester.tap(find.text('Use last week\'s plan'));
    await tester.pumpAndSettle();
    expect(habits.thisWeek().map((h) => h.timesDone), [0, 0, 0]);
    expect(find.text('Habits done this week: 0 of 3.'), findsOneWidget);
  });

  testWidgets('Delete everything clears all data and returns to welcome', (
    tester,
  ) async {
    final store = InMemoryStore();
    final profile = Profile(store: store)..setName('Ngozi');
    final memories = MemoryRepository(store: store)..addAll(demoMemories);
    final habits = HabitStore(store: store)..plan(['move.walk']);
    await pump(
      tester,
      habits: habits,
      store: store,
      profile: profile,
      memories: memories,
    );
    await tester.tap(find.widgetWithText(NavigationDestination, 'Today'));
    await tester.pumpAndSettle();
    final link = find.text('Your data');
    await tester.scrollUntilVisible(
      link,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byIcon(Icons.delete_forever_rounded),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byIcon(Icons.delete_forever_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_forever_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Delete everything?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(OutlinedButton, 'Delete everything'),
      ),
    );
    await tester.pumpAndSettle();

    expect(memories.memories, isEmpty);
    expect(habits.items, isEmpty);
    expect(profile.name, isNull);
    expect(store.read('profile.name'), isNull);
    expect(store.read('memories.v1'), isNull);
    expect(find.text('Your data'), findsNothing);
    // Welcome says what happened, rather than appearing without a word.
    expect(find.text('Everything has been deleted.'), findsOneWidget);
    expect(find.text('Let\'s begin'), findsOneWidget);
  });

  testWidgets('Keep my data cancels', (tester) async {
    final memories = MemoryRepository(initial: demoMemories);
    await pump(tester, memories: memories);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Today'));
    await tester.pumpAndSettle();
    final link = find.text('Your data');
    await tester.scrollUntilVisible(
      link,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byIcon(Icons.delete_forever_rounded),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byIcon(Icons.delete_forever_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_forever_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep my data'));
    await tester.pumpAndSettle();
    expect(memories.memories, hasLength(demoMemories.length));
  });

  testWidgets('export lists everything except photo contents', (tester) async {
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(
          initial: [
            FamilyMemory.fromJson({
              ...demoMemories.first.toJson(),
              'imagePath': 'data:image/png;base64,AAAA',
            }),
          ],
        ),
        stories: StoryRepository(initial: demoStories()),
        progress: ProgressStore(),
        habits: HabitStore()..plan(['move.walk']),
      ),
    );
    final scope = AppScope.of(tester.element(find.byType(HomeShell)));
    final json = YourDataScreen.exportJson(scope);
    expect(json, contains('"name": "Ngozi"'));
    expect(json, contains('move.walk'));
    expect(json, contains(demoStories().first.title));
    expect(json, isNot(contains('base64')));
    expect(json, contains('"challenge_maths": 1'));
    expect(json, contains('"reduceMotion"'));
    // Every part is explained on the page people are pointed to.
    final guide = File('../../docs/your-data-format.md').readAsStringSync();
    final parts = (jsonDecode(json) as Map<String, Object?>).keys;
    for (final part in parts) {
      expect(guide, contains('`$part`'), reason: part);
    }
  });

  test(
    'Delete everything removes photos, cards, sessions and all keys',
    () async {
      final store = InMemoryStore({
        'speed.staircase.v1': '{}',
        'memories.v1.unreadable': '[oops',
      });
      final photos = _FakePhotos();
      final scope = AppScope(
        memories: MemoryRepository(store: store)
          ..add(
            FamilyMemory.fromJson({
              ...demoMemories.first.toJson(),
              'imagePath': 'photo_1.jpg',
            }),
          ),
        progress: ProgressStore(store: store),
        stories: StoryRepository(store: store, initial: demoStories()),
        profile: Profile(store: store)..setName('Ngozi'),
        habits: HabitStore(store: store)..plan(['move.walk']),
        store: store,
        recall: RecallStore(store: store)..sync(demoMemories, demoStories()),
        child: const SizedBox(),
      );
      await YourDataScreen.deleteEverything(scope, photos: photos);
      expect(photos.deleted, ['photo_1.jpg']);
      expect(photos.deletedAll, isTrue);
      expect(scope.recall.items, isEmpty);
      expect(scope.stories.stories, isEmpty);
      expect(store.read('speed.staircase.v1'), isNull);
      expect(store.read('memories.v1.unreadable'), isNull);
      expect(store.read('recall.v1'), isNull);
    },
  );

  test('a plan card from last week still updates its own week', () {
    final habits = HabitStore()..plan(['move.walk'], now: now);
    // Monday morning: the card from last week is still on screen.
    habits.markDone('move.walk', weekStart: monday);
    final nextMonday = DateTime(2026, 12, 28, 8);
    expect(habits.lastWeek(now: nextMonday).single.timesDone, 1);
  });

  test('exercises leave out resting photos', () {
    final repo = MemoryRepository(initial: demoMemories);
    repo.setResting(demoMemories.first.id, resting: true);
    expect(
      repo.active.map((m) => m.id),
      isNot(contains(demoMemories.first.id)),
    );
    expect(repo.active, hasLength(demoMemories.length - 1));
  });
}

class _FakePhotos extends PhotoStore {
  final deleted = <String?>[];
  var deletedAll = false;

  @override
  Future<void> delete(String? saved) async => deleted.add(saved);

  @override
  Future<void> deleteAll() async => deletedAll = true;
}

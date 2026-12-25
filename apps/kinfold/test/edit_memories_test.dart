// Correcting and deleting what the person added: family photos and stories.
import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:kinfold/features/family/your_stories_screen.dart';
import 'package:kinfold/widgets/form_text_field.dart';
import 'package:material_ui/material_ui.dart';

/// Hands out numbered photos and records which ones are deleted.
class _FakePhotos extends PhotoStore {
  var _next = 0;
  final deleted = <String>[];

  @override
  Future<String?> pick(ImageSource source) async => 'photo_${_next++}.jpg';

  @override
  Future<void> delete(String? saved) async {
    if (saved != null) deleted.add(saved);
  }
}

const _memory = FamilyMemory(
  id: 'm1',
  personName: 'Kemi',
  relationship: 'your niece',
  place: 'Abuja',
  year: 2010,
  caption: 'Her first bike.',
  addedBy: 'Tola',
  scene: MemoryScene.garden,
  imagePath: 'photo_kemi.jpg',
);

final _story = Story(
  id: 's1',
  toldAt: DateTime(2026, 6, 8, 11),
  title: 'Lunch with Grace',
  text: 'We had jollof rice and talked about the garden.',
  who: 'Grace',
  where: 'The café',
);

final _day = DateTime(2026, 6, 10, 9);

/// A recall store with every card for [memories] and [stories], and the
/// first card rated, so it has a schedule worth keeping.
RecallStore _recallFor(MemoryRepository memories, StoryRepository stories) {
  final recall = RecallStore();
  recall.sync(memories.memories, stories.stories, dailyPhotos: const []);
  for (final c in [...recall.cards]) {
    recall.rate(c.cardId, RecallRating.gotIt, _day);
  }
  return recall;
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  required MemoryRepository memories,
  required StoryRepository stories,
  required RecallStore recall,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      memories: memories,
      progress: ProgressStore(),
      stories: stories,
      profile: Profile(name: 'Ngozi'),
      recall: recall,
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into view in the page's list and taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: _pageList);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Replaces the text of the form field labelled [label].
Future<void> _enter(WidgetTester tester, String label, String text) async {
  final field = find.descendant(
    of: find.widgetWithText(FormTextField, label),
    matching: find.byType(TextFormField),
  );
  await tester.scrollUntilVisible(field, 200, scrollable: _pageList);
  await tester.enterText(field, text);
}

/// The scrolling list or form of the page on top (not a text box's own
/// scrolling).
Finder get _pageList {
  final form = find.byType(SingleChildScrollView);
  return find
      .descendant(
        of: form.evaluate().isNotEmpty ? form.last : find.byType(ListView).last,
        matching: find.byType(Scrollable),
      )
      .first;
}

String _value(WidgetTester tester, String label) => tester
    .widget<TextFormField>(
      find.descendant(
        of: find.widgetWithText(FormTextField, label),
        matching: find.byType(TextFormField),
      ),
    )
    .controller!
    .text;

void main() {
  group('repositories', () {
    test('replacing a memory keeps its id and place in the list', () {
      const other = FamilyMemory(
        id: 'm2',
        personName: 'Ada',
        relationship: 'your sister',
        place: 'Lagos',
        year: 1980,
        caption: 'A wedding.',
        addedBy: 'Tola',
      );
      final repo = MemoryRepository(initial: [_memory, other]);
      repo.replace(
        const FamilyMemory(
          id: 'm1',
          personName: 'Kemi A.',
          relationship: 'your niece',
          place: 'Kano',
          year: 2011,
          caption: 'Her first red bike.',
          addedBy: 'Tola',
        ),
      );
      expect(repo.memories.map((m) => m.id), ['m1', 'm2']);
      expect(repo.memories.first.place, 'Kano');
      expect(repo.memories.first.year, 2011);
    });

    test('replacing an unknown memory changes nothing', () {
      final repo = MemoryRepository(initial: [_memory]);
      var notified = false;
      repo.addListener(() => notified = true);
      repo.replace(
        const FamilyMemory(
          id: 'nope',
          personName: 'X',
          relationship: 'X',
          place: 'X',
          year: 2000,
          caption: 'X',
          addedBy: 'X',
        ),
      );
      expect(repo.memories.single.personName, 'Kemi');
      expect(notified, isFalse);
    });

    test('stories can be replaced and removed by id', () {
      final repo = StoryRepository(initial: [_story]);
      repo.replace(
        Story(
          id: 's1',
          toldAt: _story.toldAt,
          title: 'Lunch with Grace and Ama',
          text: _story.text,
          who: 'Grace and Ama',
          where: _story.where,
        ),
      );
      expect(repo.stories.single.title, 'Lunch with Grace and Ama');
      repo.remove('s1');
      expect(repo.stories, isEmpty);
    });
  });

  group('editing a family photo', () {
    testWidgets('keeps the id and schedule, and updates the details', (
      tester,
    ) async {
      final photos = _FakePhotos();
      final memories = MemoryRepository(initial: [_memory]);
      final stories = StoryRepository();
      final recall = _recallFor(memories, stories);
      final before = {for (final c in recall.cards) c.cardId: c.dueDate};
      expect(before, hasLength(2));

      await _pump(
        tester,
        Scaffold(body: FamilyScreen(photos: photos)),
        memories: memories,
        stories: stories,
        recall: recall,
      );
      await _tap(tester, find.byTooltip('Edit this family photo'));

      expect(find.text('Edit this family photo'), findsOneWidget);
      expect(_value(tester, 'Who is in the photo?'), 'Kemi');
      expect(_value(tester, 'How are they related? (optional)'), 'your niece');
      expect(_value(tester, 'Where was it? (optional)'), 'Abuja');
      expect(_value(tester, 'What year? (optional)'), '2010');
      expect(
        _value(tester, 'What\'s the story? (optional)'),
        'Her first bike.',
      );
      await tester.scrollUntilVisible(
        find.text('Who is adding this photo? (optional)'),
        200,
        scrollable: _pageList,
      );
      expect(_value(tester, 'Who is adding this photo? (optional)'), 'Tola');

      await _enter(tester, 'Where was it? (optional)', 'Kano');
      await _enter(tester, 'What year? (optional)', '2011');
      await _enter(
        tester,
        'What\'s the story? (optional)',
        'Her first red bike.',
      );
      await _tap(tester, find.text('Save changes'));

      final saved = memories.memories.single;
      expect(saved.id, 'm1');
      expect(saved.personName, 'Kemi');
      expect(saved.place, 'Kano');
      expect(saved.year, 2011);
      expect(saved.caption, 'Her first red bike.');
      expect(saved.scene, MemoryScene.garden);
      expect(saved.imagePath, 'photo_kemi.jpg');
      expect(photos.deleted, isEmpty);
      // The same cards, with the same schedule.
      expect({for (final c in recall.cards) c.cardId: c.dueDate}, before);
      expect(find.text('Kemi, your niece'), findsOneWidget);
      expect(find.text('Kano · 2011'), findsOneWidget);
    });

    testWidgets('replacing the photo deletes the old file on save', (
      tester,
    ) async {
      final photos = _FakePhotos();
      final memories = MemoryRepository(initial: [_memory]);
      final stories = StoryRepository();
      final recall = _recallFor(memories, stories);
      await _pump(
        tester,
        Scaffold(body: FamilyScreen(photos: photos)),
        memories: memories,
        stories: stories,
        recall: recall,
      );
      await _tap(tester, find.byTooltip('Edit this family photo'));
      await _tap(tester, find.text('Choose photo'));
      // The saved photo is kept until the change is saved.
      expect(photos.deleted, isEmpty);
      await _tap(tester, find.text('Take photo'));
      // A photo picked and then replaced on this screen is removed.
      expect(photos.deleted, ['photo_0.jpg']);
      await _tap(tester, find.text('Save changes'));

      expect(memories.memories.single.id, 'm1');
      expect(memories.memories.single.imagePath, 'photo_1.jpg');
      expect(photos.deleted, ['photo_0.jpg', 'photo_kemi.jpg']);
      expect(recall.cards, hasLength(2));
    });

    testWidgets('leaving without saving keeps the old photo', (tester) async {
      final photos = _FakePhotos();
      final memories = MemoryRepository(initial: [_memory]);
      final stories = StoryRepository();
      await _pump(
        tester,
        Scaffold(body: FamilyScreen(photos: photos)),
        memories: memories,
        stories: stories,
        recall: _recallFor(memories, stories),
      );
      await _tap(tester, find.byTooltip('Edit this family photo'));
      await _tap(tester, find.text('Choose photo'));
      await _enter(tester, 'Where was it? (optional)', 'Kano');
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(memories.memories.single.imagePath, 'photo_kemi.jpg');
      expect(memories.memories.single.place, 'Abuja');
      expect(photos.deleted, ['photo_0.jpg']);
    });

    testWidgets('changes made meanwhile are kept; removed is not re-added', (
      tester,
    ) async {
      final photos = _FakePhotos();
      final memories = MemoryRepository(initial: [_memory]);
      final stories = StoryRepository();
      await _pump(
        tester,
        Scaffold(body: FamilyScreen(photos: photos)),
        memories: memories,
        stories: stories,
        recall: _recallFor(memories, stories),
      );
      // Rested while the edit page is open: the edit keeps it resting.
      await _tap(tester, find.byTooltip('Edit this family photo'));
      memories.setResting('m1', resting: true);
      await _enter(tester, 'Where was it? (optional)', 'Kano');
      await _tap(tester, find.text('Save changes'));
      expect(memories.memories.single.resting, isTrue);
      expect(memories.memories.single.place, 'Kano');

      // Removed while the edit page is open: nothing is saved, and the
      // newly picked photo is cleaned up.
      await _tap(tester, find.byTooltip('Edit this family photo'));
      await _tap(tester, find.text('Choose photo'));
      memories.remove('m1');
      await _tap(tester, find.text('Save changes'));
      expect(memories.memories, isEmpty);
      expect(
        find.text('This family photo was removed, so nothing was changed.'),
        findsOneWidget,
      );
      expect(photos.deleted, contains('photo_0.jpg'));
    });

    testWidgets('a resting photo stays resting after an edit', (tester) async {
      final memories = MemoryRepository(initial: [_memory.withResting(true)]);
      final stories = StoryRepository();
      final recall = RecallStore();
      await _pump(
        tester,
        Scaffold(body: FamilyScreen(photos: _FakePhotos())),
        memories: memories,
        stories: stories,
        recall: recall,
      );
      await _tap(tester, find.byTooltip('Edit this family photo'));
      await _enter(tester, 'Who is adding this photo? (optional)', 'Tola A.');
      await _tap(tester, find.text('Save changes'));

      expect(memories.memories.single.resting, isTrue);
      expect(memories.memories.single.addedBy, 'Tola A.');
      expect(recall.cards, isEmpty);
    });
  });

  group('deleting a family photo', () {
    Future<(MemoryRepository, RecallStore, _FakePhotos)> open(
      WidgetTester tester,
    ) async {
      final photos = _FakePhotos();
      final memories = MemoryRepository(initial: [_memory]);
      final stories = StoryRepository(initial: [_story]);
      final recall = _recallFor(memories, stories);
      await _pump(
        tester,
        Scaffold(body: FamilyScreen(photos: photos)),
        memories: memories,
        stories: stories,
        recall: recall,
      );
      await _tap(tester, find.byTooltip('Delete this family photo'));
      return (memories, recall, photos);
    }

    testWidgets('removes the memory and its cards, then the file once Undo '
        'has gone', (tester) async {
      final (memories, recall, photos) = await open(tester);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(memories.memories, isEmpty);
      // Only the story's card is left.
      expect(recall.cards.map((c) => c.cardId), ['story:s1:what']);
      // The file is kept while Undo is offered.
      expect(find.text('Family photo deleted.'), findsOneWidget);
      expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);
      expect(photos.deleted, isEmpty);

      await tester.pump(FamilyScreen.undoTime);
      await tester.pumpAndSettle();
      expect(find.text('Family photo deleted.'), findsNothing);
      expect(photos.deleted, ['photo_kemi.jpg']);
      expect(memories.memories, isEmpty);
    });

    testWidgets('Undo puts back the photo and its cards exactly', (
      tester,
    ) async {
      final photos = _FakePhotos();
      const other = FamilyMemory(
        id: 'm0',
        personName: 'Tunde',
        relationship: 'your son',
        place: 'Lagos',
        year: 1995,
        caption: 'Graduation.',
        addedBy: 'Tola',
        imagePath: 'photo_tunde.jpg',
      );
      const after = FamilyMemory(
        id: 'm2',
        personName: 'Ama',
        relationship: 'your sister',
        place: 'Accra',
        year: 1970,
        caption: 'A wedding.',
        addedBy: 'Tola',
        imagePath: 'photo_ama.jpg',
      );
      final memories = MemoryRepository(initial: [other, _memory, after]);
      final stories = StoryRepository(initial: [_story]);
      final recall = _recallFor(memories, stories);
      // Some progress beyond the first step, so a fresh card would differ.
      recall.rate('memory:m1:who', RecallRating.gotIt, DateTime(2026, 6, 20));
      final before = [...recall.cards];
      final beforeMemories = [...memories.memories];
      await _pump(
        tester,
        Scaffold(body: FamilyScreen(photos: photos)),
        memories: memories,
        stories: stories,
        recall: recall,
      );
      // Newest is listed first: Ama, then Kemi.
      await tester.scrollUntilVisible(
        find.text('Kemi, your niece'),
        200,
        scrollable: _pageList,
      );
      await _tap(
        tester,
        find.descendant(
          of: find.ancestor(
            of: find.text('Kemi, your niece'),
            matching: find.byType(Card),
          ),
          matching: find.byTooltip('Delete this family photo'),
        ),
      );
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(memories.memories.map((m) => m.id), ['m0', 'm2']);
      expect(
        recall.cards.any((c) => c.cardId.startsWith('memory:m1:')),
        isFalse,
      );

      await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
      await tester.pumpAndSettle();
      // Said as well as seen.
      expect(find.text('Family photo put back.'), findsOneWidget);
      expect(memories.memories, beforeMemories);
      expect(recall.cards, before);
      expect(find.text('Kemi, your niece'), findsOneWidget);

      // Long after: the photo file is still there.
      await tester.pump(FamilyScreen.undoTime * 2);
      await tester.pumpAndSettle();
      expect(photos.deleted, isEmpty);
      expect(memories.memories, beforeMemories);
    });

    testWidgets('"Keep it" changes nothing', (tester) async {
      final (memories, recall, photos) = await open(tester);
      final cards = [...recall.cards];
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();

      expect(memories.memories.single, same(_memory));
      expect(recall.cards, cards);
      expect(photos.deleted, isEmpty);
    });
  });

  group('your stories', () {
    Future<(StoryRepository, RecallStore)> open(WidgetTester tester) async {
      final memories = MemoryRepository(initial: [_memory]);
      final stories = StoryRepository(initial: [_story]);
      final recall = _recallFor(memories, stories);
      await _pump(
        tester,
        const YourStoriesScreen(),
        memories: memories,
        stories: stories,
        recall: recall,
      );
      return (stories, recall);
    }

    testWidgets('editing keeps the id, told-on date and schedule', (
      tester,
    ) async {
      final (stories, recall) = await open(tester);
      final before = [...recall.cards];

      await _tap(tester, find.widgetWithText(TextButton, 'Edit'));
      expect(find.text('Edit your story'), findsOneWidget);
      expect(_value(tester, 'Give it a short title'), 'Lunch with Grace');
      expect(_value(tester, 'Who was there? (optional)'), 'Grace');

      await _enter(tester, 'Who was there? (optional)', 'Grace and Ama');
      await _enter(
        tester,
        'Where was it? (optional)',
        'The café on the high street',
      );
      await _tap(tester, find.text('Save changes'));

      final saved = stories.stories.single;
      expect(saved.id, 's1');
      expect(saved.toldAt, _story.toldAt);
      expect(saved.title, 'Lunch with Grace');
      expect(saved.who, 'Grace and Ama');
      expect(saved.where, 'The café on the high street');
      expect(recall.cards, before);
      expect(find.text('Your stories'), findsOneWidget);
      expect(find.text('Who: Grace and Ama'), findsOneWidget);
    });

    testWidgets('a story deleted while editing is saved again, not lost', (
      tester,
    ) async {
      final (stories, _) = await open(tester);
      await _tap(tester, find.widgetWithText(TextButton, 'Edit'));
      stories.remove('s1');
      await _enter(tester, 'Who was there? (optional)', 'Grace and Ama');
      await _tap(tester, find.text('Save changes'));
      expect(stories.stories.single.who, 'Grace and Ama');
      expect(stories.stories.single.toldAt, _story.toldAt);
      expect(
        find.text('This story had been deleted, so it was saved again.'),
        findsOneWidget,
      );
    });

    testWidgets('deleting removes the story and its card', (tester) async {
      final (stories, recall) = await open(tester);
      await _tap(tester, find.widgetWithText(TextButton, 'Delete'));
      expect(find.text('Delete this story?'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(stories.stories, isEmpty);
      expect(
        recall.cards.map((c) => c.cardId),
        isNot(contains('story:s1:what')),
      );
      expect(recall.cards, hasLength(2));
      expect(find.text('No stories yet'), findsOneWidget);
    });

    testWidgets('"Keep it" changes nothing', (tester) async {
      final (stories, recall) = await open(tester);
      final cards = [...recall.cards];
      await _tap(tester, find.widgetWithText(TextButton, 'Delete'));
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();

      expect(stories.stories.single, same(_story));
      expect(stories.stories.single.title, 'Lunch with Grace');
      expect(recall.cards, cards);
    });
  });
}

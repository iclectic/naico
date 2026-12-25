import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/daily_photo/daily_photo_screen.dart';
import 'package:kinfold/features/daily_photo/photos_of_the_day_screen.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:kinfold/widgets/memory_photo.dart';
import 'package:material_ui/material_ui.dart';

/// Hands out numbered photos and records which ones are deleted.
class _FakePhotos extends PhotoStore {
  var _next = 0;
  final deleted = <String?>[];
  var deletedAll = false;

  @override
  Future<String?> pick(ImageSource source) async => 'photo_day_${_next++}.jpg';

  @override
  Future<void> delete(String? saved) async => deleted.add(saved);

  @override
  Future<void> deleteAll() async => deletedAll = true;
}

DailyPhoto _photo(
  String id,
  DateTime day, {
  String note = 'A robin on the fence, in the garden',
  bool resting = false,
}) => DailyPhoto(
  id: id,
  takenOn: DateTime(day.year, day.month, day.day),
  imagePath: 'photo_$id.jpg',
  note: note,
  resting: resting,
);

const _memory = FamilyMemory(
  id: 'm1',
  personName: 'Amara',
  relationship: 'your granddaughter',
  place: 'Brighton beach',
  year: 2019,
  caption: 'A sandcastle.',
  addedBy: 'Tunde',
  imagePath: 'photo_m1.jpg',
);

final _story = Story(
  id: 's1',
  toldAt: DateTime(2026, 6, 1),
  title: 'Lunch with Grace',
  text: 'We had soup.',
  who: 'Grace',
  where: 'the café',
);

/// Wednesday 10 June 2026.
final _june10 = DateTime(2026, 6, 10, 23, 59);

void main() {
  group('DailyPhoto', () {
    test('round-trips through JSON as a plain day', () {
      final photo = _photo('p1', _june10);
      final json = photo.toJson();
      expect(json['takenOn'], '2026-06-10');
      final back = DailyPhoto.fromJson(json);
      expect(back.takenOn, DateTime(2026, 6, 10));
      expect(back.note, photo.note);
      expect(back.imagePath, 'photo_p1.jpg');
      expect(back.resting, isFalse);
      expect(back.withResting(true).resting, isTrue);
    });

    test('the store saves under daily_photos.v1 and loads again', () async {
      final store = InMemoryStore();
      final daily = DailyPhotoStore(store: store);
      expect(
        daily.addToday(
          imagePath: 'photo_a.jpg',
          note: ' A tulip ',
          now: _june10,
        ),
        isTrue,
      );
      await daily.saved;
      expect(store.read('daily_photos.v1'), contains('A tulip'));
      final loaded = DailyPhotoStore(store: store).photos.single;
      expect(loaded.note, 'A tulip');
      expect(loaded.takenOn, DateTime(2026, 6, 10));
    });

    test('at most one photo a day; a new day allows another', () {
      final daily = DailyPhotoStore();
      expect(
        daily.addToday(
          imagePath: 'a',
          note: 'one',
          now: DateTime(2026, 6, 10, 8),
        ),
        isTrue,
      );
      expect(daily.takenToday(now: _june10), isTrue);
      expect(
        daily.addToday(imagePath: 'b', note: 'two', now: _june10),
        isFalse,
      );
      expect(daily.photos, hasLength(1));
      // Just after midnight is a new day.
      final midnight = DateTime(2026, 6, 11);
      expect(daily.takenToday(now: midnight), isFalse);
      expect(
        daily.addToday(imagePath: 'c', note: 'three', now: midnight),
        isTrue,
      );
      expect(daily.photos, hasLength(2));
    });
  });

  group('recall cards from photos of the day', () {
    test('appear three calendar days later, from midnight', () {
      final photos = [_photo('p1', _june10)];
      List<String> idsOn(DateTime now) => RecallStore.cardIdsFor(
        const [],
        const [],
        dailyPhotos: photos,
        now: now,
      );
      expect(idsOn(_june10), isEmpty);
      expect(idsOn(DateTime(2026, 6, 12, 23, 59)), isEmpty);
      expect(idsOn(DateTime(2026, 6, 13)), ['daily:p1:what']);
      expect(idsOn(DateTime(2026, 7, 1)), ['daily:p1:what']);
    });

    test('come after stories and before places', () {
      final ids = RecallStore.cardIdsFor(
        [_memory],
        [_story],
        dailyPhotos: [_photo('p1', _june10)],
        now: DateTime(2026, 6, 20),
      );
      expect(ids, [
        'memory:m1:who',
        'story:s1:what',
        'daily:p1:what',
        'memory:m1:where',
      ]);
    });

    test('resting photos and skipped stories have no cards', () {
      final ids = RecallStore.cardIdsFor(
        const [],
        [_story.withSkipped(true)],
        dailyPhotos: [_photo('p1', _june10, resting: true)],
        now: DateTime(2026, 6, 20),
      );
      expect(ids, isEmpty);
    });

    test('sync adds them when due, and keeps them when not given', () {
      final recall = RecallStore();
      final photos = [_photo('p1', _june10)];
      recall.sync(const [], const [], dailyPhotos: photos, now: _june10);
      expect(recall.cards, isEmpty);
      recall.sync(
        const [],
        const [],
        dailyPhotos: photos,
        now: DateTime(2026, 6, 13),
      );
      expect(recall.cards.single.cardId, 'daily:p1:what');
      // Callers that know nothing of photos of the day leave them alone.
      recall.sync(const [], const []);
      expect(recall.cards.single.cardId, 'daily:p1:what');
      // A deleted photo's card goes.
      recall.sync(const [], const [], dailyPhotos: const []);
      expect(recall.cards, isEmpty);
    });

    test('card ids parse back to the photo', () {
      final ref = RecallCardRef.parse('daily:p:1:what')!;
      expect(ref.source, RecallCardSource.daily);
      expect(ref.sourceId, 'p:1');
      expect(ref.fromStory, isFalse);
      expect(ref.cardId, 'daily:p:1:what');
    });

    test('dayLabel reads as weekday, day and month', () {
      expect(dayLabel(DateTime(2026, 6, 10)), 'Wednesday 10 June');
      expect(
        dayLabel(DateTime(2026, 6, 10), now: DateTime(2026, 12, 25)),
        'Wednesday 10 June',
      );
      expect(
        dayLabel(DateTime(2026, 6, 10), now: DateTime(2027, 1, 2)),
        'Wednesday 10 June 2026',
      );
    });
  });

  group('screens', () {
    late DailyPhotoStore daily;
    late RecallStore recall;
    late ProgressStore progress;
    late MemoryRepository memories;

    setUp(() {
      daily = DailyPhotoStore();
      recall = RecallStore();
      progress = ProgressStore();
      memories = MemoryRepository();
    });

    Future<void> pump(WidgetTester tester, Widget child) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          memories: memories,
          progress: progress,
          stories: StoryRepository(),
          profile: Profile(name: 'Ada'),
          recall: recall,
          dailyPhotos: daily,
          child: MaterialApp(home: Scaffold(body: child)),
        ),
      );
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      final finder = find.text(text);
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          finder,
          200,
          scrollable: find.byType(Scrollable).last,
        );
      }
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('Today card: take a photo, add a note, then it is done', (
      tester,
    ) async {
      final photos = _FakePhotos();
      final previous = PhotoStore.shared;
      PhotoStore.shared = photos;
      addTearDown(() => PhotoStore.shared = previous);
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KinfoldApp(
          profile: Profile(name: 'Ada'),
          memories: MemoryRepository(),
          stories: StoryRepository(),
          progress: ProgressStore(),
          dailyPhotos: daily,
        ),
      );

      await tester.scrollUntilVisible(
        find.text('Photo of the day'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Take a photo of something you notice today.'),
        findsOneWidget,
      );
      await tapText(tester, 'Photo of the day');
      expect(find.text('What is it, and where?'), findsOneWidget);

      // Saving needs a photo and a few words.
      await tapText(tester, 'Save photo');
      expect(find.text('Please take or choose a photo first.'), findsOneWidget);
      await tester.ensureVisible(find.byType(TextFormField));
      await tester.pumpAndSettle();
      expect(find.text('Please write a few words'), findsOneWidget);
      expect(daily.photos, isEmpty);

      await tapText(tester, 'Take photo');
      await tester.enterText(
        find.byType(TextFormField),
        'Blossom on the cherry tree by the bus stop',
      );
      await tester.pump();
      // The message goes as soon as something is typed.
      expect(find.text('Please write a few words'), findsNothing);
      await tapText(tester, 'Save photo');

      final saved = daily.photos.single;
      expect(saved.imagePath, 'photo_day_0.jpg');
      expect(saved.note, 'Blossom on the cherry tree by the bus stop');
      expect(photos.deleted, isEmpty);
      expect(find.text('Photo of the day taken'), findsOneWidget);
      expect(find.textContaining('In a few days'), findsWidgets);

      // Done for today: the card opens the photos taken so far instead.
      await tapText(tester, 'Photo of the day taken');
      expect(find.text('Save photo'), findsNothing);
      expect(find.widgetWithText(AppBar, 'Photos of the day'), findsOneWidget);
      expect(
        find.text('Blossom on the cherry tree by the bus stop'),
        findsOneWidget,
      );
      expect(find.text(dayLabel(saved.takenOn)), findsOneWidget);
    });

    testWidgets('leaving without saving deletes the copy of the photo', (
      tester,
    ) async {
      final photos = _FakePhotos();
      await pump(
        tester,
        Builder(
          builder: (context) => FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DailyPhotoScreen(photos: photos),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tapText(tester, 'Open');
      await tapText(tester, 'Take photo');
      await tapText(tester, 'Take another');
      // The replaced photo was deleted at once.
      expect(photos.deleted, ['photo_day_0.jpg']);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(photos.deleted, ['photo_day_0.jpg', 'photo_day_1.jpg']);
      expect(daily.photos, isEmpty);
    });

    testWidgets('a second photo the same day is not saved', (tester) async {
      final now = DateTime(2026, 6, 10, 9);
      daily.addToday(imagePath: 'photo_first.jpg', note: 'First', now: now);
      final photos = _FakePhotos();
      await pump(
        tester,
        Builder(
          builder: (context) => FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    DailyPhotoScreen(photos: photos, clock: () => now),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tapText(tester, 'Open');
      await tapText(tester, 'Take photo');
      await tester.enterText(find.byType(TextFormField), 'Second');
      await tapText(tester, 'Save photo');
      expect(daily.photos.single.note, 'First');
      expect(photos.deleted, ['photo_day_0.jpg']);
      expect(
        find.text('You have already taken today\'s photo.'),
        findsOneWidget,
      );
    });

    testWidgets('three days later the photo is a recall card', (tester) async {
      daily = DailyPhotoStore(initial: [_photo('p1', _june10)]);
      // Not yet on the 12th.
      await pump(
        tester,
        RecallCardsScreen(clock: () => DateTime(2026, 6, 12, 20)),
      );
      expect(find.text('Nothing to review today.'), findsOneWidget);

      await pump(tester, const SizedBox());
      await pump(
        tester,
        RecallCardsScreen(clock: () => DateTime(2026, 6, 13, 9)),
      );
      // The date comes first; the photo and note only after Show me.
      expect(
        find.text('What did you photograph on Wednesday 10 June?'),
        findsOneWidget,
      );
      expect(find.text('A robin on the fence, in the garden'), findsNothing);
      expect(find.byType(MemoryPhoto), findsNothing);

      await tapText(tester, 'Show me');
      expect(find.text('A robin on the fence, in the garden'), findsOneWidget);
      expect(
        tester.widget<MemoryPhoto>(find.byType(MemoryPhoto)).semanticsLabel,
        'Your photo of the day from Wednesday 10 June',
      );

      await tapText(tester, 'I remembered');
      final card = recall.cards.single;
      expect(card.cardId, 'daily:p1:what');
      expect(card.lastRating, RecallRating.gotIt);
      expect(card.dueDate, DateTime(2026, 6, 14));
      expect(progress.sessions.single.trials, hasLength(1));
    });

    testWidgets('Stop asking about this photo works for photos of the day', (
      tester,
    ) async {
      daily = DailyPhotoStore(initial: [_photo('p1', _june10)]);
      await pump(
        tester,
        RecallCardsScreen(clock: () => DateTime(2026, 6, 13, 9)),
      );
      expect(
        find.text(
          'You can undo this in Photos of the day, in Family photos and '
          'stories.',
        ),
        findsOneWidget,
      );
      await tapText(tester, 'Stop asking about this photo');
      expect(
        find.textContaining('Kinfold will not ask about this photo again'),
        findsOneWidget,
      );
      expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);
      expect(daily.photos.single.resting, isTrue);
      expect(recall.cards, isEmpty);

      // It does not come back on a later day.
      await pump(tester, const SizedBox());
      await pump(
        tester,
        RecallCardsScreen(clock: () => DateTime(2026, 6, 20, 9)),
      );
      expect(find.text('Nothing to review today.'), findsOneWidget);
    });
  });

  group('photos of the day list', () {
    late DailyPhotoStore daily;
    late RecallStore recall;
    late _FakePhotos photos;
    final june13 = DateTime(2026, 6, 13, 9);

    setUp(() {
      daily = DailyPhotoStore(
        initial: [
          _photo('p8', DateTime(2026, 6, 8), note: 'Sweet peas by the gate'),
          _photo('p10', _june10),
          _photo('p9', DateTime(2026, 6, 9), note: 'A red bus in the rain'),
        ],
      );
      recall = RecallStore();
      photos = _FakePhotos();
    });

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          memories: MemoryRepository(),
          progress: ProgressStore(),
          stories: StoryRepository(),
          profile: Profile(name: 'Ada'),
          recall: recall,
          dailyPhotos: daily,
          child: MaterialApp(
            home: PhotosOfTheDayScreen(photos: photos, clock: () => june13),
          ),
        ),
      );
    }

    /// Taps [text] in the card for the photo taken on [day].
    Future<void> tapIn(WidgetTester tester, String day, String text) async {
      final finder = find.descendant(
        of: find.ancestor(of: find.text(day), matching: find.byType(Card)),
        matching: find.text(text),
      );
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    double top(WidgetTester tester, String text) =>
        tester.getTopLeft(find.text(text)).dy;

    testWidgets('lists the photos newest first, with day and note', (
      tester,
    ) async {
      await pump(tester);
      // A tall screen, so every photo is laid out at once.
      tester.view.physicalSize = const Size(1080, 6000);
      await tester.pumpAndSettle();
      final days = ['Wednesday 10 June', 'Tuesday 9 June', 'Monday 8 June'];
      final notes = [
        'A robin on the fence, in the garden',
        'A red bus in the rain',
        'Sweet peas by the gate',
      ];
      for (var i = 0; i < days.length; i++) {
        expect(find.text(days[i]), findsOneWidget);
        // Each note sits just under its day.
        expect(top(tester, notes[i]), greaterThan(top(tester, days[i])));
        if (i > 0) {
          expect(top(tester, days[i]), greaterThan(top(tester, notes[i - 1])));
        }
      }
    });

    testWidgets('shows a calm message when there are none', (tester) async {
      daily = DailyPhotoStore();
      await pump(tester);
      expect(find.text('No photos of the day yet'), findsOneWidget);
    });

    testWidgets(
      'Stop asking about this photo removes its card; Start asking again brings it back',
      (tester) async {
        recall.sync(const [], const [], dailyPhotos: daily.photos, now: june13);
        expect(recall.cards.map((c) => c.cardId), contains('daily:p10:what'));
        await pump(tester);

        await tapIn(
          tester,
          'Wednesday 10 June',
          'Stop asking about this photo',
        );
        expect(daily.photos.firstWhere((p) => p.id == 'p10').resting, isTrue);
        expect(
          recall.cards.map((c) => c.cardId),
          isNot(contains('daily:p10:what')),
        );
        expect(recall.cards, hasLength(2));
        expect(
          find.text('Kinfold does not ask about this photo'),
          findsOneWidget,
        );

        await tapIn(tester, 'Wednesday 10 June', 'Start asking again');
        expect(daily.photos.firstWhere((p) => p.id == 'p10').resting, isFalse);
        expect(recall.cards.map((c) => c.cardId), contains('daily:p10:what'));
        expect(recall.cards, hasLength(3));
        expect(
          find.text('Kinfold does not ask about this photo'),
          findsNothing,
        );
      },
    );

    testWidgets('Delete asks first, then removes the file, photo and card', (
      tester,
    ) async {
      recall.sync(const [], const [], dailyPhotos: daily.photos, now: june13);
      await pump(tester);

      await tapIn(tester, 'Wednesday 10 June', 'Delete');
      expect(find.text('Delete this photo?'), findsOneWidget);
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();
      expect(daily.photos, hasLength(3));
      expect(photos.deleted, isEmpty);

      await tapIn(tester, 'Wednesday 10 June', 'Delete');
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(photos.deleted, ['photo_p10.jpg']);
      expect(daily.photos.map((p) => p.id), ['p8', 'p9']);
      expect(
        recall.cards.map((c) => c.cardId),
        unorderedEquals(['daily:p8:what', 'daily:p9:what']),
      );
      expect(find.text('Wednesday 10 June'), findsNothing);
    });

    testWidgets('Edit note changes the note; Cancel and empty keep it', (
      tester,
    ) async {
      await pump(tester);
      final before = daily.photos.firstWhere((p) => p.id == 'p10').note;

      await tapIn(tester, 'Wednesday 10 June', 'Edit note');
      await tester.enterText(find.byType(TextField), 'Changed');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(daily.photos.firstWhere((p) => p.id == 'p10').note, before);

      await tapIn(tester, 'Wednesday 10 June', 'Edit note');
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Please write a few words.'), findsOneWidget);
      // The message goes as soon as something is typed.
      await tester.enterText(find.byType(TextField), 'A');
      await tester.pump();
      expect(find.text('Please write a few words.'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(daily.photos.firstWhere((p) => p.id == 'p10').note, before);

      await tapIn(tester, 'Wednesday 10 June', 'Edit note');
      await tester.enterText(find.byType(TextField), 'The canal at dusk');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        daily.photos.firstWhere((p) => p.id == 'p10').note,
        'The canal at dusk',
      );
      expect(find.text('The canal at dusk'), findsOneWidget);
    });

    testWidgets('opens from the Family screen', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          memories: MemoryRepository(),
          progress: ProgressStore(),
          stories: StoryRepository(),
          profile: Profile(name: 'Ada'),
          recall: recall,
          dailyPhotos: daily,
          child: MaterialApp(
            home: Scaffold(body: FamilyScreen(photos: photos)),
          ),
        ),
      );
      await tester.tap(find.text('Photos of the day'));
      await tester.pumpAndSettle();
      expect(find.text('Wednesday 10 June'), findsOneWidget);
    });
  });

  group('your data', () {
    AppScope scopeWith(KeyValueStore store, DailyPhotoStore daily) => AppScope(
      memories: MemoryRepository(store: store),
      progress: ProgressStore(store: store),
      stories: StoryRepository(store: store),
      profile: Profile(store: store)..setName('Ngozi'),
      store: store,
      recall: RecallStore(store: store),
      dailyPhotos: daily,
      child: const SizedBox(),
    );

    test('Copy my data includes photos of the day, photo by name only', () {
      final store = InMemoryStore();
      final daily = DailyPhotoStore(
        store: store,
        initial: [
          _photo('p1', _june10),
          DailyPhoto(
            id: 'p2',
            takenOn: DateTime(2026, 6, 11),
            imagePath: 'data:image/png;base64,AAAA',
            note: 'A red door',
          ),
        ],
      );
      final json = jsonDecode(
        YourDataScreen.exportJson(scopeWith(store, daily)),
      ) as Map<String, Object?>;
      final exported = json['photosOfTheDay']! as List<Object?>;
      expect(exported, hasLength(2));
      final first = exported.first! as Map<String, Object?>;
      expect(first['takenOn'], '2026-06-10');
      expect(first['note'], 'A robin on the fence, in the garden');
      expect(first['imagePath'], 'photo_p1.jpg');
      expect((exported.last! as Map)['imagePath'], 'photo (web)');
    });

    test('Delete everything deletes the photos and clears the store', () async {
      final store = InMemoryStore();
      final daily = DailyPhotoStore(
        store: store,
        initial: [_photo('p1', _june10)],
      );
      daily.setResting('p1', resting: false);
      await daily.saved;
      expect(store.read('daily_photos.v1'), isNotNull);
      final photos = _FakePhotos();
      await YourDataScreen.deleteEverything(
        scopeWith(store, daily),
        photos: photos,
      );
      expect(photos.deleted, contains('photo_p1.jpg'));
      expect(photos.deletedAll, isTrue);
      expect(daily.photos, isEmpty);
      expect(store.read('daily_photos.v1'), isNull);
    });
  });

  test('an edited note is saved and read back', () async {
    final store = InMemoryStore();
    final photos = DailyPhotoStore(store: store);
    photos.addToday(
      imagePath: 'photo_a.jpg',
      note: 'First',
      now: DateTime(2026, 6, 10, 9),
    );
    await photos.saved;
    photos.setNote(photos.photos.single.id, 'Second');
    await photos.saved;
    expect(DailyPhotoStore(store: store).photos.single.note, 'Second');
  });
}

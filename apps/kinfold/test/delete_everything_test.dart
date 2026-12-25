// Delete everything must leave nothing behind: no saved value of any kind
// and no photo file. This fills every place a fully used Kinfold saves to,
// deletes through the app as a person would, and checks what is left.
import 'dart:convert';
import 'dart:io';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/migrations.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/reminders.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/challenges/todays_challenge.dart';
import 'package:kinfold/features/course/photo_course_screen.dart';
import 'package:kinfold/features/session/session_plan.dart';
import 'package:kinfold/features/speed/quick_look_game.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_reminder_scheduler.dart';

/// Every key Kinfold writes, given as written by the code that owns it.
/// Keys ending in `*` stand for a family of keys with that start.
final _everyKey = {
  'memories.v1',
  'stories.v1',
  'daily_photos.v1',
  'sessions.v1',
  'habits.v1',
  'recall.v1',
  'profile.name',
  'profile.preferences',
  'settings.textScale',
  'settings.reduceMotion',
  Reminders.storageKey,
  QuickLookGame.stateKey,
  PhotoCourseScreen.doneKey,
  SessionProgress.storageKey,
  RecallStore.wordAddedKey,
  schemaVersionKey,
  'challenge.*',
  '*${PersistedList.unreadableSuffix}',
};

/// String literals that look like storage keys in the app's own code:
/// a `storageKey:` argument, or a `...Key = '...'` constant, or the
/// challenge level key.
Set<String> _keysInSource() {
  final found = <String>{};
  final patterns = [
    RegExp(r"storageKey: '([^']+)'"),
    RegExp(r"const \w*[kK]ey = '([^']+)'"),
    RegExp(r"Key\(String \w+\) => '([^'$]+)"),
  ];
  for (final file in Directory('lib').listSync(recursive: true)) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    final text = file.readAsStringSync();
    for (final p in patterns) {
      for (final m in p.allMatches(text)) {
        found.add(m.group(1)!);
      }
    }
  }
  return found;
}

bool _covered(String key) => _everyKey.any((p) => _coveredBy(p)(key));

void main() {
  test('the list of keys below covers every key in the code', () {
    final inSource = _keysInSource();
    // The scan itself works.
    expect(inSource, containsAll(['memories.v1', 'profile.name']));
    for (final key in inSource) {
      expect(_covered(key), isTrue, reason: '$key is not in _everyKey');
    }
  });

  testWidgets('Delete everything leaves no saved value and no photo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    // Real folders, as on a phone.
    final (docs, temp) = (await tester.runAsync(
      () async => (
        await Directory.systemTemp.createTemp('kinfold_docs'),
        await Directory.systemTemp.createTemp('kinfold_tmp'),
      ),
    ))!;
    final cleans = PhotoStore.cleansTemporaryFolder;
    PhotoStore.documentsPath = docs.path;
    PhotoStore.temporaryPath = temp.path;
    PhotoStore.cleansTemporaryFolder = () => true;
    addTearDown(() {
      PhotoStore.documentsPath = null;
      PhotoStore.temporaryPath = null;
      PhotoStore.cleansTemporaryFolder = cleans;
      docs.deleteSync(recursive: true);
      temp.deleteSync(recursive: true);
    });
    for (final name in ['photo_1.jpg', 'photo_2.png', 'photo_orphan.jpg']) {
      File('${docs.path}/$name').writeAsBytesSync([1, 2, 3]);
    }
    Directory('${temp.path}/picker').createSync();
    File('${temp.path}/picker/IMG_0001.HEIC').writeAsBytesSync([4]);
    File('${temp.path}/image_picker123.jpg').writeAsBytesSync([5]);

    // Everything a person who has used every part of Kinfold has saved.
    final now = DateTime.now();
    final store = InMemoryStore({
      // Damaged data kept aside earlier.
      'stories.v1.unreadable': '[oops',
    });
    await migrate(store);
    final profile = Profile(store: store)
      ..setName('Ngozi')
      ..preferences = const Preferences(
        learnWords: true,
        restedWords: {'petrichor'},
      );
    final settings = AppSettings(store: store)
      ..textScale = 1.5
      ..reduceMotion = true;
    // Reminders on, so some are waiting on the phone.
    final phone = FakeReminderScheduler();
    final reminders = Reminders(
      profile: profile,
      store: store,
      scheduler: phone,
    );
    expect(await reminders.turnOn(), isTrue);
    expect(phone.scheduled, isNotEmpty);
    final memories = MemoryRepository(store: store)
      ..add(
        FamilyMemory.fromJson({
          ...demoMemories.first.toJson(),
          'imagePath': 'photo_1.jpg',
        }),
      );
    final stories = StoryRepository(store: store, initial: demoStories())
      ..add(demoStories().first);
    final daily = DailyPhotoStore(store: store)
      ..addToday(
        imagePath: 'photo_2.png',
        note: 'The red door',
        now: now.subtract(const Duration(days: 5)),
      );
    final progress = ProgressStore(store: store)
      ..add(
        TaskSession(
          taskId: 'memory_lane',
          domain: CognitiveDomain.episodicMemory,
          startedAt: now,
          trials: const [Trial(correct: true)],
        ),
      );
    final habits = HabitStore(store: store)..plan(['move.walk']);
    final recall = RecallStore(store: store)
      ..sync(
        memories.memories,
        stories.stories,
        dailyPhotos: daily.photos,
        learnWords: true,
        now: now,
      );
    final cards = recall.cards;
    recall.rate(cards.first.cardId, RecallRating.gotIt, now);
    await safeWrite(
      store,
      QuickLookGame.stateKey,
      jsonEncode(SpeedStaircaseState.initial(const SpeedConfig()).toJson()),
    );
    await safeWrite(store, PhotoCourseScreen.doneKey, '1,2');
    for (final kind in ChallengeKind.values) {
      await safeWrite(store, TodaysChallenge.levelKey(kind.taskId), '2');
    }
    SessionProgress(
      kind: SessionKind.short,
      day: SessionProgress.dayOf(now),
      nextIndex: 1,
    ).save(store);
    await Future.wait([
      memories.saved,
      stories.saved,
      daily.saved,
      progress.saved,
      habits.saved,
      recall.saved,
    ]);

    // Every kind of key is really there, so the check below means something.
    for (final key in _everyKey) {
      expect(store.keys.any(_coveredBy(key)), isTrue, reason: key);
    }

    await tester.pumpWidget(
      KinfoldApp(
        profile: profile,
        memories: memories,
        stories: stories,
        progress: progress,
        habits: habits,
        store: store,
        recall: recall,
        dailyPhotos: daily,
        settings: settings,
        reminders: reminders,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Your data'), 200);
    await tester.ensureVisible(find.text('Your data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Your data'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byIcon(Icons.delete_forever_rounded),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_forever_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete everything'));
    // Let the real file deletions finish, then anything they set off.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    expect(find.text('Everything has been deleted.'), findsOneWidget);
    expect(store.keys, isEmpty);
    expect(profile.name, isNull);
    // Text size and Reduce motion are saved data too: what set-up shows
    // now is what Kinfold will read when it next starts, not a size that
    // only lasts until then.
    expect(settings.textScale, 1);
    expect(settings.reduceMotion, isFalse);
    final reopened = AppSettings(store: store);
    expect(
      (reopened.textScale, reopened.reduceMotion),
      (settings.textScale, settings.reduceMotion),
    );
    // No reminder is left on the phone.
    expect(phone.scheduled, isEmpty);
    expect(phone.cancelCalls, greaterThan(0));
    expect(reminders.isOn, isFalse);
    for (final list in [
      memories.items,
      stories.items,
      daily.items,
      progress.items,
      habits.items,
      recall.items,
    ]) {
      expect(list, isEmpty);
    }
    expect(docs.listSync(), isEmpty);
    expect(
      temp.listSync(recursive: true).whereType<File>(),
      isEmpty,
      reason: 'photo picker copies',
    );
  });
  testWidgets('Delete everything during Undo of a family photo leaves no '
      'way back to it', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final store = InMemoryStore();
    final profile = Profile(store: store)..setName('Ngozi');
    final memories = MemoryRepository(store: store)
      ..add(
        FamilyMemory.fromJson({
          ...demoMemories.first.toJson(),
          'imagePath': 'photo_1.jpg',
        }),
      );
    final stories = StoryRepository(store: store);
    final recall = RecallStore(store: store)
      ..sync(memories.memories, stories.stories);
    expect(recall.cards, isNotEmpty);
    await tester.pumpWidget(
      KinfoldApp(
        profile: profile,
        memories: memories,
        stories: stories,
        progress: ProgressStore(store: store),
        store: store,
        recall: recall,
      ),
    );
    await tester.pumpAndSettle();

    // Delete the family photo: Undo is offered.
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Family photos and stories'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('Delete this family photo'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete this family photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);

    // Straight on to Delete everything, while Undo is still there.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    // Above the snack bar.
    await tester.scrollUntilVisible(find.text('Your data'), 200);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Your data'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byIcon(Icons.delete_forever_rounded),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);
    // The snack bar covers the button's place at the end of the page, as
    // it would on a phone; a screen reader still reaches it.
    tester
        .widget<ButtonStyleButton>(
          find.ancestor(
            of: find.byIcon(Icons.delete_forever_rounded),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          ),
        )
        .onPressed!();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete everything'));
    await tester.pumpAndSettle();

    // Undo has gone with everything else, and the message says so at once.
    expect(find.widgetWithText(SnackBarAction, 'Undo'), findsNothing);
    expect(find.text('Everything has been deleted.'), findsOneWidget);
    expect(memories.items, isEmpty);
    expect(recall.items, isEmpty);
    expect(store.keys, isEmpty);
  });
}

bool Function(String) _coveredBy(String pattern) =>
    (key) => pattern.endsWith('*')
    ? key.startsWith(pattern.substring(0, pattern.length - 1))
    : pattern.startsWith('*')
    ? key.endsWith(pattern.substring(1))
    : key == pattern;

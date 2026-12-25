// Saved data can be damaged: a crash during a write, a downgrade, or a
// bug in an earlier version. Kinfold must still open, so the person can
// carry on and, if need be, use Delete everything.
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/migrations.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/challenges/todays_challenge.dart';
import 'package:kinfold/features/session/session_plan.dart';
import 'package:material_ui/material_ui.dart';

const _keys = [
  'memories.v1',
  'stories.v1',
  'sessions.v1',
  'habits.v1',
  'recall.v1',
  'daily_photos.v1',
  'profile.name',
  'profile.preferences',
  'settings.textScale',
  'settings.reduceMotion',
  'speed.staircase.v1',
  'course.photo.done',
  'schema.version',
  RecallStore.wordAddedKey,
  SessionProgress.storageKey,
  'challenge.challenge_maths.level',
];

/// Values that are not what the app wrote: truncated, the wrong type, or
/// lists holding the wrong things.
const _damaged = [
  '',
  '[oops',
  '{"a":',
  'null',
  '42',
  '"text"',
  '{}',
  '[]',
  '[null]',
  '[42, "x", true]',
  '[{}]',
  '[{"id": 7}]',
  '[{"id": "x", "year": "not a year", "toldAt": "yesterday"}]',
  '{"goals": 5, "days": "monday", "timeOfDay": 3}',
  '{"kind": "nope", "day": 12, "nextIndex": -4}',
  '-1',
  'NaN',
];

Future<void> _openWith(WidgetTester tester, KeyValueStore store) async {
  await migrate(store);
  await tester.pumpWidget(
    KinfoldApp(
      profile: Profile(store: store),
      memories: MemoryRepository(store: store),
      stories: StoryRepository(store: store),
      progress: ProgressStore(store: store),
      habits: HabitStore(store: store),
      store: store,
      recall: RecallStore(store: store),
      dailyPhotos: DailyPhotoStore(store: store),
      settings: AppSettings(store: store),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final value in _damaged) {
    testWidgets(
      'opens with every key set to ${value.isEmpty ? 'empty' : value}',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 2.75;
        addTearDown(tester.view.reset);
        final store = InMemoryStore({for (final k in _keys) k: value});
        await _openWith(tester, store);
        expect(tester.takeException(), isNull);
        // Either set-up or the app itself, never a blank or broken screen.
        expect(find.byType(Scaffold), findsWidgets);
        // Every tab opens too, when the app is past set-up.
        if (find.text('My week').evaluate().isNotEmpty) {
          for (final tab in ['Exercises', 'My week', 'Progress', 'Today']) {
            await tester.tap(find.text(tab).last);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: tab);
          }
        }
        expect(
          TodaysChallenge.savedLevel(store, 'challenge_maths'),
          inInclusiveRange(1, 5),
        );
      },
    );
  }

  testWidgets('a damaged list keeps the items that can be read', (
    tester,
  ) async {
    final store = InMemoryStore({
      'stories.v1':
          '[{"id": "s1", "toldAt": "2026-12-20T10:00:00.000", "title": "Lunch",'
          ' "text": "We had soup.", "who": "Grace", "where": "Home"}, 42, {}]',
    });
    final stories = StoryRepository(store: store);
    expect(stories.stories.map((s) => s.id), ['s1']);
  });

  testWidgets('opens when the phone clock was set back (data from the future)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final future = DateTime.now().add(const Duration(days: 40));
    final day = future.toIso8601String().substring(0, 10);
    final store = InMemoryStore({
      'profile.name': 'Ada',
      'sessions.v1':
          '[{"taskId": "speed", "domain": "speed", "startedAt": "${future.toIso8601String()}",'
          ' "trials": [{"correct": true, "rtMs": 400, "condition": "x"}]}]',
      'recall.v1':
          '[{"cardId": "word:petrichor:meaning", "step": 2, "due": "$day",'
          ' "lastRating": "gotIt", "firstSeen": "$day", "lastSeen": "$day"}]',
      'habits.v1':
          '[{"weekStart": "$day", "habitId": "move.walk", "timesDone": 2}]',
      SessionProgress.storageKey:
          '{"kind": "short", "day": "$day", "nextIndex": 1, "next": "recall_cards"}',
      RecallStore.wordAddedKey: day,
      'daily_photos.v1':
          '[{"id": "d1", "takenOn": "$day", "imagePath": "photo_1.jpg"}]',
    });
    await _openWith(tester, store);
    for (final tab in ['Exercises', 'My week', 'Progress', 'Today']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}

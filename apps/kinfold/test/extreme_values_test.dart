// Saved data of the right shape can still hold values no screen expects:
// huge or negative numbers, dates at the edge of what a date can be, very
// long text, control characters, very deep lists. Every screen must still
// open. (damaged_data_test.dart covers data of the wrong shape.)
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/app_scope.dart';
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
import 'package:kinfold/features/daily_photo/photos_of_the_day_screen.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:kinfold/features/family/your_stories_screen.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';
import 'package:kinfold/features/trends/trends_screen.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Every saved value Kinfold reads, filled with [number] where a number
/// goes, [date] and [day] where dates go, and [text] where text goes.
Map<String, String> _saved({
  required num number,
  required String date,
  required String day,
  required String text,
}) {
  Map<String, Object?> memory(String id, String path) => {
    'id': id,
    'personName': text,
    'relationship': text,
    'place': text,
    'year': number,
    'caption': text,
    'addedBy': text,
    'scene': 'beach',
    'imagePath': path,
  };
  Map<String, Object?> trial() => {
    'correct': true,
    'rtMs': number,
    'condition': text,
    'data': {'stage': number, 'displayMs': number},
  };
  Map<String, Object?> card(String id) => {
    'cardId': id,
    'step': number,
    'due': day,
    'lastRating': 'gotIt',
    'firstSeen': day,
    'lastSeen': day,
  };
  return {
    'profile.name': text,
    'memories.v1': jsonEncode([
      memory('m1', 'photo_1.jpg'),
      memory('m2', 'photo_2.jpg'),
      memory('m3', text),
    ]),
    'stories.v1': jsonEncode([
      for (final id in ['s1', 's2'])
        {
          'id': id,
          'toldAt': date,
          'title': text,
          'text': text,
          'who': text,
          'where': text,
        },
    ]),
    'daily_photos.v1': jsonEncode([
      {'id': 'd1', 'takenOn': day, 'imagePath': 'photo_3.jpg', 'note': text},
    ]),
    'sessions.v1': jsonEncode([
      for (final task in ['quick_look', 'memory_lane', 'challenge_maths'])
        {
          'taskId': task,
          'domain': 'processingSpeed',
          'startedAt': date,
          'trials': [trial(), trial(), trial()],
        },
    ]),
    'habits.v1': jsonEncode([
      {'weekStart': date, 'habitId': 'move.walk', 'timesDone': number},
    ]),
    'recall.v1': jsonEncode([
      card('memory:m1:who'),
      card('story:s1:what'),
      card('daily:d1:what'),
      card('word:$text:meaning'),
    ]),
    'profile.preferences': jsonEncode({
      'days': [1, 2, 3, 4, 5, 6, 7],
      'learnWords': true,
      'restedWords': [text],
    }),
    'speed.staircase.v1': jsonEncode({'stage': number, 'displayMs': number}),
    'course.photo.done': '$number',
    'challenge.challenge_maths.level': '$number',
    'session.current.v1': jsonEncode({
      'kind': 'short',
      'day': day,
      'nextIndex': number,
    }),
    'recall.wordAddedOn': day,
    'settings.textScale': '$number',
  };
}

Future<void> _open(WidgetTester tester, KeyValueStore store) async {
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
  final now = DateTime.now();
  final cases = {
    'very large numbers, far-future dates and very long text': _saved(
      number: 9007199254740991,
      date: '275760-09-13T00:00:00',
      day: '275760-09-13',
      text: 'x' * 100000,
    ),
    'negative numbers, year zero and empty text': _saved(
      number: -999999999,
      date: '0000-01-01T00:00:00',
      day: '0000-01-01',
      text: '',
    ),
    'impossible dates, fractions and control characters': _saved(
      number: 2.5,
      date: '2026-02-30T25:61:61',
      day: '2026-00-00',
      text: '\u202e\u0000:<b>',
    ),
    'today, with impossible times': _saved(
      number: 1e300,
      date: now.toIso8601String(),
      day: now.toIso8601String().substring(0, 10),
      text: 'Grace',
    ),
  };

  for (final MapEntry(key: name, value: values) in cases.entries) {
    testWidgets('every screen opens with $name', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final store = InMemoryStore(values);
      await _open(tester, store);
      expect(tester.takeException(), isNull);
      for (final tab in ['Exercises', 'My week', 'Progress', 'Today']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
      for (final screen in const <Widget>[
        FamilyScreen(),
        YourStoriesScreen(),
        PhotosOfTheDayScreen(),
        RecallCardsScreen(),
        YourDataScreen(),
        TrendsScreen(),
      ]) {
        final scope = AppScope(
          memories: MemoryRepository(store: store),
          progress: ProgressStore(store: store),
          stories: StoryRepository(store: store),
          profile: Profile(store: store),
          habits: HabitStore(store: store),
          store: store,
          recall: RecallStore(store: store),
          dailyPhotos: DailyPhotoStore(store: store),
          child: MaterialApp(home: screen),
        );
        expect(YourDataScreen.exportJson(scope), isNotEmpty);
        await tester.pumpWidget(scope);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: '${screen.runtimeType}');
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  }

  test(
    'very deeply nested saved data is read without running out of stack',
    () {
      final deep = '${'[' * 200000}${']' * 200000}';
      final store = InMemoryStore({'stories.v1': deep, 'memories.v1': deep});
      expect(StoryRepository(store: store).stories, isEmpty);
      expect(MemoryRepository(store: store).memories, isEmpty);
    },
  );
}

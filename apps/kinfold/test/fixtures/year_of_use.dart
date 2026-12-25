/// A year of daily use, for performance tests: 300 family memories, about
/// 100 stories, 120 photos of the day, 1,000 exercise sessions across every
/// task, 52 weeks of plans and recall cards for all of them.
///
/// Everything is made from a fixed seed, so runs are comparable.
library;

import 'dart:convert';
import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:kinfold/content/habit_suggestions.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';

/// Every task that saves sessions.
const yearTaskIds = [
  'memory_lane',
  'story_recall',
  SpeedTask.taskId,
  ReactionTimeTask.taskId,
  StroopTask.taskId,
  NBackTask.taskId,
  'recall_cards',
  'challenge_maths',
  'challenge_patterns',
  'challenge_words',
  'challenge_switching',
];

const _names = [
  'Amara', 'Tunde', 'Grace', 'Samuel', 'Ngozi', 'Peter', 'Ruth', 'Emeka', //
  'Joy', 'Daniel', 'Funmi', 'Isaac',
];
const _relationships = [
  'your granddaughter', 'your son', 'your sister', 'your husband', //
  'your niece', 'your friend', 'your brother', 'your cousin',
];
const _places = [
  'Brighton beach', 'Lagos', 'the back garden', 'Paris', 'the church hall', //
  'Aunt Bisi\'s house', 'the market', 'Victoria station', 'Kew Gardens',
];

/// One year of data ending on [now].
class YearOfUse {
  YearOfUse({DateTime? now, int seed = 7, this.scale = 1})
    : now = now ?? DateTime.now(),
      _random = Random(seed) {
    _build();
  }

  final DateTime now;

  /// Multiplies every count, for comparing 1x with 4x.
  final int scale;
  final Random _random;

  late final List<FamilyMemory> memories;
  late final List<Story> stories;
  late final List<DailyPhoto> dailyPhotos;
  late final List<TaskSession> sessions;
  late final List<PlannedHabit> habits;
  late final List<CardState> cards;

  DateTime _daysAgo(int d, [int hour = 10, int minute = 0]) =>
      DateTime(now.year, now.month, now.day - d, hour, minute);

  void _build() {
    final r = _random;
    memories = [
      for (var i = 0; i < 300 * scale; i++)
        FamilyMemory(
          id: 'm$i',
          personName: _names[i % _names.length],
          relationship: _relationships[i % _relationships.length],
          place: _places[i % _places.length],
          year: 1960 + r.nextInt(65),
          caption:
              'A day we still talk about. Number $i, with plenty of '
              'laughing and far too much food.',
          addedBy: _names[(i + 3) % _names.length],
          scene: MemoryScene.values[i % MemoryScene.values.length],
          imagePath: i % 10 == 9 ? null : 'photos/memory_$i.jpg',
          resting: i % 25 == 0,
        ),
    ];
    stories = [
      for (var i = 0; i < 100 * scale; i++)
        Story(
          id: 's$i',
          toldAt: _daysAgo((365 - i * 365 ~/ (100 * scale)), 11, i % 60),
          title: 'Story $i: ${_places[i % _places.length]}',
          text:
              'We walked to ${_places[i % _places.length]} and met '
              '${_names[i % _names.length]}. It rained, then the sun came '
              'out, and we laughed about it all the way home.',
          who: _names[i % _names.length],
          where: _places[i % _places.length],
          skipped: i % 30 == 0,
        ),
    ];
    // About one every three days, oldest first as the store keeps them,
    // the newest yesterday.
    final photoCount = 120 * scale;
    dailyPhotos = [
      for (var i = 0; i < photoCount; i++)
        DailyPhoto(
          id: 'd$i',
          takenOn: DateTime(
            now.year,
            now.month,
            now.day - 1 - (photoCount - 1 - i) * 3 ~/ scale,
          ),
          imagePath: 'photos/daily_$i.jpg',
          note: 'A robin on the fence, number $i',
          resting: i % 40 == 0,
        ),
    ];
    sessions = [for (var i = 0; i < 1000 * scale; i++) _session(i)]
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    habits = [
      for (var w = 0; w < 52 * scale; w++)
        for (var h = 0; h < 3 + w % 3; h++)
          PlannedHabit(
            weekStart: HabitStore.weekStartOf(
              DateTime(now.year, now.month, now.day - 7 * w),
            ),
            habitId: habitSuggestions[(w + h * 3) % habitSuggestions.length].id,
            timesDone: r.nextInt(4),
          ),
    ];
    final ids = RecallStore.cardIdsFor(
      memories,
      stories,
      dailyPhotos: dailyPhotos,
      now: now,
    );
    final schedule = const ReviewSchedule();
    final today = ReviewSchedule.dayOf(now);
    cards = [
      for (final (i, id) in ids.indexed)
        if (i % 5 == 4)
          CardState.fresh(id)
        else
          () {
            final step = r.nextInt(schedule.intervalDays.length);
            final last = ReviewSchedule.addDays(today, -1 - r.nextInt(70));
            return CardState(
              cardId: id,
              step: step,
              dueDate: ReviewSchedule.addDays(
                last,
                schedule.intervalDays[step],
              ),
              lastRating: RecallRating.values[r.nextInt(3)],
              firstSeen: ReviewSchedule.addDays(last, -r.nextInt(200)),
              lastSeen: last,
            );
          }(),
    ];
  }

  Duration _rt(int baseMs) =>
      Duration(microseconds: (baseMs + _random.nextInt(300) - 150) * 1000);

  TaskSession _session(int i) {
    final r = _random;
    final taskId = yearTaskIds[i % yearTaskIds.length];
    // Spread over the year, the last few today.
    final daysAgo = (1000 * scale - 1 - i) * 365 ~/ (1000 * scale);
    final startedAt = _daysAgo(daysAgo, 8 + i % 12, i % 60);
    List<Trial> trials;
    var domain = CognitiveDomain.attention;
    switch (taskId) {
      case SpeedTask.taskId:
        domain = CognitiveDomain.processingSpeed;
        trials = [
          for (var t = 0; t < 20; t++) _speedTrial(1 + (i ~/ 200) % 3, t),
        ];
      case ReactionTimeTask.taskId:
        domain = CognitiveDomain.processingSpeed;
        trials = [
          for (var t = 0; t < 10; t++)
            Trial(correct: r.nextDouble() > 0.05, reactionTime: _rt(420)),
        ];
      case StroopTask.taskId:
        domain = CognitiveDomain.executiveFunction;
        trials = [
          for (var t = 0; t < 24; t++)
            Trial(
              correct: r.nextDouble() > 0.1,
              reactionTime: _rt(t.isEven ? 900 : 1100),
              condition: t.isEven ? 'congruent' : 'incongruent',
            ),
        ];
      case NBackTask.taskId:
        domain = CognitiveDomain.workingMemory;
        trials = [
          for (var t = 0; t < 20; t++)
            Trial(
              correct: r.nextDouble() > 0.15,
              reactionTime: _rt(800),
              condition: t % 3 == 0 ? 'target' : 'nontarget',
            ),
        ];
      case 'challenge_switching':
        domain = CognitiveDomain.executiveFunction;
        trials = [
          for (var t = 0; t < 16; t++)
            Trial(
              correct: r.nextDouble() > 0.1,
              reactionTime: _rt(t.isEven ? 1300 : 1100),
              condition: t == 0
                  ? SwitchingCondition.start
                  : t.isEven
                  ? SwitchingCondition.switchTrial
                  : SwitchingCondition.repeat,
            ),
        ];
      case 'challenge_maths' || 'challenge_patterns' || 'challenge_words':
        domain = CognitiveDomain.executiveFunction;
        trials = [
          for (var t = 0; t < 8; t++)
            Trial(
              correct: r.nextDouble() > 0.2,
              reactionTime: _rt(4000),
              condition: 'kind_${t % 3}',
            ),
        ];
      case 'recall_cards':
        domain = CognitiveDomain.episodicMemory;
        trials = [
          for (var t = 0; t < 12; t++)
            Trial(
              correct: r.nextDouble() > 0.3,
              condition: RecallRating.values[r.nextInt(3)].name,
            ),
        ];
      default: // memory_lane, story_recall
        domain = CognitiveDomain.episodicMemory;
        trials = [
          for (var t = 0; t < 5; t++)
            Trial(correct: r.nextDouble() > 0.25, reactionTime: _rt(3500)),
        ];
    }
    return TaskSession(
      taskId: taskId,
      domain: domain,
      startedAt: startedAt,
      trials: trials,
    );
  }

  Trial _speedTrial(int stage, int t) {
    final r = _random;
    final pics = SpeedPicture.distinct;
    final a = pics[r.nextInt(pics.length)];
    final b =
        pics[(pics.indexOf(a) + 1 + r.nextInt(pics.length - 1)) % pics.length];
    final position = stage > 1 ? r.nextInt(8) : null;
    final frames = 4 + r.nextInt(20);
    final trial = SpeedTrial(
      stage: stage,
      centre: a,
      options: [a, b],
      outerPosition: position,
      distractors: stage > 2,
      displayMs: frames * msPer60HzFrame,
      displayFrames: frames,
      frameInterval: const Duration(microseconds: 16667),
      measuredFrames: frames,
      measuredDuration: Duration(microseconds: frames * 16667),
      centreAnswer: r.nextDouble() > 0.2 ? a : b,
      positionAnswer: position == null
          ? null
          : (r.nextDouble() > 0.2 ? position : (position + 1) % 8),
    );
    return trial.toTrial();
  }

  /// Everything saved as the app saves it, under the stores' keys.
  Map<String, String> savedValues() => {
    'memories.v1': jsonEncode([for (final m in memories) m.toJson()]),
    'stories.v1': jsonEncode([for (final s in stories) s.toJson()]),
    'daily_photos.v1': jsonEncode([for (final p in dailyPhotos) p.toJson()]),
    'sessions.v1': jsonEncode([for (final s in sessions) s.toJson()]),
    'habits.v1': jsonEncode([for (final h in habits) h.toJson()]),
    'recall.v1': jsonEncode([for (final c in cards) c.toJson()]),
  };

  /// A store holding [savedValues].
  InMemoryStore savedStore() => InMemoryStore(savedValues());
}

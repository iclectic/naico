import 'dart:math';

import 'package:cognikit/cognikit.dart';

import 'family_memory.dart';
import 'habit_store.dart';
import 'story.dart';

/// Sample family so the app is playable on first launch. Replace with
/// onboarding where family members add their own memories.
const demoMemories = [
  FamilyMemory(
    id: 'm1',
    personName: 'Amara',
    relationship: 'your granddaughter',
    place: 'Brighton beach',
    year: 2019,
    caption: 'Amara built her first sandcastle and named it "Grandma Castle".',
    addedBy: 'Tunde',
    scene: MemoryScene.beach,
  ),
  FamilyMemory(
    id: 'm2',
    personName: 'Tunde',
    relationship: 'your son',
    place: 'Lagos',
    year: 1998,
    caption:
        'Tunde\'s graduation day. You cooked jollof rice for forty people.',
    addedBy: 'Tunde',
    scene: MemoryScene.school,
  ),
  FamilyMemory(
    id: 'm3',
    personName: 'Grace',
    relationship: 'your sister',
    place: 'the back garden',
    year: 2005,
    caption: 'Grace planted the rose bush that still flowers every June.',
    addedBy: 'Amara',
    scene: MemoryScene.garden,
  ),
  FamilyMemory(
    id: 'm4',
    personName: 'Samuel',
    relationship: 'your husband',
    place: 'Paris',
    year: 1984,
    caption:
        'Your first trip abroad together. Samuel got lost finding the hotel.',
    addedBy: 'Grace',
    scene: MemoryScene.travel,
  ),
  FamilyMemory(
    id: 'm5',
    personName: 'Amara',
    relationship: 'your granddaughter',
    place: 'your living room',
    year: 2023,
    caption: 'Amara\'s 10th birthday. She asked for a book, not a toy.',
    addedBy: 'Tunde',
    scene: MemoryScene.party,
  ),
];

/// Stories "told" over the past few days, so Story Recall is playable.
List<Story> demoStories({DateTime? now}) {
  final n = now ?? DateTime.now();
  DateTime daysAgo(int d) => DateTime(n.year, n.month, n.day - d, 11);
  return [
    Story(
      id: 's1',
      toldAt: daysAgo(4),
      title: 'The church harvest',
      text:
          'We carried yams and pineapples to the front. The choir sang the '
          'song my mother loved, and I cried a little.',
      who: 'Grace',
      where: 'St Peter\'s church',
    ),
    Story(
      id: 's2',
      toldAt: daysAgo(2),
      title: 'Learning to drive',
      text:
          'Samuel taught me in his blue Peugeot. I stalled it eleven times '
          'and he never once raised his voice.',
      who: 'Samuel',
      where: 'the old airport road',
    ),
    Story(
      id: 's3',
      toldAt: daysAgo(1),
      title: 'Video call with Amara',
      text:
          'Amara showed me her science project about bees. She knows more '
          'than I ever did!',
      who: 'Amara',
      where: 'my kitchen table',
    ),
  ];
}

/// Synthetic history covering the last [days] days, so the Trends screen has
/// something to show. Clearly labelled as demo data in the UI.
List<TaskSession> demoHistory({int days = 21, int seed = 42}) {
  final random = Random(seed);
  final now = DateTime.now();
  final sessions = <TaskSession>[];

  Duration rt(int baseMs) =>
      Duration(milliseconds: baseMs + random.nextInt(120) - 60);

  for (var d = days; d >= 1; d--) {
    final day = DateTime(now.year, now.month, now.day - d, 10);
    sessions.add(
      TaskSession(
        taskId: ReactionTimeTask.taskId,
        domain: CognitiveDomain.processingSpeed,
        startedAt: day,
        // Slight practice effect: a little faster over time.
        trials: [
          for (var i = 0; i < 8; i++)
            Trial(
              correct: random.nextDouble() > 0.05,
              reactionTime: rt(420 - d),
            ),
        ],
      ),
    );
    sessions.add(
      TaskSession(
        taskId: 'memory_lane',
        domain: CognitiveDomain.episodicMemory,
        startedAt: day.add(const Duration(minutes: 5)),
        trials: [
          for (var i = 0; i < 5; i++)
            Trial(correct: random.nextDouble() > 0.25, reactionTime: rt(3500)),
        ],
      ),
    );
    if (d.isEven) {
      sessions.add(
        TaskSession(
          taskId: StroopTask.taskId,
          domain: CognitiveDomain.executiveFunction,
          startedAt: day.add(const Duration(minutes: 10)),
          trials: [
            for (var i = 0; i < 12; i++)
              Trial(
                correct: random.nextDouble() > 0.1,
                reactionTime: rt(i.isEven ? 900 : 1100),
                condition: i.isEven ? 'congruent' : 'incongruent',
              ),
          ],
        ),
      );
    }
  }
  return sessions;
}

/// A sample weekly plan for this week, partly done.
List<PlannedHabit> demoHabits({DateTime? now}) {
  final start = HabitStore.weekStartOf(now ?? DateTime.now());
  return [
    PlannedHabit(weekStart: start, habitId: 'move.walk', timesDone: 2),
    PlannedHabit(weekStart: start, habitId: 'learn.new', timesDone: 1),
    PlannedHabit(weekStart: start, habitId: 'connect.call', timesDone: 2),
    PlannedHabit(weekStart: start, habitId: 'check.eyes'),
  ];
}

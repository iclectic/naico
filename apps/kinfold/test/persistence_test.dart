import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';

void main() {
  test('everything survives a restart', () {
    final store = InMemoryStore();
    MemoryRepository(store: store).addAll(demoMemories);
    StoryRepository(store: store).addAll(demoStories());
    Profile(store: store).setName('Ada');
    ProgressStore(store: store).add(
      TaskSession(
        taskId: 'reaction_time',
        domain: CognitiveDomain.processingSpeed,
        startedAt: DateTime(2026, 12, 24, 9),
        trials: const [
          Trial(correct: true, reactionTime: Duration(milliseconds: 350)),
        ],
      ),
    );

    // "Restart": new objects reading the same storage.
    final memories = MemoryRepository(store: store);
    expect(memories.memories, hasLength(demoMemories.length));
    expect(memories.memories.first.caption, demoMemories.first.caption);
    expect(memories.memories.first.scene, demoMemories.first.scene);
    expect(StoryRepository(store: store).stories.last.who, 'Amara');
    expect(Profile(store: store).name, 'Ada');
    final session = ProgressStore(store: store).sessions.single;
    expect(
      session.trials.single.reactionTime,
      const Duration(milliseconds: 350),
    );
  });

  test('saved data wins over initial seed data', () {
    final store = InMemoryStore();
    MemoryRepository(store: store).add(demoMemories.first);
    final reloaded = MemoryRepository(store: store, initial: demoMemories);
    expect(reloaded.memories, hasLength(1));
  });

  test('unreadable data is kept aside, not lost', () {
    final store = InMemoryStore({'memories.v1': 'not json'});
    final repo = MemoryRepository(store: store);
    expect(repo.memories, isEmpty);
    expect(store.read('memories.v1.unreadable'), 'not json');
  });

  test('streak counts consecutive days', () {
    TaskSession on(DateTime d) => TaskSession(
      taskId: 't',
      domain: CognitiveDomain.attention,
      startedAt: d,
      trials: const [],
    );
    final now = DateTime(2026, 12, 24, 18);
    final progress = ProgressStore(
      initial: [
        on(DateTime(2026, 12, 20)),
        on(DateTime(2026, 12, 22)),
        on(DateTime(2026, 12, 23)),
        on(DateTime(2026, 12, 24, 8)),
      ],
    );
    expect(progress.streakDays(now: now), 3);
    // A day not yet played does not break yesterday's streak.
    expect(progress.streakDays(now: DateTime(2026, 12, 25, 9)), 3);
    expect(progress.streakDays(now: DateTime(2026, 12, 27)), 0);
  });
}

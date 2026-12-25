import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Storage that fails every write, as when the device is full.
class _FailingStore implements KeyValueStore {
  int attempts = 0;

  @override
  String? read(String key) => null;

  @override
  Future<void> write(String key, String value) async {
    attempts++;
    throw StateError('disk full');
  }

  @override
  Future<void> clear() async {}

  @override
  Iterable<String> get keys => const [];
}

/// Storage whose writes finish in reverse order, to check saves stay ordered.
class _SlowStore extends InMemoryStore {
  var _delay = 50;

  @override
  Future<void> write(String key, String value) async {
    _delay = _delay ~/ 2;
    await Future<void>.delayed(Duration(milliseconds: _delay));
    await super.write(key, value);
  }
}

TaskSession _session(DateTime startedAt, {String domain = 'attention'}) =>
    TaskSession.fromJson({
      'taskId': 'reaction_time',
      'domain': domain,
      'startedAt': startedAt.toIso8601String(),
      'trials': <Object?>[],
    });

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

  test(
    'takeWhere and restore put items back in their places, and save',
    () async {
      final store = InMemoryStore();
      final memories = MemoryRepository(store: store, initial: demoMemories);
      final ids = memories.memories.map((m) => m.id).toList();
      final taken = memories.takeWhere((m) => m.id == ids[0] || m.id == ids[2]);
      expect(taken.map((t) => t.$1), [0, 2]);
      expect(memories.memories.map((m) => m.id), [ids[1], ...ids.skip(3)]);

      memories.restore(taken);
      expect(memories.memories.map((m) => m.id), ids);
      await memories.saved;
      expect(MemoryRepository(store: store).memories.map((m) => m.id), ids);
      // Nothing matched: nothing taken, nothing to put back.
      expect(memories.takeWhere((m) => m.id == 'none'), isEmpty);
    },
  );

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

  test('days played are counted per week, Monday to Sunday', () {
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
    // Kinfold counts days in the week, never a run of days in a row.
    expect(progress.daysPlayedThisWeek(now: now), 3);
    expect(progress.daysPlayedLastWeek(now: now), 1);
    expect(progress.daysPlayedThisWeek(now: DateTime(2026, 12, 28)), 0);
  });

  test('a failed save is logged, not thrown', () async {
    final store = _FailingStore();
    final progress = ProgressStore(store: store)
      ..add(_session(DateTime(2026, 12, 24)));
    await progress.saved;
    expect(store.attempts, 1);
    // The change is still visible in the app.
    expect(progress.sessions, hasLength(1));

    final profile = Profile(store: store)..setName('Ada');
    await Future<void>.delayed(Duration.zero);
    expect(profile.name, 'Ada');
  });

  test('saves land in the order they were made', () async {
    final store = _SlowStore();
    final repo = MemoryRepository(store: store)
      ..add(demoMemories[0])
      ..add(demoMemories[1]);
    await repo.saved;
    expect(MemoryRepository(store: store).memories, hasLength(2));
  });

  test('one unreadable record does not lose the others', () async {
    final good = _session(DateTime(2026, 12, 24)).toJson();
    final raw = jsonEncode([
      good,
      {'taskId': 'broken'},
    ]);
    final store = InMemoryStore({'sessions.v1': raw});
    final progress = ProgressStore(store: store);
    await progress.saved;
    expect(progress.sessions, hasLength(1));
    expect(store.read('sessions.v1.unreadable'), raw);
  });

  test('an earlier unreadable copy is never overwritten', () async {
    final store = InMemoryStore({
      'memories.v1': 'not json',
      'memories.v1.unreadable': 'older copy',
    });
    final repo = MemoryRepository(store: store);
    await repo.saved;
    expect(store.read('memories.v1.unreadable'), 'older copy');
  });

  test(
    'the same damaged data is kept aside once, however often it is read',
    () async {
      final store = InMemoryStore({'stories.v1': '[oops'});
      for (var i = 0; i < 3; i++) {
        await StoryRepository(store: store).saved;
      }
      expect(store.keys.toSet(), {'stories.v1', 'stories.v1.unreadable'});

      // Damaged differently later: one more copy, also kept only once.
      await store.write('stories.v1', '[oops again');
      for (var i = 0; i < 3; i++) {
        await StoryRepository(store: store).saved;
      }
      final copies = store.keys.where((k) => k.contains('.unreadable'));
      expect(copies, hasLength(2));
      expect([
        for (final k in copies) store.read(k),
      ], unorderedEquals(['[oops', '[oops again']));
    },
  );

  test('Copy my data includes data kept aside as unreadable', () async {
    const damaged = '[{"id": "s1", "title": "Lunch with Grace"';
    final store = InMemoryStore({'stories.v1': damaged});
    final stories = StoryRepository(store: store);
    await stories.saved;
    final scope = AppScope(
      memories: MemoryRepository(store: store),
      progress: ProgressStore(store: store),
      stories: stories,
      profile: Profile(store: store),
      store: store,
      child: const SizedBox(),
    );
    final export =
        jsonDecode(YourDataScreen.exportJson(scope)) as Map<String, Object?>;
    expect(export['unreadable'], {'stories.v1.unreadable': damaged});
  });

  test('a session from an unknown domain is still kept', () {
    final store = InMemoryStore({
      'sessions.v1': jsonEncode([
        _session(DateTime(2026, 12, 24)).toJson()..['domain'] = 'language',
      ]),
    });
    expect(ProgressStore(store: store).sessions, hasLength(1));
  });

  test('saved sessions are sorted oldest first on load', () {
    final store = InMemoryStore({
      'sessions.v1': jsonEncode([
        _session(DateTime(2026, 12, 24)).toJson(),
        _session(DateTime(2026, 12, 20)).toJson(),
      ]),
    });
    final sessions = ProgressStore(store: store).sessions;
    expect(sessions.first.startedAt, DateTime(2026, 12, 20));
  });

  test('removing nothing does not save or notify', () async {
    final store = InMemoryStore();
    final repo = MemoryRepository(store: store, initial: demoMemories);
    await repo.saved;
    var notified = 0;
    repo.addListener(() => notified++);
    repo.remove('no-such-id');
    expect(notified, 0);
  });
}

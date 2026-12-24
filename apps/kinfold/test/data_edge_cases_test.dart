import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';

TaskSession _session(String taskId, DateTime at) => TaskSession(
  taskId: taskId,
  domain: CognitiveDomain.attention,
  startedAt: at,
  trials: const [],
);

Story _story(String id, DateTime at) => Story(
  id: id,
  toldAt: at,
  title: 'T$id',
  text: 'text',
  who: 'Grace',
  where: 'home',
);

void main() {
  group('PersistedList', () {
    test('add, addAll, removeWhere save JSON and notify each time', () async {
      final store = InMemoryStore();
      final repo = MemoryRepository(store: store);
      var notified = 0;
      repo.addListener(() => notified++);

      repo.add(demoMemories[0]);
      repo.addAll(demoMemories.skip(1).take(2));
      expect(notified, 2);
      expect(repo.memories.map((m) => m.id), ['m1', 'm2', 'm3']);

      repo.removeWhere((m) => m.id == 'm2');
      expect(notified, 3);
      await repo.saved;
      final saved = jsonDecode(store.read('memories.v1')!) as List<Object?>;
      expect([for (final m in saved) (m! as Map)['id']], ['m1', 'm3']);
    });

    test('addAll with nothing still saves an empty list', () async {
      final store = InMemoryStore();
      final repo = MemoryRepository(store: store)..addAll(const []);
      await repo.saved;
      expect(store.read('memories.v1'), '[]');
    });

    test('remove deletes only the matching id; unknown ids are harmless', () {
      final repo = MemoryRepository(initial: demoMemories);
      repo.remove('m3');
      expect(repo.memories.map((m) => m.id), isNot(contains('m3')));
      expect(repo.memories, hasLength(demoMemories.length - 1));
      repo.remove('does-not-exist');
      expect(repo.memories, hasLength(demoMemories.length - 1));
    });

    test('items cannot be changed from outside', () {
      final repo = MemoryRepository(initial: demoMemories);
      expect(() => repo.items.add(demoMemories.first), throwsUnsupportedError);
      expect(() => repo.memories.clear(), throwsUnsupportedError);
    });

    test('initial seed list is copied, not shared', () {
      final seed = [...demoMemories];
      final repo = MemoryRepository(initial: seed);
      seed.clear();
      expect(repo.memories, hasLength(demoMemories.length));
    });

    test('initial seed data is not written until something changes', () {
      final store = InMemoryStore();
      MemoryRepository(store: store, initial: demoMemories);
      expect(store.read('memories.v1'), isNull);
    });

    for (final (name, corrupt) in [
      ('a JSON object instead of a list', '{"id": "m1"}'),
      ('a list with a null item', '[null]'),
      ('an item missing required fields', '[{"id": "m1"}]'),
      ('an item with a wrongly typed field', '[{"id": 1}]'),
      ('truncated JSON', '[{"id": "m1", "personName": "Am'),
      ('an empty string', ''),
    ]) {
      test('corrupt data ($name) is skipped and backed up', () async {
        final store = InMemoryStore({'memories.v1': corrupt});
        final repo = MemoryRepository(store: store, initial: demoMemories);
        // Saved data exists, so the seed is not used; nothing readable is
        // left.
        expect(repo.memories, isEmpty);
        await repo.saved;
        expect(store.read('memories.v1.unreadable'), corrupt);
        // The unreadable copy survives later saves of the main key.
        repo.add(demoMemories.first);
        await repo.saved;
        expect(store.read('memories.v1.unreadable'), corrupt);
      });
    }

    test(
      'one bad story is skipped, the rest kept, and a backup made',
      () async {
        final good = jsonEncode(_story('a', DateTime(2026, 1, 1)).toJson());
        final raw = '[$good, {"id": "b", "toldAt": "not a date"}]';
        final store = InMemoryStore({'stories.v1': raw});
        final repo = StoryRepository(store: store);
        expect(repo.stories.map((s) => s.id), ['a']);
        await repo.saved;
        expect(store.read('stories.v1.unreadable'), raw);
      },
    );
  });

  group('JSON models', () {
    test('FamilyMemory defaults unknown or missing scene to home', () {
      final json = demoMemories.first.toJson()..['scene'] = 'volcano';
      expect(FamilyMemory.fromJson(json).scene, MemoryScene.home);
      expect(
        FamilyMemory.fromJson(json..remove('scene')).scene,
        MemoryScene.home,
      );
    });

    test('FamilyMemory keeps imagePath and allows it to be missing', () {
      const withPhoto = FamilyMemory(
        id: 'p',
        personName: 'A',
        relationship: 'r',
        place: 'p',
        year: 2000,
        caption: 'c',
        addedBy: 'b',
        imagePath: 'data:image/png;base64,AA==',
      );
      expect(
        FamilyMemory.fromJson(withPhoto.toJson()).imagePath,
        withPhoto.imagePath,
      );
      final json = withPhoto.toJson()..remove('imagePath');
      expect(FamilyMemory.fromJson(json).imagePath, isNull);
    });

    test('FamilyMemory rejects a year stored as text', () {
      final json = demoMemories.first.toJson()..['year'] = '2019';
      expect(() => FamilyMemory.fromJson(json), throwsA(isA<TypeError>()));
    });

    test('Story round trip and bad dates', () {
      final s = _story('x', DateTime(2026, 2, 28, 23, 59));
      final copy = Story.fromJson(s.toJson());
      expect(copy.toldAt, s.toldAt);
      expect(copy.title, s.title);
      expect(
        () => Story.fromJson(s.toJson()..['toldAt'] = '28/02/2026'),
        throwsFormatException,
      );
    });
  });

  group('Profile', () {
    test('trims, saves and notifies', () {
      final store = InMemoryStore();
      final profile = Profile(store: store);
      var notified = 0;
      profile.addListener(() => notified++);
      expect(profile.name, isNull);

      profile.setName('  Ada Obi  ');
      expect(profile.name, 'Ada Obi');
      expect(store.read('profile.name'), 'Ada Obi');
      expect(notified, 1);
      expect(Profile(store: store).name, 'Ada Obi');
    });

    test('a name given in code wins over the saved one', () {
      final store = InMemoryStore({'profile.name': 'Saved'});
      expect(Profile(store: store, name: 'Given').name, 'Given');
      expect(store.read('profile.name'), 'Saved');
    });
  });

  group('ProgressStore', () {
    test('initial sessions are sorted oldest first', () {
      final progress = ProgressStore(
        initial: [
          _session('a', DateTime(2026, 3, 2)),
          _session('b', DateTime(2026, 1, 5)),
          _session('a', DateTime(2026, 2, 1)),
        ],
      );
      expect(progress.sessions.map((s) => s.startedAt.month), [1, 2, 3]);
      expect(progress.sessionsFor('a'), hasLength(2));
      expect(progress.sessionsFor('zzz'), isEmpty);
    });

    test('playedToday is per task and per calendar day', () {
      final progress = ProgressStore(
        initial: [_session('stroop', DateTime(2026, 1, 31, 23, 59))],
      );
      expect(
        progress.playedToday('stroop', now: DateTime(2026, 1, 31, 0, 1)),
        isTrue,
      );
      expect(
        progress.playedToday('stroop', now: DateTime(2026, 2, 1, 0, 1)),
        isFalse,
      );
      // Same day number, different month.
      expect(
        progress.playedToday('stroop', now: DateTime(2026, 3, 31, 12)),
        isFalse,
      );
      expect(
        progress.playedToday('n_back', now: DateTime(2026, 1, 31, 12)),
        isFalse,
      );
    });

    test('playedToday across a year boundary', () {
      final progress = ProgressStore(
        initial: [_session('t', DateTime(2026, 12, 31, 22))],
      );
      expect(progress.playedToday('t', now: DateTime(2027, 1, 1, 1)), isFalse);
      expect(progress.playedToday('t', now: DateTime(2026, 12, 31)), isTrue);
    });

    test('sessions survive a restart in order', () async {
      final store = InMemoryStore();
      final first = ProgressStore(store: store)
        ..add(_session('b', DateTime(2026, 1, 2)))
        ..add(_session('a', DateTime(2026, 1, 1)));
      await first.saved;
      final reloaded = ProgressStore(store: store);
      expect(reloaded.sessions.map((s) => s.taskId), ['a', 'b']);
      expect(reloaded.isDemo, isFalse);
    });
  });

  group('StoryRepository.toldToday', () {
    test('compares calendar days, including month and year', () {
      final repo = StoryRepository(
        initial: [_story('a', DateTime(2026, 1, 31, 23, 30))],
      );
      expect(repo.toldToday(now: DateTime(2026, 1, 31, 8)), isTrue);
      expect(repo.toldToday(now: DateTime(2026, 2, 1, 0, 10)), isFalse);
      expect(repo.toldToday(now: DateTime(2026, 3, 31, 8)), isFalse);
      expect(repo.toldToday(now: DateTime(2027, 1, 31, 8)), isFalse);
      expect(StoryRepository().toldToday(), isFalse);
    });
  });
}

/// Timings with a year of daily use (see fixtures/year_of_use.dart).
///
/// Run `flutter test test/performance_test.dart` to see the numbers, printed
/// as `perf:` lines. Tests run in debug mode, so real devices in release
/// mode are faster.
///
/// The limits are deliberately generous, several times what was measured,
/// so a busy CI machine does not fail them. What they catch is work that
/// grows faster than the data: most checks compare a year's data with four
/// years' worth, where work that grows with the square of the data would
/// take 16 times as long.
library;

import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/games/game_catalog.dart';
import 'package:kinfold/features/games/games_screen.dart';
import 'package:kinfold/features/home/home_screen.dart';
import 'package:kinfold/features/my_week/my_week_screen.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';
import 'package:kinfold/features/trends/trends_screen.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'fixtures/year_of_use.dart';

const _ms = 1000;

/// Fastest time of [runs] calls of [body], in microseconds, after
/// [warmUp] untimed calls. Other work on the machine only ever adds time,
/// so the fastest run is the steadiest measure on a busy computer.
int _fastest(void Function() body, {int runs = 5, int warmUp = 2}) {
  for (var i = 0; i < warmUp; i++) {
    body();
  }
  final times = <int>[];
  for (var i = 0; i < runs; i++) {
    final watch = Stopwatch()..start();
    body();
    times.add(watch.elapsedMicroseconds);
  }
  times.sort();
  return times.first;
}

/// Like [_fastest], for asynchronous work such as pumping widgets.
Future<int> _fastestAsync(
  Future<void> Function() body, {
  int runs = 7,
  int warmUp = 3,
}) async {
  for (var i = 0; i < warmUp; i++) {
    await body();
  }
  final times = <int>[];
  for (var i = 0; i < runs; i++) {
    final watch = Stopwatch()..start();
    await body();
    times.add(watch.elapsedMicroseconds);
  }
  times.sort();
  return times.first;
}

String _fmt(int micros) => '${(micros / _ms).toStringAsFixed(2)} ms';

void _report(String what, int micros) =>
    debugPrint('perf: ${what.padRight(48)} ${_fmt(micros)}');

/// Reports a year (t1) against four years (t4) and checks that four
/// times the data takes at most [factor] times as long, plus [slack] for
/// timer noise on very short work.
///
/// Work that allocates a lot (decoding, exporting) slows down more than
/// the data grows, as the heap grows too, so its growth is only reported:
/// pass a null [factor].
void _expectGrowth(
  String what,
  int t1,
  int t4, {
  double? factor = 8,
  int slack = 5 * _ms,
}) {
  debugPrint(
    'perf: ${'x4/x1 $what'.padRight(48)} ${_fmt(t1)} -> ${_fmt(t4)} '
    '(${(t4 / t1).toStringAsFixed(1)}x)',
  );
  if (factor == null) return;
  expect(
    t4,
    lessThan(t1 * factor + slack),
    reason: '$what grew from ${_fmt(t1)} to ${_fmt(t4)} with 4x the data',
  );
}

typedef _Stores = ({
  MemoryRepository memories,
  StoryRepository stories,
  DailyPhotoStore daily,
  ProgressStore progress,
  HabitStore habits,
  RecallStore recall,
});

/// Every store, read from [saved].
_Stores _open(KeyValueStore saved) => (
  memories: MemoryRepository(store: saved),
  stories: StoryRepository(store: saved),
  daily: DailyPhotoStore(store: saved),
  progress: ProgressStore(store: saved),
  habits: HabitStore(store: saved),
  recall: RecallStore(store: saved),
);

final _profile = Profile(name: 'Ngozi');

AppScope _scope(_Stores s, Widget child, {KeyValueStore? store}) => AppScope(
  memories: s.memories,
  stories: s.stories,
  dailyPhotos: s.daily,
  progress: s.progress,
  habits: s.habits,
  recall: s.recall,
  profile: _profile,
  store: store,
  child: child,
);

/// A copy of [session] that is a new object, as a newly finished exercise
/// would be.
TaskSession _fresh(TaskSession session) => TaskSession.fromJson(
  jsonDecode(jsonEncode(session.toJson())) as Map<String, Object?>,
);

/// Every Progress card's scores, as the Progress tab works them out.
void _progressScores(ProgressStore progress) {
  for (final game in gameCatalog.where((g) => g.inProgress)) {
    [
      for (final s in progress.sessionsFor(game.taskId))
        ?game.metric.scoreOf(s),
    ];
  }
}

void main() {
  final year = YearOfUse();
  final big = YearOfUse(scale: 4);

  test('the fixture is the size of a year of daily use', () {
    expect(year.memories, hasLength(300));
    expect(year.stories, hasLength(100));
    expect(year.dailyPhotos, hasLength(120));
    expect(year.sessions, hasLength(1000));
    expect(year.habits.map((h) => h.weekStart).toSet(), hasLength(52));
    expect(year.cards.length, greaterThan(600));
    expect(year.sessions.map((s) => s.taskId).toSet(), yearTaskIds.toSet());
    expect(big.sessions, hasLength(4000));
  });

  group('data', () {
    final saved = year.savedValues();
    final bigSaved = big.savedValues();

    test('start-up: reading each store', () {
      for (final key in saved.keys) {
        debugPrint(
          'perf: size of $key: ${(saved[key]!.length / 1024).round()} KB',
        );
      }
      final store = InMemoryStore(saved);
      _report(
        'decode memories',
        _fastest(() => MemoryRepository(store: store)),
      );
      _report('decode stories', _fastest(() => StoryRepository(store: store)));
      _report(
        'decode daily photos',
        _fastest(() => DailyPhotoStore(store: store)),
      );
      _report('decode sessions', _fastest(() => ProgressStore(store: store)));
      _report('decode habits', _fastest(() => HabitStore(store: store)));
      _report('decode recall cards', _fastest(() => RecallStore(store: store)));
      final all = _fastest(() => _open(store));
      _report('decode everything', all);
      expect(all, lessThan(300 * _ms));

      final bigStore = InMemoryStore(bigSaved);
      _expectGrowth(
        'decode everything',
        all,
        _fastest(() => _open(bigStore)),
        factor: null,
      );
    });

    test('saving after one small change', () {
      final s = _open(InMemoryStore(saved));
      final b = _open(InMemoryStore(bigSaved));
      final newSessions = [
        for (var i = 0; i < 20; i++) _fresh(year.sessions.last),
      ];
      var next = 0;
      final addOne = _fastest(() => s.progress.add(newSessions[next++]));
      _report('save: add one session', addOne);
      expect(addOne, lessThan(50 * _ms));

      final card = s.recall.cards.first.cardId;
      final rate = _fastest(
        () => s.recall.rate(card, RecallRating.gotIt, year.now),
      );
      _report('save: rate one recall card', rate);
      expect(rate, lessThan(25 * _ms));

      void markAndUndo(HabitStore habits) {
        final h = habits.thisWeek(now: year.now).first;
        habits
          ..markDone(h.habitId, now: year.now)
          ..undo(h.habitId, now: year.now);
      }

      final habit = _fastest(() => markAndUndo(s.habits));
      _report('save: mark one habit done and undo', habit);
      expect(habit, lessThan(25 * _ms));

      // Saving reuses each unchanged item's JSON; joining the text still
      // grows with the data. caching_test.dart checks that only the new
      // item is encoded.
      next = 0;
      final addOneBig = _fastest(() => b.progress.add(newSessions[next++]));
      _expectGrowth(
        'add one session (save)',
        addOne,
        addOneBig,
        slack: 20 * _ms,
      );
    });

    test('recall: sync and pickToday', () {
      int sync(_Stores s, YearOfUse y) => _fastest(
        () => s.recall.sync(
          s.memories.memories,
          s.stories.stories,
          dailyPhotos: s.daily.photos,
          now: y.now,
        ),
      );
      final s = _open(InMemoryStore(saved));
      final b = _open(InMemoryStore(bigSaved));
      final sync1 = sync(s, year);
      _report('RecallStore.sync (nothing to change)', sync1);
      expect(sync1, lessThan(25 * _ms));
      _expectGrowth('RecallStore.sync', sync1, sync(b, big));

      final today1 = _fastest(() => s.recall.today(year.now));
      _report('RecallStore.today (pickToday)', today1);
      expect(today1, lessThan(25 * _ms));
      _expectGrowth(
        'RecallStore.today',
        today1,
        _fastest(() => b.recall.today(big.now)),
      );
    });

    test('progress: scores, playedToday and weekly counts', () {
      final s = _open(InMemoryStore(saved));
      final b = _open(InMemoryStore(bigSaved));

      // The first time, every score is worked out; after that they are
      // remembered. Fresh copies of the sessions measure the first time.
      int firstTime(KeyValueStore Function() saved) =>
          _fastest(() => _progressScores(ProgressStore(store: saved())));
      final firstStore = InMemoryStore(saved);
      final firstBigStore = InMemoryStore(bigSaved);
      final first = firstTime(() => firstStore);
      _report('Progress scores, first time (includes decode)', first);
      _report(
        'Progress scores, first time, without decode',
        first - _fastest(() => ProgressStore(store: firstStore)),
      );
      _expectGrowth(
        'Progress scores, first time',
        first,
        firstTime(() => firstBigStore),
        factor: null,
      );

      final again = _fastest(() => _progressScores(s.progress));
      _report('Progress scores, again', again);
      expect(again, lessThan(25 * _ms));
      _expectGrowth(
        'Progress scores, again',
        again,
        _fastest(() => _progressScores(b.progress)),
      );

      void allPlayedToday(ProgressStore p) {
        for (final game in gameCatalog) {
          playedToday(p, game);
        }
      }

      final played = _fastest(() => allPlayedToday(s.progress));
      _report('playedToday for every exercise card', played);
      expect(played, lessThan(10 * _ms));
      _expectGrowth(
        'playedToday, every card',
        played,
        _fastest(() => allPlayedToday(b.progress)),
        factor: 3,
      );

      final weeks = _fastest(() {
        s.progress
          ..daysPlayedThisWeek()
          ..daysPlayedLastWeek();
      });
      _report('days played this week and last', weeks);
      expect(weeks, lessThan(10 * _ms));
    });

    test('export', () {
      final store = InMemoryStore(saved);
      final scope = _scope(_open(store), const SizedBox(), store: store);
      final export = _fastest(() => YourDataScreen.exportJson(scope), runs: 3);
      _report('YourDataScreen.exportJson', export);
      expect(export, lessThan(400 * _ms));

      final bigStore = InMemoryStore(bigSaved);
      final bigScope = _scope(
        _open(bigStore),
        const SizedBox(),
        store: bigStore,
      );
      _expectGrowth(
        'export',
        export,
        _fastest(() => YourDataScreen.exportJson(bigScope), runs: 3),
        factor: null,
      );
    });
  });

  group('screens', () {
    /// Builds [screen] from scratch, again and again, with no data, a
    /// year's and four years' worth, and reports each.
    Future<void> measure(
      WidgetTester tester,
      String what,
      Widget screen, {
      int limit = 400 * _ms,
    }) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      Future<int> time(_Stores stores) async {
        Widget app() => _scope(
          stores,
          MaterialApp(
            home: Scaffold(
              // A new key each time, so the screen is built from scratch
              // while the app around it stays.
              body: KeyedSubtree(key: UniqueKey(), child: screen),
            ),
          ),
        );
        final t = await _fastestAsync(() => tester.pumpWidget(app()));
        await tester.pumpWidget(const SizedBox());
        return t;
      }

      final empty = await time(_open(InMemoryStore()));
      final t1 = await time(_open(year.savedStore()));
      final t4 = await time(_open(big.savedStore()));
      _report('build: $what (no data)', empty);
      _report('build: $what (a year)', t1);
      expect(t1, lessThan(limit));
      _expectGrowth('build: $what', t1, t4, factor: 4, slack: 50 * _ms);
    }

    testWidgets('Today', (tester) async {
      await measure(tester, 'Today tab', const HomeScreen());
    });
    testWidgets('Exercises', (tester) async {
      await measure(tester, 'Exercises tab', const GamesScreen());
    });
    testWidgets('My week', (tester) async {
      await measure(tester, 'My week tab', const MyWeekScreen());
    });
    testWidgets('Progress', (tester) async {
      await measure(tester, 'Progress tab', const TrendsScreen());
    });
    testWidgets('Recall cards', (tester) async {
      await measure(
        tester,
        'Recall cards screen opening',
        RecallCardsScreen(clock: () => year.now),
      );
    });

    /// Times [change] and the rebuild after it, with a year's and four
    /// years' worth of data.
    Future<void> rebuild(
      WidgetTester tester,
      String what,
      Widget screen,
      void Function(_Stores, YearOfUse) change,
    ) async {
      Future<int> time(YearOfUse y) async {
        final stores = _open(y.savedStore());
        await tester.pumpWidget(
          _scope(stores, MaterialApp(home: Scaffold(body: screen))),
        );
        final t = await _fastestAsync(() async {
          change(stores, y);
          await tester.pump();
        });
        await tester.pumpWidget(const SizedBox());
        return t;
      }

      final t1 = await time(year);
      final t4 = await time(big);
      _report('rebuild: $what', t1);
      expect(t1, lessThan(250 * _ms));
      _expectGrowth('rebuild: $what', t1, t4, factor: 4, slack: 50 * _ms);
    }

    testWidgets('rebuilding Progress after a new session', (tester) async {
      await rebuild(
        tester,
        'Progress after a new session',
        const TrendsScreen(),
        (s, y) => s.progress.add(_fresh(y.sessions.last)),
      );
    });

    testWidgets('rebuilding Progress after a habit change', (tester) async {
      await rebuild(
        tester,
        'Progress after a habit done and undone',
        const TrendsScreen(),
        (s, y) {
          final h = s.habits.thisWeek().first;
          s.habits
            ..markDone(h.habitId)
            ..undo(h.habitId);
        },
      );
    });

    testWidgets('rebuilding Exercises after a new session', (tester) async {
      await rebuild(
        tester,
        'Exercises after a new session',
        const GamesScreen(),
        (s, y) => s.progress.add(_fresh(y.sessions.last)),
      );
    });
  });
}

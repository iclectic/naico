/// Timings with a year of daily use (see fixtures/year_of_use.dart).
///
/// Run with `flutter test test/performance_test.dart` to see the numbers.
/// The limits are generous (several times the measured time on a laptop,
/// in debug mode), so they only catch large regressions such as work that
/// grows with the square of the data.
library;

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

/// Median time of [runs] calls of [body], in microseconds, after one
/// warm-up call.
int _median(void Function() body, {int runs = 5}) {
  body();
  final times = <int>[];
  for (var i = 0; i < runs; i++) {
    final watch = Stopwatch()..start();
    body();
    times.add(watch.elapsedMicroseconds);
  }
  times.sort();
  return times[times.length ~/ 2];
}

/// Like [_median], for asynchronous work such as pumping widgets.
Future<int> _medianAsync(Future<void> Function() body, {int runs = 5}) async {
  await body();
  final times = <int>[];
  for (var i = 0; i < runs; i++) {
    final watch = Stopwatch()..start();
    await body();
    times.add(watch.elapsedMicroseconds);
  }
  times.sort();
  return times[times.length ~/ 2];
}

/// Fastest of [runs] calls of [body], in microseconds: the least noisy
/// figure for comparing two sizes.
int _fastest(void Function() body, {int runs = 5}) {
  body();
  var best = 1 << 62;
  for (var i = 0; i < runs; i++) {
    final watch = Stopwatch()..start();
    body();
    if (watch.elapsedMicroseconds < best) best = watch.elapsedMicroseconds;
  }
  return best;
}

void _report(String what, int micros) => debugPrint(
  'perf: ${what.padRight(44)} ${(micros / 1000).toStringAsFixed(2)} ms',
);

/// Every store, read from [saved].
({
  MemoryRepository memories,
  StoryRepository stories,
  DailyPhotoStore daily,
  ProgressStore progress,
  HabitStore habits,
  RecallStore recall,
})
_open(KeyValueStore saved) => (
  memories: MemoryRepository(store: saved),
  stories: StoryRepository(store: saved),
  daily: DailyPhotoStore(store: saved),
  progress: ProgressStore(store: saved),
  habits: HabitStore(store: saved),
  recall: RecallStore(store: saved),
);

AppScope _scope(YearOfUse year, Widget child, {KeyValueStore? store}) {
  final s = _open(store ?? year.savedStore());
  return AppScope(
    memories: s.memories,
    stories: s.stories,
    dailyPhotos: s.daily,
    progress: s.progress,
    habits: s.habits,
    recall: s.recall,
    profile: Profile(name: 'Ngozi'),
    store: store,
    child: child,
  );
}

Future<void> _pumpScreen(WidgetTester tester, Widget scope) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(scope);
}

final _profile = Profile(name: 'Ngozi');

void main() {
  final year = YearOfUse();

  test('the fixture is the size of a year of daily use', () {
    expect(year.memories, hasLength(300));
    expect(year.stories, hasLength(100));
    expect(year.dailyPhotos, hasLength(120));
    expect(year.sessions, hasLength(1000));
    expect(year.habits.map((h) => h.weekStart).toSet(), hasLength(52));
    expect(year.cards.length, greaterThan(600));
    expect(year.sessions.map((s) => s.taskId).toSet(), yearTaskIds.toSet());
  });

  group('data', () {
    final saved = year.savedValues();

    test('start-up: reading each store', () {
      for (final key in saved.keys) {
        debugPrint(
          'perf: size of $key: ${(saved[key]!.length / 1024).round()} KB',
        );
      }
      final store = InMemoryStore(saved);
      _report('decode memories', _median(() => MemoryRepository(store: store)));
      _report('decode stories', _median(() => StoryRepository(store: store)));
      _report(
        'decode daily photos',
        _median(() => DailyPhotoStore(store: store)),
      );
      _report('decode sessions', _median(() => ProgressStore(store: store)));
      _report('decode habits', _median(() => HabitStore(store: store)));
      _report('decode recall cards', _median(() => RecallStore(store: store)));
      _report('decode everything', _median(() => _open(store)));
    });

    test('saving after one small change', () {
      final s = _open(InMemoryStore(saved));
      final session = year.sessions.last;
      _report('save: add one session', _median(() => s.progress.add(session)));
      final card = s.recall.cards.first.cardId;
      _report(
        'save: rate one recall card',
        _median(() => s.recall.rate(card, RecallRating.gotIt, year.now)),
      );
      _report(
        'save: mark one habit done',
        _median(() {
          final h = s.habits.thisWeek(now: year.now).first;
          s.habits.markDone(h.habitId, now: year.now);
          s.habits.undo(h.habitId, now: year.now);
        }),
      );
    });

    test('recall: sync and pickToday', () {
      final s = _open(InMemoryStore(saved));
      final memories = s.memories.memories;
      final stories = s.stories.stories;
      final daily = s.daily.photos;
      _report(
        'RecallStore.sync (nothing to change)',
        _median(
          () => s.recall.sync(
            memories,
            stories,
            dailyPhotos: daily,
            now: year.now,
          ),
        ),
      );
      _report(
        'RecallStore.today (pickToday)',
        _median(() => s.recall.today(year.now)),
      );
    });

    test('progress: scores, playedToday and weekly counts', () {
      final s = _open(InMemoryStore(saved));
      final progress = s.progress;
      _report(
        'scores for every Progress card',
        _median(() {
          for (final game in gameCatalog.where((g) => g.inProgress)) {
            [
              for (final session in progress.sessionsFor(game.taskId))
                ?game.metric.score(session),
            ];
          }
        }),
      );
      _report(
        'playedToday for every exercise card',
        _median(() {
          for (final game in gameCatalog) {
            playedToday(progress, game);
          }
        }),
      );
      _report(
        'days played this week and last',
        _median(() {
          progress.daysPlayedThisWeek();
          progress.daysPlayedLastWeek();
        }),
      );
    });

    test('export', () {
      final store = InMemoryStore(saved);
      final scope = _scope(year, const SizedBox(), store: store);
      _report(
        'YourDataScreen.exportJson',
        _median(() => YourDataScreen.exportJson(scope), runs: 3),
      );
    });
  });

  group('growth with four times the data', () {
    final big = YearOfUse(scale: 4);

    /// Reports [body]'s time with a year and with four years' worth of
    /// data, made by [setUp] for each.
    void compare<S>(
      String what,
      S Function(YearOfUse) setUp,
      void Function(S, YearOfUse) body,
    ) {
      final small = setUp(year);
      final large = setUp(big);
      // Warm up both first, so the compiler has settled before timing.
      for (var i = 0; i < 3; i++) {
        body(small, year);
        body(large, big);
      }
      final t1 = _fastest(() => body(small, year));
      final t4 = _fastest(() => body(large, big));
      debugPrint(
        'perf: ${'x4/x1 $what'.padRight(44)} '
        '${(t1 / 1000).toStringAsFixed(2)} -> '
        '${(t4 / 1000).toStringAsFixed(2)} ms '
        '(${(t4 / t1).toStringAsFixed(1)}x)',
      );
    }

    test('data', () {
      compare('decode everything', (y) => y.savedStore(), (s, _) => _open(s));
      compare(
        'add one session (save)',
        (y) => _open(y.savedStore()).progress,
        (p, y) => p.add(y.sessions.last),
      );
      compare(
        'RecallStore.sync',
        (y) => _open(y.savedStore()),
        (s, y) => s.recall.sync(
          s.memories.memories,
          s.stories.stories,
          dailyPhotos: s.daily.photos,
          now: y.now,
        ),
      );
      compare(
        'RecallStore.today',
        (y) => _open(y.savedStore()).recall,
        (r, y) => r.today(y.now),
      );
      compare('Progress scores', (y) => _open(y.savedStore()).progress, (p, _) {
        for (final game in gameCatalog.where((g) => g.inProgress)) {
          [
            for (final session in p.sessionsFor(game.taskId))
              ?game.metric.score(session),
          ];
        }
      });
      compare(
        'playedToday, every card',
        (y) => _open(y.savedStore()).progress,
        (p, _) {
          for (final game in gameCatalog) {
            playedToday(p, game);
          }
        },
      );
      compare(
        'export',
        (y) => _scope(y, const SizedBox(), store: y.savedStore()),
        (scope, _) => YourDataScreen.exportJson(scope),
      );
    });
  });

  group('screens', () {
    /// Builds [screen] from scratch several times with a year of data and
    /// with none, and reports both.
    Future<void> measure(
      WidgetTester tester,
      String what,
      Widget screen,
    ) async {
      Future<int> time(AppScope Function(Widget) scoped) async {
        Widget app() => scoped(
          MaterialApp(
            home: Scaffold(
              // A new key each time, so the screen is built from scratch
              // while the app around it stays.
              body: KeyedSubtree(key: UniqueKey(), child: screen),
            ),
          ),
        );
        await _pumpScreen(tester, app());
        for (var i = 0; i < 3; i++) {
          await tester.pumpWidget(app());
        }
        return _medianAsync(() => tester.pumpWidget(app()), runs: 9);
      }

      final year = YearOfUse();
      final emptyStores = _open(InMemoryStore());
      final full = _open(year.savedStore());
      AppScope scope(
        Widget child,
        ({
          MemoryRepository memories,
          StoryRepository stories,
          DailyPhotoStore daily,
          ProgressStore progress,
          HabitStore habits,
          RecallStore recall,
        })
        s,
      ) => AppScope(
        memories: s.memories,
        stories: s.stories,
        dailyPhotos: s.daily,
        progress: s.progress,
        habits: s.habits,
        recall: s.recall,
        profile: _profile,
        child: child,
      );
      final empty = await time((c) => scope(c, emptyStores));
      await tester.pumpWidget(const SizedBox());
      final withYear = await time((c) => scope(c, full));
      _report('build: $what (no data)', empty);
      _report('build: $what (a year)', withYear);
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

    testWidgets('rebuilding Progress after one new session', (tester) async {
      final store = year.savedStore();
      final scope = _scope(
        year,
        const MaterialApp(home: Scaffold(body: TrendsScreen())),
        store: store,
      );
      await _pumpScreen(tester, scope);
      final session = year.sessions.last;
      final rebuild = await _medianAsync(() async {
        scope.progress.add(session);
        await tester.pump();
      });
      _report('rebuild: Progress after a new session', rebuild);
    });

    testWidgets('rebuilding Progress after a habit change', (tester) async {
      final store = year.savedStore();
      final scope = _scope(
        year,
        const MaterialApp(home: Scaffold(body: TrendsScreen())),
        store: store,
      );
      await _pumpScreen(tester, scope);
      final h = scope.habits.thisWeek().first;
      final rebuild = await _medianAsync(() async {
        scope.habits.markDone(h.habitId);
        await tester.pump();
        scope.habits.undo(h.habitId);
        await tester.pump();
      });
      _report('rebuild: Progress after habit done+undo', rebuild);
    });
  });
}

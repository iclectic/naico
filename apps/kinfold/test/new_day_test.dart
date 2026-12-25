import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/clock.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/home/home_screen.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _leaveAndComeBack(WidgetTester tester) async {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('left open overnight, Today is rebuilt for the new day', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 24, 22);
    AppClock.now = () => now;
    addTearDown(() => AppClock.now = DateTime.now);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ada'),
        memories: MemoryRepository(),
        stories: StoryRepository(),
        progress: ProgressStore(),
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.element(find.byType(HomeScreen));

    // Same day: nothing is rebuilt.
    now = DateTime(2026, 12, 24, 23, 30);
    await _leaveAndComeBack(tester);
    expect(tester.element(find.byType(HomeScreen)), same(before));

    // The next morning: Today is built afresh, on the same tab.
    now = DateTime(2026, 12, 25, 8);
    await _leaveAndComeBack(tester);
    expect(tester.element(find.byType(HomeScreen)), isNot(same(before)));
    expect(find.byKey(const ValueKey('today-2026-12-25')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('after a gap, Today says welcome back rather than counting '
      'what was missed', (tester) async {
    final now = DateTime(2026, 12, 23, 10); // A Wednesday.
    AppClock.now = () => now;
    addTearDown(() => AppClock.now = DateTime.now);
    TaskSession sessionOn(DateTime day) => TaskSession(
      taskId: 'recall_cards',
      domain: CognitiveDomain.episodicMemory,
      startedAt: day,
      trials: const [Trial(correct: true)],
    );
    Future<void> pumpWith(List<TaskSession> sessions) async {
      await tester.pumpWidget(
        KinfoldApp(
          key: UniqueKey(),
          profile: Profile(name: 'Ada'),
          memories: MemoryRepository(),
          stories: StoryRepository(),
          progress: ProgressStore(initial: sessions),
        ),
      );
      await tester.pumpAndSettle();
    }

    const welcome = 'Welcome back. Shall we start with a short one?';
    // Nothing last week or this week, but some earlier: welcome back.
    await pumpWith([sessionOn(DateTime(2026, 12, 1, 10))]);
    expect(find.text(welcome), findsOneWidget);
    expect(find.textContaining('Days practised'), findsNothing);
    expect(find.textContaining('streak'), findsNothing);

    // Practised last week: the usual count.
    await pumpWith([sessionOn(DateTime(2026, 12, 16, 10))]);
    expect(find.text(welcome), findsNothing);
    expect(find.text('Days practised this week: 0 of 3.'), findsOneWidget);

    // Never practised: no welcome back either.
    await pumpWith(const []);
    expect(find.text(welcome), findsNothing);
  });
}

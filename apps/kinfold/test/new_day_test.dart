import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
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
    HomeShell.clock = () => now;
    addTearDown(() => HomeShell.clock = DateTime.now);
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
}

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KinfoldApp(
        memories: MemoryRepository(demoMemories),
        progress: ProgressStore(initial: demoHistory(), isDemo: true),
      ),
    );
  }

  testWidgets('every tab renders', (tester) async {
    await pumpApp(tester);
    expect(find.text('Today\'s games'), findsOneWidget);

    for (final tab in ['Games', 'Family', 'Trends']) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pumpAndSettle();
    }
    expect(find.text('Demo history'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('playing Memory Lane saves a session', (tester) async {
    final progress = ProgressStore();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KinfoldApp(memories: MemoryRepository(demoMemories), progress: progress),
    );

    await tester.tap(find.text('Memory Lane').first);
    await tester.pumpAndSettle();

    for (var i = 0; i < 5; i++) {
      // Answer with the first option, whatever it is.
      await tester.tap(find.byType(OutlinedButton).first);
      await tester.pumpAndSettle();
      final next = find.text(i == 4 ? 'Finish' : 'Next photo');
      await tester.scrollUntilVisible(
        next,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
    }

    expect(progress.sessionsFor('memory_lane'), hasLength(1));
    expect(find.text('Well done. Your garden grew!'), findsOneWidget);
  });

  testWidgets('adding a memory shows it in the family list', (tester) async {
    final memories = MemoryRepository();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KinfoldApp(memories: memories, progress: ProgressStore()),
    );
    await tester.tap(find.widgetWithText(NavigationDestination, 'Family'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a memory'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    const values = [
      'Kemi',
      'your niece',
      'Abuja',
      '2010',
      'Her first bike.',
      'Tola',
    ];
    for (var i = 0; i < values.length; i++) {
      await tester.scrollUntilVisible(
        fields.at(i),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.enterText(fields.at(i), values[i]);
    }
    await tester.scrollUntilVisible(
      find.text('Save memory'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Save memory'));
    await tester.pumpAndSettle();

    expect(memories.memories.single.personName, 'Kemi');
    expect(find.text('Kemi, your niece'), findsOneWidget);
  });
}

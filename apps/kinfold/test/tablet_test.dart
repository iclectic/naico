import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (name, size) in [
    ('tablet, landscape', const Size(1280, 800)),
    ('tablet, portrait', const Size(800, 1280)),
  ]) {
    testWidgets('$name: the app sits in a readable column', (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        KinfoldApp(
          profile: Profile(name: 'Ngozi'),
          memories: MemoryRepository(initial: demoMemories),
          stories: StoryRepository(initial: demoStories()),
          progress: ProgressStore(),
        ),
      );
      await tester.pumpAndSettle();
      final width = tester.getSize(find.byType(Scaffold).first).width;
      expect(width, ReadableWidth.maxWidth);
      for (final tab in ['Exercises', 'My week', 'Progress', 'Today']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
    });
  }

  testWidgets('a phone on its side keeps the full width', (tester) async {
    tester.view.physicalSize = const Size(2532, 1170);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(),
        stories: StoryRepository(),
        progress: ProgressStore(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Scaffold).first).width, 844);
  });

  testWidgets('a phone keeps the full width', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(),
        stories: StoryRepository(),
        progress: ProgressStore(),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(Scaffold).first).width,
      closeTo(1080 / 2.75, 0.01),
    );
  });
}

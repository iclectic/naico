import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:material_ui/material_ui.dart';

/// Pumps the app on a phone-sized screen.
Future<void> pumpApp(
  WidgetTester tester, {
  Profile? profile,
  MemoryRepository? memories,
  StoryRepository? stories,
  ProgressStore? progress,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    KinfoldApp(
      profile: profile ?? Profile(name: 'Ngozi'),
      memories: memories ?? MemoryRepository(initial: demoMemories),
      stories: stories ?? StoryRepository(initial: demoStories()),
      progress: progress ?? ProgressStore(),
    ),
  );
}

Finder get _scrollable => find.byType(Scrollable).last;

Future<void> openGame(WidgetTester tester, String title) async {
  await tester.tap(find.widgetWithText(NavigationDestination, 'Games'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

/// Answers every question of a recall game with the first option.
Future<void> playRecallGame(WidgetTester tester, int questions) async {
  for (var i = 0; i < questions; i++) {
    await tester.tap(find.byType(OutlinedButton).first);
    await tester.pumpAndSettle();
    final next = find.text(i == questions - 1 ? 'Finish' : 'Next');
    await tester.scrollUntilVisible(next, 200, scrollable: _scrollable);
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('first launch asks for a name, then opens the app', (
    tester,
  ) async {
    final profile = Profile();
    await pumpApp(tester, profile: profile);
    expect(find.text('Welcome to Kinfold'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Ada');
    await tester.tap(find.text('Let\'s begin'));
    await tester.pumpAndSettle();

    expect(profile.name, 'Ada');
    expect(find.text('Hello, Ada'), findsOneWidget);
  });

  testWidgets('every tab renders', (tester) async {
    await pumpApp(
      tester,
      progress: ProgressStore(initial: demoHistory(), isDemo: true),
    );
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
    await pumpApp(tester, progress: progress);

    await openGame(tester, 'Memory Lane');
    await playRecallGame(tester, 5);

    expect(progress.sessionsFor('memory_lane'), hasLength(1));
    expect(find.text('Well done. Your garden grew!'), findsOneWidget);
  });

  testWidgets('Story Recall quizzes on earlier stories', (tester) async {
    final progress = ProgressStore();
    await pumpApp(tester, progress: progress);

    await openGame(tester, 'Story Recall');
    await playRecallGame(tester, 4);

    final session = progress.sessionsFor('story_recall').single;
    expect(session.trials, hasLength(4));
  });

  testWidgets('telling a story saves it and marks today done', (tester) async {
    final stories = StoryRepository();
    await pumpApp(tester, stories: stories);

    await tester.tap(find.text('Tell today\'s story'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    const values = ['Market day', 'Bought okra.', 'Grace', 'the market'];
    for (var i = 0; i < values.length; i++) {
      await tester.enterText(fields.at(i), values[i]);
    }
    final save = find.text('Save my story');
    await tester.scrollUntilVisible(save, 200, scrollable: _scrollable);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(stories.stories.single.title, 'Market day');
    expect(find.text('Story told today'), findsOneWidget);
  });

  testWidgets('adding a memory shows it in the family list', (tester) async {
    final memories = MemoryRepository();
    await pumpApp(tester, memories: memories);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Family'));
    await tester.pumpAndSettle();
    expect(find.text('No memories yet'), findsOneWidget);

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
        scrollable: _scrollable,
      );
      await tester.enterText(fields.at(i), values[i]);
    }
    final save = find.text('Save memory');
    await tester.scrollUntilVisible(save, 200, scrollable: _scrollable);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(memories.memories.single.personName, 'Kemi');
    expect(find.text('Kemi, your niece'), findsOneWidget);
  });

  testWidgets('sample family can be added from the empty state', (
    tester,
  ) async {
    final memories = MemoryRepository();
    await pumpApp(tester, memories: memories);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Family'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try a sample family'));
    await tester.pumpAndSettle();
    expect(memories.memories, hasLength(demoMemories.length));
  });
}

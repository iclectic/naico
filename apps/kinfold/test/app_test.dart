import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/widgets/form_text_field.dart';
import 'package:material_ui/material_ui.dart';

/// Pumps the app on a phone-sized screen.
Future<void> pumpApp(
  WidgetTester tester, {
  Profile? profile,
  MemoryRepository? memories,
  StoryRepository? stories,
  ProgressStore? progress,
  AppSettings? settings,
  KeyValueStore? store,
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
      settings: settings ?? AppSettings(),
      store: store,
    ),
  );
}

Finder get _scrollable => find.byType(Scrollable).last;

/// Taps [label] after scrolling it into view.
Future<void> tapVisible(WidgetTester tester, String label) async {
  final finder = find.text(label);
  // A long list builds only what is near the screen: scroll until built.
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: _scrollable);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Goes through set-up with the default choices after the name.
Future<void> completeSetUp(WidgetTester tester, String name) async {
  await tester.enterText(find.byType(TextField), name);
  await tapVisible(tester, 'Let\'s begin');
  while (find.text('Next').evaluate().isNotEmpty) {
    await tapVisible(tester, 'Next');
  }
  await tapVisible(tester, 'Start using Kinfold');
}

/// Family photos and stories are reached from the Exercises tab.
Future<void> openFamily(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(NavigationDestination, 'Exercises'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Family photos and stories'));
  await tester.pumpAndSettle();
}

Future<void> openGame(WidgetTester tester, String title) async {
  await tester.tap(find.widgetWithText(NavigationDestination, 'Exercises'));
  await tester.pumpAndSettle();
  final card = find.text(title);
  await tester.scrollUntilVisible(card, 200, scrollable: _scrollable);
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  await tester.tap(card);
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

    await completeSetUp(tester, 'Ada');

    expect(profile.name, 'Ada');
    expect(find.text('Hello, Ada'), findsOneWidget);
  });

  testWidgets('every tab renders', (tester) async {
    await pumpApp(
      tester,
      progress: ProgressStore(initial: demoHistory(), isDemo: true),
    );
    expect(find.text('Today\'s session'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Today\'s exercises'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Today\'s exercises'), findsOneWidget);

    for (final tab in ['Exercises', 'My week', 'Progress']) {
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
    expect(find.text('Done. That\'s this exercise finished.'), findsOneWidget);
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

    await tapVisible(tester, 'Tell today\'s story');
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    const values = ['Market day', 'Bought okra.', 'Grace', 'the market'];
    for (var i = 0; i < values.length; i++) {
      await tester.enterText(fields.at(i), values[i]);
    }
    final save = find.text('Save my story');
    await tester.scrollUntilVisible(save, 200, scrollable: _scrollable);
    await tapVisible(tester, 'Save my story');

    expect(stories.stories.single.title, 'Market day');
    expect(find.text('Story told today'), findsOneWidget);
  });

  testWidgets('adding a memory shows it in the family list', (tester) async {
    final memories = MemoryRepository();
    await pumpApp(tester, memories: memories);
    await openFamily(tester);
    await tester.scrollUntilVisible(
      find.text('No family photos yet'),
      200,
      scrollable: _scrollable,
    );
    expect(find.text('No family photos yet'), findsOneWidget);

    // Back up to the button at the top.
    await tester.scrollUntilVisible(
      find.text('Add a family photo'),
      -200,
      scrollable: _scrollable,
    );
    await tester.tap(find.text('Add a family photo'));
    await tester.pumpAndSettle();

    // By label: a long form builds only the fields near the screen, so
    // positions in the list of fields change as it scrolls.
    const values = {
      'Who is in the photo?': 'Kemi',
      'How are they related? (optional)': 'your niece',
      'Where was it? (optional)': 'Abuja',
      'What year? (optional)': '2010',
      'What happened that day?': 'Her first bike.',
      'Who is adding this photo? (optional)': 'Tola',
    };
    for (final MapEntry(key: label, value: value) in values.entries) {
      final field = find.descendant(
        of: find.widgetWithText(FormTextField, label),
        matching: find.byType(TextFormField),
      );
      await tester.scrollUntilVisible(field, 100, scrollable: _scrollable);
      await tester.enterText(field, value);
    }
    final save = find.text('Save family photo');
    await tester.scrollUntilVisible(save, 200, scrollable: _scrollable);
    // Right to the end, so the button is fully on screen.
    await tester.drag(_scrollable, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(memories.memories.single.personName, 'Kemi');
    await tester.scrollUntilVisible(
      find.text('Kemi, your niece'),
      200,
      scrollable: _scrollable,
    );
    expect(find.text('Kemi, your niece'), findsOneWidget);
  });

  testWidgets('sample family can be added from the empty state', (
    tester,
  ) async {
    final memories = MemoryRepository();
    await pumpApp(tester, memories: memories);
    await openFamily(tester);
    await tester.scrollUntilVisible(
      find.text('Try a sample family'),
      200,
      scrollable: _scrollable,
    );
    await tester.ensureVisible(find.text('Try a sample family'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Try a sample family'));
    await tester.pumpAndSettle();
    expect(memories.memories, hasLength(demoMemories.length));
  });

  testWidgets('Today links to the research and memory pages', (tester) async {
    await pumpApp(tester);
    final scrollable = find.byType(Scrollable).first;
    for (final (link, heading) in [
      ('What the research says', 'No app can promise'),
      ('Worried about your memory?', 'Everyone forgets things sometimes.'),
    ]) {
      await tester.scrollUntilVisible(
        find.text(link),
        200,
        scrollable: scrollable,
      );
      await tester.ensureVisible(find.text(link));
      await tester.pumpAndSettle();
      await tester.tap(find.text(link));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, link), findsOneWidget);
      expect(find.textContaining(heading), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('weekly goal replaces the daily streak', (tester) async {
    await pumpApp(tester);
    expect(find.text('Days practised this week: 0 of 3.'), findsOneWidget);
    expect(find.textContaining('in a row'), findsNothing);
  });
}

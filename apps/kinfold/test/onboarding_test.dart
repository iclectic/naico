import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/games/games_screen.dart';
import 'package:kinfold/features/home/home_screen.dart';
import 'package:kinfold/features/settings/your_plan_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show tapVisible;

Future<void> pumpSetUp(
  WidgetTester tester, {
  required Profile profile,
  AppSettings? settings,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    KinfoldApp(
      profile: profile,
      memories: MemoryRepository(initial: demoMemories),
      stories: StoryRepository(),
      progress: ProgressStore(),
      settings: settings,
    ),
  );
}

void main() {
  group('Preferences', () {
    test('defaults to three days and survives a round trip', () {
      const prefs = Preferences();
      expect(prefs.weeklyGoalDays, 3);
      final back = Preferences.fromJson(
        prefs
            .copyWith(
              goals: {PractiseGoal.memory},
              days: {2, 4},
              timeOfDay: TimeOfDayChoice.evening,
              readingGlasses: true,
            )
            .toJson(),
      );
      expect(back.goals, {PractiseGoal.memory});
      expect(back.days, {2, 4});
      expect(back.weeklyGoalDays, 2);
      expect(back.timeOfDay, TimeOfDayChoice.evening);
      expect(back.readingGlasses, isTrue);
      expect(back.hearingAid, isNull);
      // Not asked any more, so not saved unless an earlier version did.
      expect(prefs.toJson(), isNot(contains('hearingAid')));
    });

    test('a hearing aid answer saved by an earlier version still loads', () {
      final old = Preferences.fromJson({
        'goals': ['memory'],
        'readingGlasses': true,
        'hearingAid': true,
      });
      expect(old.goals, {PractiseGoal.memory});
      expect(old.hearingAid, isTrue);
      // Kept as it was, so Copy my data still shows everything saved.
      final again = Preferences.fromJson(
        old.copyWith(readingGlasses: false).toJson(),
      );
      expect(again.hearingAid, isTrue);
      expect(again.readingGlasses, isFalse);
    });

    test('damaged values fall back to defaults', () {
      final prefs = Preferences.fromJson({
        'goals': ['juggling', 'speed'],
        'days': [0, 9, 'x'],
        'timeOfDay': 'midnight',
      });
      expect(prefs.goals, {PractiseGoal.speed});
      expect(prefs.days, Preferences.defaultDays);
      expect(prefs.timeOfDay, isNull);
    });

    test('Profile saves preferences and reloads them', () async {
      final store = InMemoryStore();
      Profile(store: store).preferences = const Preferences(days: {6, 7});
      await Future<void>.delayed(Duration.zero);
      expect(Profile(store: store).preferences.days, {6, 7});
      expect(
        Profile(store: InMemoryStore({'profile.preferences': '{bad'}))
            .preferences
            .days,
        Preferences.defaultDays,
      );
    });
  });

  testWidgets('set-up saves choices and sets the weekly goal', (tester) async {
    final profile = Profile();
    final settings = AppSettings();
    await pumpSetUp(tester, profile: profile, settings: settings);

    await tapVisible(tester, 'Let\'s begin');
    expect(find.text('Please tell us your name'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Ada');
    await tapVisible(tester, 'Let\'s begin');

    expect(find.text('Is this text easy to read?'), findsOneWidget);
    await tapVisible(tester, 'Larger text');
    expect(settings.textScale, 1.25);
    await tapVisible(tester, 'Next');

    await tapVisible(tester, PractiseGoal.memory.label);
    await tapVisible(tester, 'Next');

    // Add Saturday to the default Monday, Wednesday and Friday.
    expect(find.text('Which days suit you?'), findsOneWidget);
    await tapVisible(tester, 'Saturday');
    await tapVisible(tester, 'Evening');
    await tapVisible(tester, 'Next');

    // Reading glasses only: set-up no longer asks about hearing aids.
    expect(find.text('Do you use glasses for reading?'), findsOneWidget);
    expect(find.textContaining('hearing'), findsNothing);
    expect(find.text('Yes'), findsOneWidget);
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Keep them nearby'), findsOneWidget);
    await tapVisible(tester, 'Next');

    expect(find.text('Try a short practice'), findsOneWidget);
    expect(profile.name, isNull, reason: 'saved only at the end');
    await tapVisible(tester, 'Start using Kinfold');

    expect(profile.name, 'Ada');
    expect(profile.preferences.goals, {PractiseGoal.memory});
    expect(profile.preferences.days, {1, 3, 5, 6});
    expect(profile.preferences.timeOfDay, TimeOfDayChoice.evening);
    expect(profile.preferences.readingGlasses, isTrue);
    expect(find.text('Days practised this week: 0 of 4.'), findsOneWidget);
  });

  testWidgets('Back returns to the previous step, keeping choices', (
    tester,
  ) async {
    final profile = Profile();
    await pumpSetUp(tester, profile: profile);
    await tester.enterText(find.byType(TextField), 'Ada');
    await tapVisible(tester, 'Let\'s begin');
    await tapVisible(tester, 'Next');
    await tapVisible(tester, PractiseGoal.speed.label);
    await tapVisible(tester, 'Back');
    expect(find.text('Is this text easy to read?'), findsOneWidget);
    await tapVisible(tester, 'Next');
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('the name message goes as soon as a name is typed', (
    tester,
  ) async {
    await pumpSetUp(tester, profile: Profile());
    await tapVisible(tester, 'Let\'s begin');
    expect(find.text('Please tell us your name'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'M');
    await tester.pump();
    expect(find.text('Please tell us your name'), findsNothing);
  });

  testWidgets('each set-up step opens at its top', (tester) async {
    // Large text on a small phone, so steps scroll.
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await pumpSetUp(tester, profile: Profile());
    await tester.enterText(find.byType(TextField), 'Ada');
    await tapVisible(tester, 'Let\'s begin');
    for (var step = 2; step <= 4; step++) {
      // tapVisible scrolls down to Next; the next step must not stay there.
      await tapVisible(tester, 'Next');
      expect(find.text('Step ${step + 1} of 6'), findsOneWidget);
      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scrollable.position.pixels, 0, reason: 'step ${step + 1}');
    }
  });

  testWidgets('the practice opens and can be left without saving', (
    tester,
  ) async {
    final progress = ProgressStore();
    final profile = Profile();
    await pumpSetUp(tester, profile: profile);
    await tester.enterText(find.byType(TextField), 'Ada');
    await tapVisible(tester, 'Let\'s begin');
    for (var i = 0; i < 4; i++) {
      await tapVisible(tester, 'Next');
    }
    await tapVisible(tester, 'Start the practice');
    expect(find.text('Practice'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Try a short practice'), findsOneWidget);
    expect(progress.sessions, isEmpty);
  });

  test('Today suggests what was chosen first', () {
    List<String> ids(Set<PractiseGoal> goals) => [
      for (final g in suggestedGames(goals)) g.taskId,
    ];
    expect(ids({}), ['speed', 'recall_cards', 'memory_lane']);
    expect(ids({PractiseGoal.habits}), [
      'speed',
      'recall_cards',
      'memory_lane',
    ]);
    expect(ids({PractiseGoal.memory}), [
      'recall_cards',
      'memory_lane',
      'story_recall',
    ]);
    expect(ids({PractiseGoal.speed}).take(2), ['speed', 'challenge_today']);
    expect(ids({PractiseGoal.speed, PractiseGoal.memory}), [
      'speed',
      'challenge_today',
      'recall_cards',
    ]);
  });

  testWidgets('choosing everyday habits shows My week on Today', (
    tester,
  ) async {
    await pumpSetUp(
      tester,
      profile: Profile(
        name: 'Ada',
        preferences: const Preferences(goals: {PractiseGoal.habits}),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Choose a few things to do this week.'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Choose a few things to do this week.'), findsOneWidget);
  });

  testWidgets('the phone\'s back button steps back through set-up', (
    tester,
  ) async {
    await pumpSetUp(tester, profile: Profile());
    await tester.enterText(find.byType(TextField), 'Ada');
    await tapVisible(tester, 'Let\'s begin');
    await tapVisible(tester, 'Next');
    expect(find.text('Is this text easy to read?'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Is this text easy to read?'), findsOneWidget);
  });

  testWidgets('choices say whether they are selected', (tester) async {
    await pumpSetUp(tester, profile: Profile());
    await tester.enterText(find.byType(TextField), 'Ada');
    await tapVisible(tester, 'Let\'s begin');
    await tapVisible(tester, 'Next');
    final speed = find.text(PractiseGoal.speed.label);
    expect(tester.getSemantics(speed), isSemantics(isSelected: false));
    await tapVisible(tester, PractiseGoal.speed.label);
    expect(tester.getSemantics(speed), isSemantics(isSelected: true));
  });

  testWidgets('unticking the last day explains why it stays', (tester) async {
    await pumpSetUp(tester, profile: Profile());
    await tester.enterText(find.byType(TextField), 'Ada');
    await tapVisible(tester, 'Let\'s begin');
    await tapVisible(tester, 'Next');
    await tapVisible(tester, 'Next');
    for (final day in ['Monday', 'Wednesday', 'Friday']) {
      await tapVisible(tester, day);
    }
    expect(find.text('Choose at least one day.'), findsOneWidget);
  });

  testWidgets('Your plan in Settings changes goals and days', (tester) async {
    final profile = Profile(name: 'Ada');
    await pumpSetUp(tester, profile: profile);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    Future<void> scrollTo(String text) => tester.scrollUntilVisible(
      find.text(text),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await scrollTo('Your name, goals, days and new words');
    await tapVisible(tester, 'Your name, goals, days and new words');
    await tapVisible(tester, PractiseGoal.memory.label);
    await scrollTo('Sunday');
    await tapVisible(tester, 'Sunday');
    await scrollTo(ReminderSetting.notHere);
    expect(profile.preferences.goals, {PractiseGoal.memory});
    expect(profile.preferences.days, {1, 3, 5, 7});
    expect(find.text(ReminderSetting.notHere), findsOneWidget);
  });

  test('exercises with nothing to show move to the end', () {
    final ids = [
      for (final g in suggestedGames(
        {PractiseGoal.memory},
        empty: {'memory_lane', 'story_recall'},
      ))
        g.taskId,
    ];
    expect(ids.first, 'recall_cards');
    expect(ids, isNot(contains('memory_lane')));
  });

  testWidgets('the name can be changed in Your plan', (tester) async {
    final profile = Profile(name: 'Ada');
    await pumpSetUp(tester, profile: profile);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Your name, goals, days and new words'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapVisible(tester, 'Your name, goals, days and new words');
    // There is no Save button: the name saves itself, like the rest of
    // the page.
    expect(find.text('Save name'), findsNothing);
    await tester.enterText(find.byType(TextField), '  ');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Please tell us your name'), findsOneWidget);
    expect(profile.name, 'Ada');
    await tester.enterText(find.byType(TextField), 'Adaeze');
    // The message goes as soon as something is typed.
    await tester.pump();
    expect(find.text('Please tell us your name'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(profile.name, 'Adaeze');
    // At most 60 letters, as at set-up.
    await tester.enterText(find.byType(TextField), 'A' * 100);
    await tester.pump(const Duration(seconds: 1));
    expect(profile.name, hasLength(60));
  });

  testWidgets('a name typed in Your plan is kept when leaving at once', (
    tester,
  ) async {
    final profile = Profile(name: 'Ada');
    await pumpSetUp(tester, profile: profile);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Your name, goals, days and new words'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapVisible(tester, 'Your name, goals, days and new words');
    await tester.enterText(find.byType(TextField), 'Adaeze');
    // Straight back, before the pause after typing.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(profile.name, 'Adaeze');
    expect(find.text('Your first name'), findsNothing);

    // An empty name is never saved, even when leaving.
    await tapVisible(tester, 'Your name, goals, days and new words');
    await tester.enterText(find.byType(TextField), '');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(profile.name, 'Adaeze');
  });

  testWidgets('a name typed in Your plan is kept when Kinfold is put away', (
    tester,
  ) async {
    final profile = Profile(name: 'Ada');
    await pumpSetUp(tester, profile: profile);
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Your name, goals, days and new words'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tapVisible(tester, 'Your name, goals, days and new words');
    await tester.enterText(find.byType(TextField), 'Adaeze');
    // Put away before the pause after typing: saved without waiting.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(profile.name, 'Adaeze');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(profile.name, 'Adaeze');
  });

  testWidgets('Today\'s suggestions update when a photo is added', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final memories = MemoryRepository();
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(
          name: 'Ada',
          preferences: const Preferences(goals: {PractiseGoal.memory}),
        ),
        memories: memories,
        stories: StoryRepository(),
        progress: ProgressStore(),
      ),
    );
    await tester.pumpAndSettle();
    bool suggested(String title) => find
        .descendant(of: find.byType(GameCard), matching: find.text(title))
        .evaluate()
        .isNotEmpty;
    await tester.scrollUntilVisible(
      find.text('Today\'s exercises'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(suggested('Memory Lane'), isFalse);
    memories.add(demoMemories.first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Memory Lane'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(suggested('Memory Lane'), isTrue);
  });
}

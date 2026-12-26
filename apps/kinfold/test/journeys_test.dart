// Complete journeys through the real app, as a person would take them:
// set-up, a session, family photos, stories, My week, settings, reminders,
// Your data and a screen reader. Each journey uses one saved store, built
// into the app the way main.dart builds it, so what one screen saves is
// what the next one reads, and "restarting" is building the app again
// from the same store.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/clock.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/reminders.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/games/exercise_exit_guard.dart';
import 'package:kinfold/features/games/game_catalog.dart';
import 'package:kinfold/features/memory_lane/memory_lane_game.dart';
import 'package:kinfold/features/stories/story_recall_game.dart';
import 'package:kinfold/features/your_data/share_data.dart';
import 'package:kinfold/features/trends/trends_screen.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:kinfold/widgets/heading.dart';
import 'package:kinfold/widgets/form_text_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'support/fake_reminder_scheduler.dart';

/// Kinfold as main.dart builds it, from one saved [store].
class _Kinfold {
  _Kinfold(this.store, {ReminderScheduler? scheduler})
    : profile = Profile(store: store) {
    memories = MemoryRepository(store: store);
    stories = StoryRepository(store: store);
    progress = ProgressStore(store: store);
    habits = HabitStore(store: store);
    recall = RecallStore(store: store);
    dailyPhotos = DailyPhotoStore(store: store);
    settings = AppSettings(store: store);
    reminders = Reminders(
      profile: profile,
      store: store,
      scheduler: scheduler ?? const NoReminderScheduler(),
    );
  }

  final InMemoryStore store;
  final Profile profile;
  late final MemoryRepository memories;
  late final StoryRepository stories;
  late final ProgressStore progress;
  late final HabitStore habits;
  late final RecallStore recall;
  late final DailyPhotoStore dailyPhotos;
  late final AppSettings settings;
  late final Reminders reminders;

  Widget get app => KinfoldApp(
    // A new key for each start, so nothing is carried over in memory.
    key: UniqueKey(),
    profile: profile,
    memories: memories,
    stories: stories,
    progress: progress,
    habits: habits,
    store: store,
    recall: recall,
    dailyPhotos: dailyPhotos,
    settings: settings,
    reminders: reminders,
  );

  /// Starts Kinfold on a phone-sized screen.
  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }
}

/// The photo picker: hands out numbered photos and records which are
/// deleted. Used as [PhotoStore.shared], so the real screens use it.
class _FakePhotos extends PhotoStore {
  var _next = 0;
  final deleted = <String>[];

  @override
  Future<String?> pick(ImageSource source) async => 'photo_${_next++}.jpg';

  @override
  Future<void> delete(String? saved) async {
    if (saved != null) deleted.add(saved);
  }
}

_FakePhotos _usePhotos() {
  final photos = _FakePhotos();
  final before = PhotoStore.shared;
  PhotoStore.shared = photos;
  addTearDown(() => PhotoStore.shared = before);
  return photos;
}

/// A real photo file in Kinfold's documents folder for each pick, as the
/// phone's photo picker and [PhotoStore.pick] would leave it. Deleting
/// is Kinfold's own.
class _RealFilePhotos extends PhotoStore {
  _RealFilePhotos(this.docs);

  final Directory docs;
  var _next = 0;

  @override
  Future<String?> pick(ImageSource source) async {
    final name = 'photo_${_next++}.png';
    File('${docs.path}/$name').writeAsBytesSync(_tinyPng);
    return name;
  }
}

/// A 1 × 1 pixel PNG.
final _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGA'
  'hKmMIQAAAABJRU5ErkJggg==',
);

/// Moves the whole app [days] days ahead, as if the person came back
/// later. Real time still passes, so timed exercises work as usual.
void _comeBackAfter(int days) {
  AppClock.now = () => DateTime.now().add(Duration(days: days));
  addTearDown(() => AppClock.now = DateTime.now);
}

/// Leaves Kinfold and opens it again (on a later day, after
/// [_comeBackAfter]), with everything saved as it was.
Future<void> _restart(WidgetTester tester, _Kinfold kinfold) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(kinfold.app);
  await tester.pumpAndSettle();
}

/// The page's own scrolling list: the outermost one going down, not a
/// text box's.
Finder get _page => find
    .byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    )
    .first;

/// Scrolls [finder] into view on the current page and taps it.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    // Not built: it may be above or below what is showing.
    await _scrollToTop(tester);
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, 200, scrollable: _page);
    }
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

/// Scrolls the current page back to its top.
Future<void> _scrollToTop(WidgetTester tester) async {
  final state = tester.state<ScrollableState>(_page);
  state.position.jumpTo(0);
  await tester.pumpAndSettle();
}

Future<void> _openTab(WidgetTester tester, String tab) async {
  await tester.tap(find.widgetWithText(NavigationDestination, tab));
  await tester.pumpAndSettle();
}

/// Opens an exercise, or Family, from the Exercises tab.
Future<void> _openExercise(WidgetTester tester, String title) async {
  await _openTab(tester, 'Exercises');
  await _scrollToTop(tester);
  await _tapText(tester, title);
}

/// Types [text] into the form box labelled [label].
Future<void> _enter(WidgetTester tester, String label, String text) async {
  final box = find.descendant(
    of: find.widgetWithText(FormTextField, label),
    matching: find.byType(TextFormField),
  );
  await tester.ensureVisible(box);
  await tester.pumpAndSettle();
  await tester.enterText(box, text);
  await tester.pump();
}

/// Taps "I did this" on the card for [habit] in My week.
Future<void> _didThis(WidgetTester tester, String habit) async {
  final card = find.ancestor(of: find.text(habit), matching: find.byType(Card));
  await tester.scrollUntilVisible(find.text(habit), 200, scrollable: _page);
  await _tap(
    tester,
    find.descendant(of: card, matching: find.text('I did this')),
  );
}

/// Taps [label] in the open dialog.
Future<void> _tapInDialog(WidgetTester tester, String label) async {
  final button = find.descendant(
    of: find.byType(Dialog),
    matching: find.text(label),
  );
  expect(button, findsOneWidget, reason: 'no dialog with $label');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Goes back to the page before.
Future<void> _back(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

/// Plays whatever exercise is showing, as a person would, tapping the
/// focus point, Start, Carry on or the first answer, until [until] shows.
/// Timed exercises need time to pass, so this steps the clock as it goes.
Future<void> _playUntil(
  WidgetTester tester,
  Finder until, {
  int maxSteps = 800,
}) async {
  final focus = find.byKey(const ValueKey('speed-focus'));
  final start = find.text('Start');
  final carryOn = find.text('Carry on');
  final answers = find.descendant(
    of: find.byType(ExerciseExitGuard),
    matching: find.byWidgetPredicate(
      (w) => w is ButtonStyleButton && w.onPressed != null,
    ),
  );
  for (var i = 0; i < maxSteps && until.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'step $i');
    final Finder? next = carryOn.evaluate().isNotEmpty
        ? carryOn
        : start.evaluate().isNotEmpty
        ? start
        : focus.evaluate().isNotEmpty
        ? focus
        : i.isOdd && answers.evaluate().isNotEmpty
        ? answers
        : null;
    if (next == null) continue;
    await tester.ensureVisible(next.first);
    await tester.pump();
    await tester.tap(next.first, warnIfMissed: false);
    await tester.pump();
  }
  await tester.pumpAndSettle();
  expect(until, findsOneWidget, reason: 'did not reach the end');
}

void main() {
  testWidgets('a: a first-time user sets up, does a short session and sees '
      'it on Today and in Progress', (tester) async {
    final kinfold = _Kinfold(InMemoryStore());
    await kinfold.start(tester);

    // Set-up: name, text size, goals, days and time, glasses, practice.
    expect(find.text('Welcome to Kinfold'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Margaret');
    await _tapText(tester, 'Let\'s begin');
    await _tapText(tester, 'Larger text');
    expect(find.text('Text size: 125%'), findsOneWidget);
    await _tapText(tester, 'Next');
    await _tapText(tester, PractiseGoal.speed.label);
    await _tapText(tester, PractiseGoal.memory.label);
    await _tapText(tester, 'Next');
    await _tapText(tester, 'Tuesday');
    await _tapText(tester, 'Morning');
    await _tapText(tester, 'Next');
    await _tapText(tester, 'Yes');
    await _tapText(tester, 'Next');
    expect(find.text('Try a short practice'), findsOneWidget);
    await _tapText(tester, 'Start using Kinfold');

    // Today, with the choices saved.
    expect(find.text('Hello, Margaret'), findsOneWidget);
    expect(kinfold.settings.textScale, 1.25);
    expect(kinfold.profile.preferences.goals, {
      PractiseGoal.speed,
      PractiseGoal.memory,
    });
    expect(kinfold.profile.preferences.days, {1, 2, 3, 5});
    expect(kinfold.profile.preferences.timeOfDay, TimeOfDayChoice.morning);
    expect(kinfold.profile.preferences.readingGlasses, isTrue);
    expect(find.text('Days practised this week: 0 of 4.'), findsOneWidget);

    // A short session, through every exercise.
    await _tapText(tester, 'Short session (about 12 minutes)');
    expect(find.text('1 of 3: Quick Look'), findsOneWidget);
    await _playUntil(
      tester,
      find.text('Done. That\'s today\'s session finished.'),
    );
    await _tapText(tester, 'Back to Today');

    // Today says the session is done, and the day counts.
    expect(find.textContaining('Today\'s session is done.'), findsOneWidget);
    await _scrollToTop(tester);
    expect(find.text('Days practised this week: 1 of 4.'), findsOneWidget);
    expect(kinfold.progress.practisedToday(), isTrue);

    // Progress shows the results of what was done.
    await _openTab(tester, 'Progress');
    final saved = kinfold.progress.sessions.map((s) => s.taskId).toSet();
    expect(saved, contains('speed'));
    expect(saved.any((id) => id.startsWith('challenge_')), isTrue);
    // Habits come first, as prominent as any exercise result.
    final progressPage = find.byType(TrendsScreen);
    final habitsHeading = find.descendant(
      of: progressPage,
      matching: find.widgetWithText(Heading, 'My week'),
    );
    expect(habitsHeading, findsOneWidget);
    expect(
      find.text('No plan for this week yet. Choose one in My week.'),
      findsOneWidget,
    );
    final quickLook = find.descendant(
      of: progressPage,
      matching: find.widgetWithText(Heading, 'Quick Look'),
    );
    await tester.scrollUntilVisible(quickLook, 200, scrollable: _page);
    expect(
      tester.getTopLeft(habitsHeading).dy,
      lessThan(tester.getTopLeft(quickLook).dy),
    );
    double sizeOf(Finder heading) =>
        tester.widget<Heading>(heading).style!.fontSize!;
    expect(sizeOf(habitsHeading), greaterThanOrEqualTo(sizeOf(quickLook)));

    // A card for each exercise done, and they are no longer "not tried".
    for (final title in [
      'Quick Look',
      gameById(kinfold.progress.sessions.last.taskId)!.title,
    ]) {
      await tester.scrollUntilVisible(
        find.descendant(
          of: progressPage,
          matching: find.widgetWithText(Heading, title),
        ),
        200,
        scrollable: _page,
      );
    }
    await tester.scrollUntilVisible(
      find.text('Not tried yet'),
      200,
      scrollable: _page,
    );
    final untried = tester
        .widgetList<Text>(
          find.descendant(
            of: find.ancestor(
              of: find.text('Not tried yet'),
              matching: find.byType(Card),
            ),
            matching: find.byType(Text),
          ),
        )
        .map((t) => t.data)
        .join(' ');
    expect(untried, isNot(contains('Quick Look')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('b: a family photo with only a name is asked about on a later '
      'day, rated, corrected, deleted, put back and deleted again', (
    tester,
  ) async {
    final photos = _usePhotos();
    final kinfold = _Kinfold(InMemoryStore())..profile.setName('Margaret');
    await kinfold.start(tester);

    // Add a photo, filling in nothing but who is in it.
    await _openExercise(tester, 'Family photos and stories');
    await _tapText(tester, 'Add a family photo');
    await _tapText(tester, 'Choose photo');
    await _enter(tester, 'Who is in the photo?', 'Ruth');
    await _tapText(tester, 'Save family photo');

    // It is in Family, with nothing made up for the empty boxes.
    expect(find.text('Ruth'), findsOneWidget);
    final memory = kinfold.memories.memories.single;
    expect(memory.imagePath, 'photo_0.jpg');
    expect((memory.relationship, memory.place, memory.year), ('', '', 0));
    await _back(tester);

    // Memory Lane makes up its choices from other photos, so with one it
    // says what it needs, rather than asking for a first photo.
    await _openExercise(tester, 'Memory Lane');
    expect(find.text(MemoryLaneGame.needsAnotherText), findsOneWidget);
    await _back(tester);

    // The next day, recall cards ask who it is before showing the answer.
    _comeBackAfter(1);
    await _restart(tester, kinfold);
    await _openExercise(tester, 'Recall cards');
    expect(find.text('Who is this?'), findsOneWidget);
    expect(find.text('Ruth'), findsNothing, reason: 'not before Show me');
    await _tapText(tester, 'Show me');
    expect(find.textContaining('Ruth'), findsWidgets);
    await _tapText(tester, 'I partly remembered');
    expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);
    await _tapText(tester, 'Back');
    final card = kinfold.recall.cards.single;
    expect(card.cardId, contains(memory.id));
    expect(card.isNew, isFalse);
    expect(kinfold.progress.sessionsFor('recall_cards'), hasLength(1));

    // Correct it: add who she is. The card keeps its progress.
    await _openExercise(tester, 'Family photos and stories');
    await _tapText(tester, 'Edit');
    await _enter(tester, 'How are they related? (optional)', 'your sister');
    await _tapText(tester, 'Save changes');
    expect(find.text('Ruth, your sister'), findsOneWidget);
    expect(kinfold.memories.memories.single.id, memory.id);
    expect(kinfold.recall.cards.single.toJson(), card.toJson());

    // Delete it, then Undo: back exactly as it was, with its card.
    await _tapText(tester, 'Delete photo');
    await _tapInDialog(tester, 'Delete');
    expect(find.text('Ruth, your sister'), findsNothing);
    expect(kinfold.memories.memories, isEmpty);
    expect(kinfold.recall.cards, isEmpty);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Family photo put back.'), findsOneWidget);
    expect(find.text('Ruth, your sister'), findsOneWidget);
    expect(kinfold.recall.cards.single.toJson(), card.toJson());
    expect(photos.deleted, isEmpty);

    // Delete it again and let Undo go: the photo file goes too.
    await tester.pump(const Duration(seconds: 5));
    await _tapText(tester, 'Delete photo');
    await _tapInDialog(tester, 'Delete');
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsNothing);
    expect(kinfold.memories.memories, isEmpty);
    expect(kinfold.recall.cards, isEmpty);
    expect(photos.deleted, ['photo_0.jpg']);
    expect(find.text('No family photos yet'), findsOneWidget);

    // Nothing is left to ask about.
    await _back(tester);
    await _openExercise(tester, 'Recall cards');
    expect(find.text('Nothing to review today.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('c: a story told today is asked about the next day', (
    tester,
  ) async {
    final kinfold = _Kinfold(InMemoryStore())..profile.setName('Margaret');
    await kinfold.start(tester);

    await _tapText(tester, 'Tell today\'s story');
    await _enter(tester, 'Give it a short title', 'Picnic by the river');
    await _enter(
      tester,
      'What happened?',
      'We ate sandwiches and watched the boats go by.',
    );
    await _enter(tester, 'Who was there? (optional)', 'Alice');
    await _enter(tester, 'Where was it? (optional)', 'Henley');
    await _tapText(tester, 'Save my story');
    expect(find.text('Story told today'), findsOneWidget);

    // Not asked about on the same day.
    await _openExercise(tester, 'Recall cards');
    expect(find.text('Nothing to review today.'), findsOneWidget);
    await _tapText(tester, 'Back');

    // The next day, recall cards ask what happened, by its title.
    _comeBackAfter(1);
    await _restart(tester, kinfold);
    await tester.scrollUntilVisible(
      find.text('Tell today\'s story'),
      200,
      scrollable: _page,
    );
    await _openExercise(tester, 'Recall cards');
    expect(find.text('Picnic by the river'), findsOneWidget);
    expect(find.text('What happened?'), findsOneWidget);
    await _tapText(tester, 'Show me');
    expect(
      find.textContaining('We ate sandwiches and watched the boats go by.'),
      findsWidgets,
    );
    await _tapText(tester, 'I remembered');
    await _tapText(tester, 'Back');

    // Story Recall makes up its choices from other stories, so with only
    // one it says what it needs, rather than asking for a first story.
    await _openExercise(tester, 'Story Recall');
    expect(find.text(StoryRecallGame.needsAnotherText), findsOneWidget);
    await _back(tester);

    // A second story, and the day after that Story Recall asks about the
    // first as a quiz.
    await _openTab(tester, 'Today');
    await _tapText(tester, 'Tell today\'s story');
    await _enter(tester, 'Give it a short title', 'Tea with Joan');
    await _enter(tester, 'What happened?', 'Joan brought scones.');
    await _enter(tester, 'Who was there? (optional)', 'Joan');
    await _enter(tester, 'Where was it? (optional)', 'The garden centre');
    await _tapText(tester, 'Save my story');
    _comeBackAfter(2);
    await _restart(tester, kinfold);
    await _openExercise(tester, 'Story Recall');
    expect(
      find.textContaining(
        RegExp('"Picnic by the river"|"Tea with Joan"|Which story'),
      ),
      findsWidgets,
    );
    final options = find.descendant(
      of: find.byType(ExerciseExitGuard),
      matching: find.byType(OutlinedButton),
    );
    expect(options, findsAtLeastNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('d: My week: choose three things, save, do them, see the '
      'counts', (tester) async {
    final kinfold = _Kinfold(InMemoryStore())
      ..profile.setName('Margaret')
      ..profile.preferences = const Preferences(goals: {PractiseGoal.habits});
    await kinfold.start(tester);

    await _openTab(tester, 'My week');
    expect(find.text('Choose 3 to 5 things to do this week.'), findsOneWidget);
    // Two is not enough.
    await _tapText(tester, 'Meet someone in person for a chat');
    await _tapText(tester, 'Go to a group, class or club');
    expect(find.text('Chosen: 2 of 3 to 5.'), findsOneWidget);
    await _tapText(tester, 'Save my week');
    expect(find.text('Please choose at least 3 things first.'), findsOneWidget);
    await _tapText(tester, 'Phone or video call a friend or relative');
    expect(find.text('Chosen: 3 of 3 to 5.'), findsOneWidget);
    await _tapText(tester, 'Save my week');
    expect(kinfold.habits.thisWeek(), hasLength(3));
    expect(find.text('Habits done this week: 0 of 3.'), findsOneWidget);

    // Done once each: the meeting and the group count as done, the call
    // needs two.
    const call = 'Phone or video call a friend or relative';
    for (final habit in [
      'Meet someone in person for a chat',
      'Go to a group, class or club',
      call,
    ]) {
      await _didThis(tester, habit);
    }
    await _scrollToTop(tester);
    expect(find.text('Habits done this week: 2 of 3.'), findsOneWidget);
    expect(find.text('1 of 2 times.'), findsOneWidget);
    await _didThis(tester, call);
    await _scrollToTop(tester);
    expect(find.text('Habits done this week: 3 of 3.'), findsOneWidget);
    expect(
      find.text('You have done everything you planned this week.'),
      findsOneWidget,
    );

    // Progress and Today agree, and so does the saved plan after a restart.
    await _openTab(tester, 'Progress');
    expect(find.text('Habits done this week: 3 of 3.'), findsOneWidget);
    await _openTab(tester, 'Today');
    await tester.scrollUntilVisible(
      find.text('3 of 3 done this week.'),
      200,
      scrollable: _page,
    );
    final again = _Kinfold(kinfold.store);
    expect(again.habits.thisWeek().where((h) => h.done), hasLength(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('e: 200% text, dark mode and Reduce motion stay after a '
      'restart', (tester) async {
    // Kinfold follows the phone's dark mode.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final store = InMemoryStore();
    final first = _Kinfold(store)..profile.setName('Margaret');
    await first.start(tester);

    await _tap(tester, find.widgetWithText(TextButton, 'Settings'));
    for (var i = 0; i < 4; i++) {
      await _tapText(tester, 'Larger text');
    }
    expect(find.text('200%'), findsOneWidget);
    await _tap(tester, find.widgetWithText(SwitchListTile, 'Reduce motion'));
    expect(first.settings.reduceMotion, isTrue);

    // Closed and opened again: everything is read back from what was saved.
    await tester.pumpWidget(const SizedBox());
    final second = _Kinfold(store);
    await tester.pumpWidget(second.app);
    await tester.pumpAndSettle();
    expect(second.settings.textScale, 2.0);
    expect(second.settings.reduceMotion, isTrue);
    final today = tester.element(find.text('Hello, Margaret'));
    expect(MediaQuery.textScalerOf(today).scale(10), 20);
    expect(MediaQuery.disableAnimationsOf(today), isTrue);
    expect(Theme.of(today).brightness, Brightness.dark);

    // Pages change without moving, and Settings shows what was chosen.
    await tester.tap(find.widgetWithText(TextButton, 'Settings'));
    await tester.pump();
    await tester.pump();
    expect(find.text('200%'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.widgetWithText(SwitchListTile, 'Reduce motion'),
      200,
      scrollable: _page,
    );
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Reduce motion'),
          )
          .value,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('f: the reminder follows Your plan, and Delete everything '
      'takes it off the phone', (tester) async {
    final phone = FakeReminderScheduler();
    final kinfold = _Kinfold(InMemoryStore(), scheduler: phone)
      ..profile.setName('Margaret')
      ..profile.preferences = const Preferences(
        days: {1, 3, 5},
        timeOfDay: TimeOfDayChoice.afternoon,
      );
    await kinfold.start(tester);
    expect(phone.scheduled, isEmpty, reason: 'off by default');

    // Turned on in Your plan: one a day on the chosen days and time.
    await _tap(tester, find.widgetWithText(TextButton, 'Settings'));
    await _tapText(tester, 'Your name, goals, days and new words');
    await _tapText(tester, 'Remind me on my days');
    await _tapInDialog(tester, 'Continue');
    await kinfold.reminders.settled;
    expect(phone.permissionRequests, 1);
    expect(phone.scheduled.map((s) => s.weekday), [1, 3, 5]);
    expect(phone.scheduled.map((s) => (s.hour, s.minute)).toSet(), {(14, 0)});
    expect('${phone.title}: ${phone.body}', isNot(contains('brain')));

    // Different days: the reminders move with them.
    await _scrollToTop(tester);
    await _tap(tester, find.widgetWithText(CheckboxListTile, 'Wednesday'));
    await _tap(tester, find.widgetWithText(CheckboxListTile, 'Saturday'));
    await kinfold.reminders.settled;
    expect(phone.scheduled.map((s) => s.weekday), [1, 5, 6]);
    expect(kinfold.profile.preferences.weeklyGoalDays, 3);

    // Still on after a restart, and put back on the phone.
    final again = _Kinfold(kinfold.store, scheduler: phone);
    expect(again.reminders.isOn, isTrue);
    await again.reminders.start();
    expect(phone.scheduled.map((s) => s.weekday), [1, 5, 6]);

    // Delete everything: nothing is left on the phone.
    await _back(tester);
    await _tapText(tester, 'Your data');
    await _tap(tester, find.widgetWithText(FilledButton, 'Delete everything'));
    await _tapInDialog(tester, 'Delete everything');
    await tester.pumpAndSettle();
    expect(phone.scheduled, isEmpty);
    expect(kinfold.reminders.isOn, isFalse);
    expect(find.text('Welcome to Kinfold'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('g: Share a copy has the photo and the data; Delete '
      'everything then leaves nothing and returns to set-up', (tester) async {
    final docs = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('kinfold_journey_'),
    ))!;
    final temp = Directory('${docs.path}/temp')..createSync();
    final before = (
      PhotoStore.shared,
      PhotoStore.documentsPath,
      PhotoStore.temporaryPath,
      defaultShareSheet,
    );
    PhotoStore.shared = _RealFilePhotos(docs);
    PhotoStore.documentsPath = docs.path;
    PhotoStore.temporaryPath = temp.path;
    Archive? shared;
    defaultShareSheet = (params) async {
      shared = ZipDecoder().decodeBytes(
        await params.files!.single.readAsBytes(),
      );
      return const ShareResult('', ShareResultStatus.success);
    };
    addTearDown(() {
      PhotoStore.shared = before.$1;
      PhotoStore.documentsPath = before.$2;
      PhotoStore.temporaryPath = before.$3;
      defaultShareSheet = before.$4;
      docs.deleteSync(recursive: true);
    });

    final kinfold = _Kinfold(InMemoryStore());
    await kinfold.start(tester);
    await tester.enterText(find.byType(TextField), 'Margaret');
    await _tapText(tester, 'Let\'s begin');
    while (find.text('Next').evaluate().isNotEmpty) {
      await _tapText(tester, 'Next');
    }
    await _tapText(tester, 'Start using Kinfold');
    await _openExercise(tester, 'Family photos and stories');
    await _tapText(tester, 'Add a family photo');
    await _tapText(tester, 'Choose photo');
    await _enter(tester, 'Who is in the photo?', 'Ruth');
    await _tapText(tester, 'Save family photo');
    expect(File('${docs.path}/photo_0.png').existsSync(), isTrue);
    await _back(tester);
    await _openTab(tester, 'Today');

    // Share a copy: the zip holds the data and the photo itself.
    await _tap(tester, find.widgetWithText(TextButton, 'Settings'));
    await _tapText(tester, 'Your data');
    await _tapText(tester, ShareCopySection.shareLabel);
    for (var i = 0; i < 300 && shared == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    // Then the copy is cleaned up and the message shown: real file work,
    // so wait for it rather than a fixed time (slow on a busy machine).
    final done = find.text('Done. Your copy has gone where you chose.');
    for (var i = 0; i < 300 && done.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(shared, isNotNull, reason: 'the share sheet was not opened');
    final names = shared!.files.map((f) => f.name).toList();
    expect(names, contains('kinfold-data.json'));
    final photo = shared!.files.singleWhere(
      (f) => f.name.startsWith('photos/family/'),
    );
    expect(photo.name, contains('Ruth'));
    expect(photo.content, _tinyPng);
    final json = jsonDecode(
      utf8.decode(
        shared!.files.singleWhere((f) => f.name == 'kinfold-data.json').content,
      ),
    ) as Map<String, Object?>;
    expect(jsonEncode(json), contains('Ruth'));
    expect(jsonEncode(json), contains('Margaret'));
    await tester.pumpAndSettle();
    expect(done, findsOneWidget);
    // The copy made for sharing is not left behind.
    expect(temp.listSync(recursive: true).whereType<File>(), isEmpty);

    // Delete everything: no saved value, no photo, and set-up again.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await _tap(tester, find.widgetWithText(FilledButton, 'Delete everything'));
    await _tapInDialog(tester, 'Delete everything');
    // Real file work again: wait until it has finished and said so.
    final deleted = find.text(YourDataScreen.deletedMessage);
    for (var i = 0; i < 300 && deleted.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(deleted, findsOneWidget);
    expect(find.text('Welcome to Kinfold'), findsOneWidget);
    expect(kinfold.store.keys, isEmpty);
    expect(docs.listSync().whereType<File>(), isEmpty);

    // A restart finds nothing either.
    final again = _Kinfold(kinfold.store);
    expect(again.profile.name, isNull);
    expect(again.memories.memories, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('h: with a screen reader, sight-only exercises are hidden and '
      'a session still completes', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final kinfold = _Kinfold(InMemoryStore())..profile.setName('Margaret');
    await kinfold.start(tester);
    final handle = tester.ensureSemantics();

    const sightOnly = ['Quick Look', 'Quick Reactions', 'Colour Words'];
    for (final tab in ['Today', 'Exercises']) {
      await _openTab(tester, tab);
      await _scrollToTop(tester);
      for (var i = 0; i < 20; i++) {
        for (final title in sightOnly) {
          expect(find.text(title), findsNothing, reason: '$title on $tab');
        }
        final position = tester.state<ScrollableState>(_page).position;
        if (position.pixels >= position.maxScrollExtent) break;
        position.jumpTo(position.pixels + 300);
        await tester.pump();
      }
    }

    await _openTab(tester, 'Today');
    await _scrollToTop(tester);
    await _tapText(tester, 'Short session (about 12 minutes)');
    expect(find.text('1 of 2: Recall cards'), findsOneWidget);
    await _playUntil(
      tester,
      find.text('Done. That\'s today\'s session finished.'),
    );
    expect(
      kinfold.progress.sessions.map((s) => s.taskId),
      everyElement(startsWith('challenge_')),
    );
    await _tapText(tester, 'Back to Today');
    await _scrollToTop(tester);
    expect(find.text('Days practised this week: 1 of 3.'), findsOneWidget);
    expect(find.textContaining('Today\'s session is done.'), findsOneWidget);
    handle.dispose();
    expect(tester.takeException(), isNull);
  });
}

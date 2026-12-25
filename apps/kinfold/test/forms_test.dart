// Forms, confirmations and leaving an exercise, as a first-time user
// meets them.
import 'dart:async';

import 'package:cognikit/cognikit.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/family/add_memory_screen.dart';
import 'package:kinfold/features/games/exercise_exit_guard.dart';
import 'package:kinfold/features/memory_lane/memory_lane_game.dart';
import 'package:kinfold/features/session/session_plan.dart';
import 'package:kinfold/features/session/session_screen.dart';
import 'package:kinfold/features/stories/tell_story_screen.dart';
import 'package:kinfold/theme.dart';
import 'package:kinfold/widgets/confirm_dialog.dart';
import 'package:kinfold/widgets/form_text_field.dart';
import 'package:material_ui/material_ui.dart';

import 'accessibility_test.dart' show contrast;
import 'app_test.dart' show openGame, pumpApp, tapVisible;

class _FakePhotos extends PhotoStore {
  @override
  Future<String?> pick(ImageSource source) async => 'photo.jpg';

  @override
  Future<void> delete(String? saved) async {}
}

Future<void> _pumpScreen(
  WidgetTester tester,
  Widget screen, {
  StoryRepository? stories,
  MemoryRepository? memories,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      memories: memories ?? MemoryRepository(),
      progress: ProgressStore(),
      stories: stories ?? StoryRepository(),
      profile: Profile(name: 'Ada'),
      child: MaterialApp(theme: kinfoldTheme(Brightness.light), home: screen),
    ),
  );
}

Finder _error(String text) => find.text(text, skipOffstage: false);

void main() {
  group('error messages go once the box is filled in', () {
    testWidgets('Tell today\'s story', (tester) async {
      final stories = StoryRepository();
      await _pumpScreen(tester, const TellStoryScreen(), stories: stories);
      await tapVisible(tester, 'Save my story');
      // Only the title and what happened are needed.
      expect(_error('Please fill this in'), findsNWidgets(2));
      expect(stories.stories, isEmpty);

      final fields = find.byType(TextFormField, skipOffstage: false);
      await tester.enterText(fields.at(0), 'M');
      await tester.pump();
      expect(_error('Please fill this in'), findsNWidgets(1));

      // Emptied again: no new message until Save.
      await tester.enterText(fields.at(0), '');
      await tester.pump();
      expect(_error('Please fill this in'), findsNWidgets(1));
      await tapVisible(tester, 'Save my story');
      expect(_error('Please fill this in'), findsNWidgets(2));

      // Saved with who and where left empty.
      await tester.enterText(fields.at(0), 'Market day');
      await tester.enterText(fields.at(1), 'Bought okra.');
      await tapVisible(tester, 'Save my story');
      expect(stories.stories.single.who, isEmpty);
    });

    testWidgets('Add a family photo', (tester) async {
      final memories = MemoryRepository();
      await _pumpScreen(
        tester,
        AddMemoryScreen(photos: _FakePhotos()),
        memories: memories,
      );
      final save = find.text('Save family photo');
      await tester.scrollUntilVisible(
        save,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tapVisible(tester, 'Save family photo');
      expect(memories.memories, isEmpty);
      final who = find.descendant(
        of: find.widgetWithText(FormTextField, 'Who is in the photo?'),
        matching: find.byType(TextFormField),
      );
      await tester.scrollUntilVisible(
        who,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      Finder whoError() =>
          find.descendant(of: who, matching: find.text('Please fill this in'));
      expect(whoError(), findsOneWidget);
      await tester.enterText(who, 'Amara');
      await tester.pump();
      expect(whoError(), findsNothing);
      // It was the only box needed.
      expect(find.text('Please fill this in'), findsNothing);
    });
  });

  group('on a small phone at 200% text, Save checks every box', () {
    // A lazy list drops boxes scrolled far out of view, and a form only
    // checks the boxes that are built, so an empty name could be saved.
    Future<void> pumpSmall(
      WidgetTester tester,
      Widget screen, {
      StoryRepository? stories,
      MemoryRepository? memories,
    }) async {
      tester.view.physicalSize = const Size(320, 568) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          memories: memories ?? MemoryRepository(),
          progress: ProgressStore(),
          stories: stories ?? StoryRepository(),
          profile: Profile(name: 'Ada'),
          child: MaterialApp(
            theme: kinfoldTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Scrolls down to [label] and taps it, as a person would.
    Future<void> scrollAndTap(WidgetTester tester, String label) async {
      final finder = find.text(label);
      await tester.scrollUntilVisible(
        finder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('Add a family photo', (tester) async {
      final memories = MemoryRepository();
      await pumpSmall(
        tester,
        AddMemoryScreen(photos: _FakePhotos()),
        memories: memories,
      );
      await scrollAndTap(tester, 'Save family photo');
      expect(memories.memories, isEmpty);
      expect(find.byType(AddMemoryScreen), findsOneWidget);
      // The box that needs filling in is brought into view.
      expect(find.text('Please fill this in').hitTestable(), findsOneWidget);
    });
  });

  group('Tell today\'s story', () {
    testWidgets('says before Save that all four boxes are needed', (
      tester,
    ) async {
      await _pumpScreen(tester, const TellStoryScreen());
      expect(find.text(TellStoryScreen.whichBoxesNeeded), findsOneWidget);
      // At the top, above the first box.
      expect(
        tester.getTopLeft(find.text(TellStoryScreen.whichBoxesNeeded)).dy,
        lessThan(tester.getTopLeft(find.byType(TextFormField).first).dy),
      );
    });

    testWidgets('editing a story says it too', (tester) async {
      await _pumpScreen(
        tester,
        TellStoryScreen(
          editing: Story(
            id: 's1',
            toldAt: DateTime(2026, 12, 20),
            title: 'Market day',
            text: 'Bought okra.',
            who: 'Grace',
            where: 'The market',
          ),
        ),
      );
      expect(find.text(TellStoryScreen.whichBoxesNeeded), findsOneWidget);
    });
  });

  group('confirmations', () {
    Future<bool?> open(WidgetTester tester, Brightness brightness) async {
      bool? answer;
      await tester.pumpWidget(
        MaterialApp(
          theme: kinfoldTheme(brightness),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async => answer = await confirmDialog(
                    context,
                    title: 'Delete everything?',
                    content: 'This cannot be undone.',
                    keepLabel: 'Keep my data',
                    actionLabel: 'Delete everything',
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      return answer;
    }

    for (final brightness in Brightness.values) {
      testWidgets('keep is the filled button, delete is a red outlined '
          'button with words at 7:1 (${brightness.name})', (tester) async {
        await open(tester, brightness);
        final scheme = kinfoldColorScheme(brightness);
        final keep = find.widgetWithText(FilledButton, 'Keep my data');
        final delete = find.widgetWithText(OutlinedButton, 'Delete everything');
        expect(keep, findsOneWidget);
        expect(delete, findsOneWidget);
        expect(
          find.widgetWithText(FilledButton, 'Delete everything'),
          findsNothing,
        );

        final dialog = tester
            .widget<Material>(
              find
                  .descendant(
                    of: find.byType(AlertDialog),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color!;
        final buttonFill = tester
            .widget<Material>(
              find
                  .descendant(of: delete, matching: find.byType(Material))
                  .first,
            )
            .color;
        final background = buttonFill == null || buttonFill.a == 0
            ? dialog
            : buttonFill;
        final label = tester
            .renderObject<RenderParagraph>(find.text('Delete everything'))
            .text
            .style!
            .color!;
        expect(label, destructiveColours(scheme).label);
        expect(contrast(label, background), greaterThanOrEqualTo(7));
        // It reads as a warning: a strong, dark red behind or in the words,
        // not the pale pink of the dark theme's error colour.
        final red = HSLColor.fromColor(
          brightness == Brightness.dark ? background : label,
        );
        expect(red.hue < 15 || red.hue > 345, isTrue, reason: '${red.hue}');
        expect(red.saturation, greaterThan(0.6));
        expect(red.lightness, lessThan(0.4));
        // Its edge stands out from the dialog (3:1 for graphics).
        final edge = destructiveColours(scheme).edge!;
        expect(contrast(edge, dialog), greaterThanOrEqualTo(3));
        for (final button in [keep, delete]) {
          final size = tester.getSize(button);
          expect(size.height, greaterThanOrEqualTo(48));
          expect(size.width, greaterThanOrEqualTo(48));
        }
      });
    }

    test('a filled delete button is deep red with words at 7:1', () {
      for (final brightness in Brightness.values) {
        final c = destructiveColours(
          kinfoldColorScheme(brightness),
          filled: true,
        );
        expect(contrast(c.label, c.fill!), greaterThanOrEqualTo(7));
        final red = HSLColor.fromColor(c.fill!);
        expect(red.hue < 15 || red.hue > 345, isTrue, reason: brightness.name);
        expect(red.lightness, lessThan(0.4), reason: brightness.name);
      }
    });

    testWidgets('only the destructive button says yes', (tester) async {
      bool? answer;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  FilledButton(
                    onPressed: () async => answer = await confirmDialog(
                      context,
                      title: 'Delete this story?',
                      content: 'It will be removed.',
                      keepLabel: 'Keep it',
                      actionLabel: 'Delete',
                    ),
                    child: const Text('Open'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();
      expect(answer, isFalse);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tapAt(Offset.zero); // Outside the dialog.
      await tester.pumpAndSettle();
      expect(answer, isFalse);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });
  });

  group('back in the middle of an exercise', () {
    Finder dialog() => find.text(ExerciseExitGuard.title);

    testWidgets('leaves at once from the intro', (tester) async {
      await pumpApp(tester);
      await openGame(tester, 'Quick Reactions');
      expect(find.text('Start'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
      expect(find.text('Start'), findsNothing);
    });

    testWidgets('asks after Start; Keep going carries on, paused meanwhile', (
      tester,
    ) async {
      final progress = ProgressStore();
      await pumpApp(tester, progress: progress);
      await openGame(tester, 'Quick Reactions');
      await tester.tap(find.text('Start'));
      await tester.pump();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(dialog(), findsOneWidget);
      expect(find.text(ExerciseExitGuard.message), findsOneWidget);
      // The safe choice is the big one.
      expect(
        find.widgetWithText(FilledButton, ExerciseExitGuard.keepGoing),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(OutlinedButton, ExerciseExitGuard.stop),
        findsOneWidget,
      );
      // The trial waits rather than running out behind the question.
      expect(find.text('Paused'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Missed that one. Ready?'), findsNothing);

      await tester.tap(find.text(ExerciseExitGuard.keepGoing));
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
      expect(find.text('Quick Reactions'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text(ExerciseExitGuard.stop));
      await tester.pumpAndSettle();
      expect(find.text('Quick Reactions'), findsWidgets); // The card.
      expect(find.byType(ExerciseExitGuard), findsNothing);
      expect(progress.sessionsFor(ReactionTimeTask.taskId), isEmpty);
    });

    testWidgets('Memory Lane asks from the first question', (tester) async {
      final progress = ProgressStore();
      await pumpApp(tester, progress: progress);
      await openGame(tester, 'Memory Lane');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(dialog(), findsOneWidget);
      await tester.tap(find.text(ExerciseExitGuard.stop));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseExitGuard), findsNothing);
      expect(progress.sessionsFor(MemoryLaneGame.taskId), isEmpty);
    });

    testWidgets('Memory Lane with nothing to ask leaves at once', (
      tester,
    ) async {
      await pumpApp(tester, memories: MemoryRepository());
      await openGame(tester, 'Memory Lane');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
      expect(find.byType(ExerciseExitGuard), findsNothing);
    });

    testWidgets('recall cards save as they go, so never ask', (tester) async {
      await pumpApp(tester);
      await openGame(tester, 'Recall cards');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(dialog(), findsNothing);
      expect(find.byType(ExerciseExitGuard), findsNothing);
    });

    testWidgets('in a session too; Stop on the last one ends it', (
      tester,
    ) async {
      final progress = ProgressStore();
      await pumpApp(tester, progress: progress);
      // Straight to today's challenge, the third exercise.
      unawaited(
        SessionScreen.open(
          tester.element(find.byType(HomeShell)),
          SessionKind.short,
          startAt: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('3 of 3'), findsOneWidget);
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(dialog(), findsOneWidget);
      await tester.tap(find.text(ExerciseExitGuard.stop));
      await tester.pumpAndSettle();
      // The last exercise: the session ends, saying so.
      expect(find.textContaining('stopped. That\'s the end'), findsOneWidget);
      expect(progress.sessions, isEmpty);
      await tester.tap(find.text('Back to Today'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeShell), findsOneWidget);
    });

    testWidgets('in a session, Stop goes on to the next exercise', (
      tester,
    ) async {
      final progress = ProgressStore();
      await pumpApp(tester, progress: progress);
      unawaited(
        SessionScreen.open(
          tester.element(find.byType(HomeShell)),
          SessionKind.standard,
          startAt: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('3 of 5'), findsOneWidget);
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(dialog(), findsOneWidget);
      await tester.tap(find.text(ExerciseExitGuard.stop));
      await tester.pumpAndSettle();
      expect(
        find.text('Today\'s challenge stopped. Next: Quick Look.'),
        findsOneWidget,
      );
      // Not a tick, which reads as "done", and nothing that seems to
      // contradict "Your answers so far won't be kept".
      expect(find.byIcon(Icons.check_circle_outline_rounded), findsNothing);
      expect(find.textContaining('What you have done is saved'), findsNothing);
      expect(
        find.textContaining('Exercises you finished are saved'),
        findsOneWidget,
      );
      expect(progress.sessions, isEmpty);
      await tester.tap(find.text('Carry on'));
      await tester.pumpAndSettle();
      expect(find.textContaining('4 of 5'), findsOneWidget);
    });
  });
}

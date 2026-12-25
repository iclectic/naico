// Checks what TalkBack and VoiceOver users hear: headings to move between
// sections, labels on photos, exercise cards read as one sentence, and
// feedback announced as it appears.
import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/content/habit_suggestions.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/daily_photo/photos_of_the_day_screen.dart';
import 'package:kinfold/features/games/game_catalog.dart';
import 'package:kinfold/features/games/games_screen.dart';
import 'package:kinfold/features/home/welcome_screen.dart';
import 'package:kinfold/features/memory_lane/memory_lane_game.dart';
import 'package:kinfold/features/recall/recall_quiz.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';

import 'package:kinfold/features/stories/story_recall_game.dart';
import 'package:kinfold/widgets/confirm_dialog.dart';
import 'package:kinfold/widgets/heading.dart';
import 'package:kinfold/widgets/memory_photo.dart';
import 'package:material_ui/material_ui.dart';

const _phone = Size(390, 844);

void _phoneView(WidgetTester tester) {
  tester.view.physicalSize = _phone * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _pumpApp(
  WidgetTester tester, {
  Profile? profile,
  DailyPhotoStore? dailyPhotos,
}) async {
  _phoneView(tester);
  await tester.pumpWidget(
    KinfoldApp(
      profile: profile ?? Profile(name: 'Ngozi'),
      memories: MemoryRepository(initial: demoMemories),
      stories: StoryRepository(initial: demoStories()),
      progress: ProgressStore(initial: demoHistory(), isDemo: true),
      settings: AppSettings(),
      dailyPhotos: dailyPhotos,
    ),
  );
  await tester.pumpAndSettle();
}

/// Hosts [child] with the app's data, without the tabs around it.
///
/// With [photosOnly], there are no stories or photos of the day, so recall
/// cards ask about the family photos.
Future<void> _pumpScreen(
  WidgetTester tester,
  Widget child, {
  bool photosOnly = false,
  RecallStore? recall,
}) async {
  _phoneView(tester);
  await tester.pumpWidget(
    AppScope(
      memories: MemoryRepository(
        initial: photosOnly ? _withPhotos(demoMemories) : demoMemories,
      ),
      progress: ProgressStore(),
      stories: StoryRepository(initial: photosOnly ? [] : demoStories()),
      profile: Profile(name: 'Ngozi'),
      recall: recall ?? RecallStore(),
      dailyPhotos: photosOnly ? DailyPhotoStore() : _samplePhotos(),
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
  await tester.pumpAndSettle();
}

/// [memories] with a photo each: recall cards ask only about photos.
List<FamilyMemory> _withPhotos(List<FamilyMemory> memories) => [
  for (final m in memories)
    FamilyMemory(
      id: m.id,
      personName: m.personName,
      relationship: m.relationship,
      place: m.place,
      year: m.year,
      caption: m.caption,
      addedBy: m.addedBy,
      scene: m.scene,
      imagePath: 'photo_${m.id}.jpg',
    ),
];

DailyPhotoStore _samplePhotos() => DailyPhotoStore(
  initial: [
    DailyPhoto(
      id: 'p1',
      takenOn: DateTime(2026, 6, 10),
      imagePath: 'photo_p1.jpg',
      note: 'A robin on the fence',
    ),
  ],
);

/// Labels of every heading the screen reader can reach now.
List<String> _headings(WidgetTester tester) {
  final header = isSemantics(isHeader: true);
  return [
    for (final node
        in find.semantics
            .byPredicate((node) => header.matches(node, {}))
            .evaluate())
      if (!node.isInvisible) node.label,
  ];
}

/// Expects [text] to be read as a heading, and to be one the screen reader
/// can reach.
void _expectHeading(WidgetTester tester, String text) {
  expect(
    tester.getSemantics(
      find.descendant(of: find.byType(Heading), matching: find.text(text)),
    ),
    isSemantics(isHeader: true, label: text),
    reason: '"$text" should be a heading',
  );
  expect(_headings(tester), contains(text));
}

Future<void> _openTab(WidgetTester tester, String tab) async {
  await tester.tap(find.widgetWithText(NavigationDestination, tab));
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into view in the first list on screen.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

Future<void> _tapInList(WidgetTester tester, Finder finder) async {
  await _scrollTo(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('headings', () {
    testWidgets('Today: greeting, session and exercises', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      _expectHeading(tester, 'Hello, Ngozi');
      _expectHeading(tester, 'Today\'s session');
      await _scrollTo(tester, find.text('Today\'s exercises'));
      _expectHeading(tester, 'Today\'s exercises');
      handle.dispose();
    });

    testWidgets('Exercises', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await _openTab(tester, 'Exercises');
      await _scrollTo(tester, find.text('All exercises'));
      _expectHeading(tester, 'All exercises');
      handle.dispose();
    });

    testWidgets('My week: the plan and each category', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await _openTab(tester, 'My week');
      _expectHeading(tester, 'Choose 3 to 5 things to do this week.');
      final first = HabitCategory.values.first.label;
      await _scrollTo(tester, find.text(first));
      _expectHeading(tester, first);
      handle.dispose();
    });

    testWidgets('Progress cards', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await _openTab(tester, 'Progress');
      // The My week card leads; each exercise card has its title.
      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byType(Card),
            matching: find.text('My week'),
          ),
        ),

        isSemantics(isHeader: true),
      );
      final played = gameCatalog.firstWhere((g) => g.inProgress);
      await _scrollTo(tester, find.text(played.title));
      _expectHeading(tester, played.title);
      handle.dispose();
    });

    testWidgets('Family: each memory', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await _openTab(tester, 'Exercises');
      await _tapInList(tester, find.text('Family photos and stories'));
      final m = demoMemories.last;
      final title = '${m.personName}, ${m.relationship}';
      await _scrollTo(tester, find.text(title));
      _expectHeading(tester, title);
      handle.dispose();
    });

    testWidgets('Settings and Your plan sections', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      _expectHeading(tester, 'Text size');
      await _scrollTo(tester, find.text('Movement'));
      _expectHeading(tester, 'Movement');
      await _tapInList(
        tester,
        find.text('Your name, goals, days and new words'),
      );
      expect(_headings(tester).length, greaterThan(1));
      handle.dispose();
    });

    testWidgets('Your data and the info pages', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await _tapInList(tester, find.text('Your data'));
      _expectHeading(tester, 'Copy my data');
      await _scrollTo(tester, find.text('Delete everything'));
      _expectHeading(tester, 'Delete everything');
      await tester.pageBack();
      await tester.pumpAndSettle();

      await _tapInList(tester, find.text('What the research says'));
      await _scrollTo(tester, find.text('What it does not show').first);
      expect(
        tester.getSemantics(find.text('What it does not show').first),
        isSemantics(isHeader: true),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Only the page title: its app bar is the heading.
      await _tapInList(tester, find.text('Worried about your memory?'));
      expect(_headings(tester), contains('Worried about your memory?'));
      handle.dispose();
    });

    testWidgets('Photography course weeks', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await _openTab(tester, 'Exercises');
      await _tapInList(tester, find.text('Photography course'));
      final week = find.textContaining(RegExp(r'^Week 1: '));
      await _scrollTo(tester, week);
      expect(tester.getSemantics(week), isSemantics(isHeader: true));
      handle.dispose();
    });

    testWidgets('the recall card question', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(
        tester,
        RecallCardsScreen(clock: () => DateTime(2026, 6, 10, 9)),
      );
      final question = find.textContaining('?').first;
      await _scrollTo(tester, question);
      expect(tester.getSemantics(question), isSemantics(isHeader: true));
      handle.dispose();
    });

    testWidgets('each set-up step', (tester) async {
      final handle = tester.ensureSemantics();
      _phoneView(tester);
      await tester.pumpWidget(
        KinfoldApp(
          profile: Profile(),
          memories: MemoryRepository(),
          stories: StoryRepository(),
          progress: ProgressStore(),
          settings: AppSettings(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget);
      _expectHeading(tester, 'Welcome to Kinfold');

      await tester.enterText(find.byType(TextField), 'Ngozi');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      _expectHeading(tester, 'Is this text easy to read?');
      handle.dispose();
    });
  });

  group('dialogs', () {
    /// Labels in the order a screen reader moves through them.
    List<String> readingOrder(WidgetTester tester) => [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.label.isNotEmpty) node.label,
    ];

    testWidgets('a confirmation reads its question, then what happens, then '
        'the buttons, and nothing behind it', (tester) async {
      final handle = tester.ensureSemantics();
      _phoneView(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => confirmDialog(
                    context,
                    title: 'Delete this story?',
                    content: 'It will be removed from this device.',
                    keepLabel: 'Keep it',
                    actionLabel: 'Delete',
                  ),
                  child: const Text('Behind the dialog'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Behind the dialog'));
      await tester.pumpAndSettle();
      expect(readingOrder(tester), [
        'Delete this story?',
        'It will be removed from this device.',
        'Delete',
        'Keep it',
        // The area around the dialog, which closes it, keeping things.
        'Dismiss',
      ]);
      // The dialog is announced by its question when it opens.
      expect(
        find.semantics.byPredicate(
          (n) =>
              n.flagsCollection.scopesRoute &&
              n.flagsCollection.namesRoute &&
              n.label == 'Delete this story?',
        ),
        findsOne,
      );
      handle.dispose();
    });

    testWidgets('Edit note reads its question, the box, then Cancel and Save', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester, dailyPhotos: _samplePhotos());
      await _openTab(tester, 'Exercises');
      await _tapInList(tester, find.text('Family photos and stories'));
      await _tapInList(tester, find.text('Photos of the day'));
      await _tapInList(
        tester,
        find.widgetWithText(OutlinedButton, 'Edit note'),
      );
      final order = readingOrder(tester);
      expect(order.first, 'What is it, and where?');
      expect(order.sublist(order.length - 3), ['Cancel', 'Save', 'Dismiss']);
      expect(order.indexWhere((l) => l.contains('Your note')), 1);
      expect(
        find.semantics.byPredicate(
          (n) =>
              n.flagsCollection.namesRoute &&
              n.label == 'What is it, and where?',
        ),
        findsOne,
      );
      handle.dispose();
    });
  });

  group('photos', () {
    testWidgets('family photos are labelled once, without repeating the text', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await _openTab(tester, 'Exercises');
      await _tapInList(tester, find.text('Family photos and stories'));
      final m = demoMemories.last;
      final label = MemoryPhoto.describe(m);
      expect(label, contains(m.personName));
      expect(label, contains(m.place));
      expect(label, contains('${m.year}'));
      await _scrollTo(tester, find.text('${m.personName}, ${m.relationship}'));
      // On the Family page the details are written beside the photo, so
      // the photo itself is only "Photo", not read out twice.
      expect(find.bySemanticsLabel(label), findsNothing);
      final photos = find.bySemanticsLabel('Photo');
      expect(photos, findsWidgets);
      expect(
        tester.getSemantics(photos.first),
        isSemantics(isImage: true, label: 'Photo'),
      );
      handle.dispose();
    });

    test('labels read naturally', () {
      expect(
        MemoryPhoto.describe(demoMemories.first),
        'Photo of Amara, your granddaughter, at Brighton beach, 2019',
      );
      expect(
        MemoryPhoto.describe(
          const FamilyMemory(
            id: 'x',
            personName: '',
            relationship: '',
            place: '',
            year: 0,
            caption: '',
            addedBy: '',
          ),
        ),
        'Family photo',
      );
    });

    testWidgets('photos of the day: the date is read once, from the heading', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(
        tester,
        PhotosOfTheDayScreen(clock: () => DateTime(2026, 6, 12)),
      );
      final photo = find.bySemanticsLabel('Your photo of the day');
      expect(photo, findsOneWidget);
      expect(tester.getSemantics(photo), isSemantics(isImage: true));
      expect(find.text('Wednesday 10 June'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a recall card photo leaves out the answer', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(
        tester,
        RecallCardsScreen(clock: () => DateTime(2026, 6, 10, 9)),
        photosOnly: true,
        // A "where" card due for review comes first, then new "who" cards.
        recall: RecallStore(
          initial: [
            CardState(
              cardId: 'memory:${demoMemories.first.id}:where',
              step: 0,
              dueDate: DateTime(2026, 6, 10),
              firstSeen: DateTime(2026, 6, 9),
              lastSeen: DateTime(2026, 6, 9),
            ),
          ],
        ),
      );
      // Go through the cards until both kinds of question have been seen.
      final seen = <String>{};
      for (var i = 0; i < 12 && seen.length < 2; i++) {
        if (find.byType(MemoryPhoto).evaluate().isEmpty) break;
        final photo = tester.widget<MemoryPhoto>(find.byType(MemoryPhoto));
        final m = photo.memory;
        final label = photo.semanticsLabel;
        if (find.text('Who is this?').evaluate().isNotEmpty) {
          seen.add('who');
          expect(label, isNot(contains(m.personName)));
          expect(label, isNot(contains(m.relationship)));
          expect(label, contains(m.place));
        } else if (find.text('Where was this taken?').evaluate().isNotEmpty) {
          seen.add('where');
          expect(label, isNot(contains(m.place)));
          expect(label, isNot(contains('${m.year}')));
          expect(label, contains(m.personName));
        }
        expect(find.bySemanticsLabel(label), findsOneWidget);
        await tester.tap(find.text('Show me'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('I remembered'));
        await tester.tap(find.text('I remembered'));
        await tester.pumpAndSettle();
      }
      expect(seen, {'who', 'where'});
      handle.dispose();
    });

    testWidgets('a Memory Lane photo leaves out the answer', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(
        tester,
        MemoryLaneGame(
          memories: demoMemories,
          onComplete: (_) {},
          random: Random(1),
        ),
      );
      expect(
        find.bySemanticsLabel('The photo for this question'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('exercise cards', () {
    testWidgets('a card reads its title and description together', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final game = gameCatalog.firstWhere((g) => g.inExercises);
      await _pumpScreen(tester, ListView(children: [GameCard(game: game)]));
      final node = tester.getSemantics(find.text(game.title));
      expect(
        node,
        isSemantics(
          label: '${game.title}\n${game.description}\n${game.skill}',
          isButton: true,
          hasTapAction: true,
        ),
      );
      // The description is part of the card, not a node of its own.
      expect(tester.getSemantics(find.text(game.description)), same(node));
      handle.dispose();
    });

    testWidgets('Played today is read with the card', (tester) async {
      final handle = tester.ensureSemantics();
      final game = gameCatalog.firstWhere((g) => g.inExercises);
      await _pumpScreen(
        tester,
        ListView(children: [GameCard(game: game, playedToday: true)]),
      );
      expect(
        tester.getSemantics(find.text(game.title)),
        matchesSemantics(
          label:
              '${game.title}\n${game.description}\n${game.skill}\n'
              'Played today',
          isButton: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('link cards do not read out icon names', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);
      await _openTab(tester, 'Exercises');
      final node = tester.getSemantics(find.text('Photography course'));
      expect(
        node,
        isSemantics(
          label:
              'Photography course\n'
              'Eight short ideas to try with Photo of the day.',
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });
  });

  group('feedback is announced', () {
    testWidgets('a challenge answer', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(
        tester,
        EverydayMathsChallenge(onComplete: (_) {}, random: Random(3)),
      );
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(OutlinedButton).first);
      await tester.pumpAndSettle();
      final feedback = find.textContaining(RegExp(r'^(Right\.|Not this time)'));
      expect(feedback, findsOneWidget);
      expect(tester.getSemantics(feedback), isSemantics(isLiveRegion: true));
      handle.dispose();
    });

    testWidgets('Switching', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(
        tester,
        SwitchingChallenge(onComplete: (_) {}, random: Random(1)),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(find.byType(FilledButton).first);
      await tester.pump();
      final feedback = find.byKey(const ValueKey('switching-feedback'));
      expect(
        tester.widget<Text>(feedback).data,
        matches(RegExp(r'^(Right\.|Not this time)')),
      );
      expect(tester.getSemantics(feedback), isSemantics(isLiveRegion: true));
      // Stop the timers.
      await tester.pumpWidget(const SizedBox());
      handle.dispose();
    });

    testWidgets('Colour Words announces each word', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(
        tester,
        StroopTask(onComplete: (_) {}, random: Random(1)),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      final word = find.bySemanticsLabel(RegExp(r'^The word \w+ in \w+ ink$'));
      expect(word, findsOneWidget);
      expect(tester.getSemantics(word), isSemantics(isLiveRegion: true));
      await tester.pumpWidget(const SizedBox());
      handle.dispose();
    });

    for (final (name, game) in <(String, Widget Function())>[
      (
        'Memory Lane',
        () => MemoryLaneGame(
          memories: demoMemories,
          onComplete: (_) {},
          random: Random(1),
        ),
      ),
      (
        'Story Recall',
        () => StoryRecallGame(
          stories: demoStories(),
          memories: demoMemories,
          onComplete: (_) {},
          random: Random(1),
        ),
      ),
    ]) {
      testWidgets('$name: the story after an answer', (tester) async {
        final handle = tester.ensureSemantics();
        await _pumpScreen(tester, game());
        await tester.tap(find.byType(OutlinedButton).first);
        await tester.pumpAndSettle();
        final reveal = find.byType(RevealCard);
        expect(reveal, findsOneWidget);
        final headline = find.descendant(
          of: reveal,
          matching: find.byType(Text),
        );
        expect(
          tester.getSemantics(headline.first),
          isSemantics(isLiveRegion: true),
        );
        handle.dispose();
      });
    }

    testWidgets('recall cards: the answer is announced once', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpScreen(
        tester,
        RecallCardsScreen(clock: () => DateTime(2026, 6, 10, 9)),
      );
      tester.takeAnnouncements();
      await _tapInList(tester, find.text('Show me'));
      final said = tester.takeAnnouncements();
      expect(said, hasLength(1));
      expect(said.single.message, startsWith('The answer: '));
      // Announced, so the answer is not a live region as well: that would
      // say it twice.
      final live = isSemantics(isLiveRegion: true);
      expect(
        find.semantics.byPredicate((node) => live.matches(node, {})),
        findsNothing,
      );
      handle.dispose();
    });
  });
}

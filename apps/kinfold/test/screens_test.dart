import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/family/add_memory_screen.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:kinfold/features/games/game_catalog.dart';
import 'package:kinfold/features/games/game_runner_screen.dart';
import 'package:kinfold/widgets/memory_photo.dart';
import 'package:kinfold/widgets/form_text_field.dart';
import 'package:material_ui/material_ui.dart';

/// Hosts [child] under an [AppScope] on a phone-sized screen.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  MemoryRepository? memories,
  ProgressStore? progress,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      memories: memories ?? MemoryRepository(initial: demoMemories),
      progress: progress ?? ProgressStore(),
      stories: StoryRepository(),
      profile: Profile(name: 'Ada'),
      child: MaterialApp(home: child),
    ),
  );
}

GameInfo _game(String taskId) =>
    gameCatalog.firstWhere((g) => g.taskId == taskId);

/// Opens [game] from a launcher screen, like the Games tab does.
Widget _launcher(GameInfo game) => Builder(
  builder: (context) => Scaffold(
    body: Center(
      child: TextButton(
        onPressed: () => GameRunnerScreen.open(context, game),
        child: const Text('launch'),
      ),
    ),
  ),
);

void main() {
  group('GameRunnerScreen', () {
    testWidgets('unknown games show a message instead of crashing', (
      tester,
    ) async {
      final game = GameInfo(
        taskId: 'mystery',
        title: 'Mystery',
        description: '',
        icon: Icons.help,
        skill: '',
        metric: gameCatalog.first.metric,
      );
      await _pump(tester, GameRunnerScreen(game: game));
      expect(find.text('Mystery'), findsOneWidget);
      expect(find.text('Unknown game mystery'), findsOneWidget);
    });

    testWidgets('every catalogue game opens its own task', (tester) async {
      for (final game in gameCatalog) {
        await _pump(tester, GameRunnerScreen(game: game));
        expect(find.widgetWithText(AppBar, game.title), findsOneWidget);
        expect(find.textContaining('Unknown game'), findsNothing);
      }
    });

    testWidgets('a finished task is saved to progress once', (tester) async {
      final progress = ProgressStore();
      await _pump(
        tester,
        _launcher(_game(NBackTask.taskId)),
        progress: progress,
      );
      await tester.tap(find.text('launch'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      // Default 20 letters of 2.5 s each, never pressing "Same".
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 2000));
        await tester.pump(const Duration(milliseconds: 500));
      }
      await tester.pumpAndSettle();
      final session = progress.sessions.single;
      expect(session.taskId, NBackTask.taskId);
      expect(session.trials, hasLength(19));
    });

    testWidgets('a quick double tap on Finish saves only one session', (
      tester,
    ) async {
      final progress = ProgressStore();
      await _pump(
        tester,
        _launcher(_game('memory_lane')),
        progress: progress,
        memories: MemoryRepository(initial: demoMemories),
      );
      await tester.tap(find.text('launch'));
      await tester.pumpAndSettle();
      final scrollable = find.byType(Scrollable).last;
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byType(OutlinedButton).first);
        await tester.pump();
        final next = find.text(i == 4 ? 'Finish' : 'Next');
        await tester.scrollUntilVisible(next, 200, scrollable: scrollable);
        await tester.pumpAndSettle();
        if (i < 4) {
          await tester.tap(next);
          await tester.pumpAndSettle();
        }
      }
      // Double tap: the second tap lands while the result page animates in.
      await tester.tap(find.text('Finish'));
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.text('Finish'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(progress.sessions, hasLength(1));
    });
  });

  group('AddMemoryScreen validation', () {
    Future<MemoryRepository> open(WidgetTester tester) async {
      final memories = MemoryRepository();
      await _pump(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddMemoryScreen()),
              ),
              child: const Text('open'),
            ),
          ),
        ),
        memories: memories,
      );
      // Tall enough that every field and its error stay built.
      tester.view.physicalSize = const Size(1080, 8000);
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return memories;
    }

    Future<void> fill(WidgetTester tester, List<String> values) async {
      final fields = find.byType(TextFormField);
      final scrollable = find.byType(Scrollable).first;
      for (var i = 0; i < values.length; i++) {
        await tester.scrollUntilVisible(
          fields.at(i),
          100,
          scrollable: scrollable,
        );
        await tester.enterText(fields.at(i), values[i]);
      }
    }

    Future<void> save(WidgetTester tester) async {
      final button = find.text('Save family photo');
      await tester.scrollUntilVisible(
        button,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    String yearError() =>
        'Enter a year between 1900 and ${DateTime.now().year}';

    testWidgets('an empty form asks only who is in the photo', (tester) async {
      final memories = await open(tester);
      expect(find.text(AddMemoryScreen.whichBoxesNeeded), findsOneWidget);
      await save(tester);
      expect(memories.memories, isEmpty);
      expect(find.text('Add a family photo'), findsOneWidget); // still open
      expect(find.text('Please fill this in'), findsOneWidget);
      expect(find.text(yearError()), findsNothing);
    });

    testWidgets('a whitespace-only name is rejected', (tester) async {
      final memories = await open(tester);
      await fill(tester, ['   ', ' ', 'Abuja', '2010', '  ', 'Tola']);
      await save(tester);
      expect(memories.memories, isEmpty);
      expect(find.text('Please fill this in'), findsOneWidget);
    });

    testWidgets('only who is in the photo is needed; the rest is optional', (
      tester,
    ) async {
      final memories = await open(tester);
      // Filled in from the profile, under the plainer label.
      expect(
        tester
            .widget<TextFormField>(
              find.descendant(
                of: find.widgetWithText(
                  FormTextField,
                  'Who is adding this photo? (optional)',
                ),
                matching: find.byType(TextFormField),
              ),
            )
            .controller!
            .text,
        'Ada',
      );
      await fill(tester, ['Kemi', '', '', '', '', '']);
      await save(tester);
      final m = memories.memories.single;
      expect(m.personName, 'Kemi');
      expect(m.relationship, isEmpty);
      expect(m.place, isEmpty);
      expect(m.year, 0);
      expect(m.caption, isEmpty);
      expect(m.addedBy, isEmpty);
      expect(find.text('open'), findsOneWidget); // popped back
    });

    for (final year in ['1899', '${DateTime.now().year + 1}', 'nineteen']) {
      testWidgets('year "$year" is rejected', (tester) async {
        final memories = await open(tester);
        await fill(tester, ['Kemi', 'niece', 'Abuja', year, 'Bike.', 'Tola']);
        await save(tester);
        expect(memories.memories, isEmpty);
        expect(find.text(yearError()), findsOneWidget);
      });
    }

    testWidgets('boundary years are accepted, text is trimmed and the '
        'chosen scene is kept', (tester) async {
      final memories = await open(tester);
      await fill(tester, [
        '  Kemi ',
        'your niece',
        'Abuja',
        '1900',
        ' Her first bike. ',
        'Tola',
      ]);
      final chip = find.widgetWithText(ChoiceChip, 'Beach');
      await tester.scrollUntilVisible(
        chip,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(chip);
      await tester.pump();
      await save(tester);

      final m = memories.memories.single;
      expect(m.personName, 'Kemi');
      expect(m.caption, 'Her first bike.');
      expect(m.year, 1900);
      expect(m.scene, MemoryScene.beach);
      expect(m.imagePath, isNull);
      expect(find.text('open'), findsOneWidget); // popped back
    });

    testWidgets('the current year is accepted', (tester) async {
      final memories = await open(tester);
      final year = '${DateTime.now().year}';
      await fill(tester, ['Kemi', 'niece', 'Abuja', year, 'Bike.', 'Tola']);
      await save(tester);
      expect(memories.memories.single.year, int.parse(year));
    });
  });

  group('FamilyScreen remove dialog', () {
    Future<MemoryRepository> open(WidgetTester tester) async {
      final memories = MemoryRepository(initial: demoMemories.take(2));
      await _pump(tester, const FamilyScreen(), memories: memories);
      // Newest is listed first, so the first delete button is for m2.
      await tester.ensureVisible(
        find.byTooltip('Delete this family photo').first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete this family photo').first);
      await tester.pumpAndSettle();
      expect(find.text('Delete this family photo?'), findsOneWidget);
      expect(
        find.textContaining(
          'This photo of ${demoMemories[1].personName} will be deleted',
        ),
        findsOneWidget,
      );
      return memories;
    }

    testWidgets('"Keep it" keeps the memory', (tester) async {
      final memories = await open(tester);
      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this family photo?'), findsNothing);
      expect(memories.memories, hasLength(2));
    });

    testWidgets('dismissing the dialog keeps the memory', (tester) async {
      final memories = await open(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Delete this family photo?'), findsNothing);
      expect(memories.memories, hasLength(2));
    });

    testWidgets('"Remove" removes only that memory', (tester) async {
      final memories = await open(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(memories.memories.map((m) => m.id), ['m1']);
      expect(find.text('Tunde, your son'), findsNothing);
      expect(find.text('Amara, your granddaughter'), findsOneWidget);
    });

    testWidgets('removing the last memory shows the empty state', (
      tester,
    ) async {
      final memories = MemoryRepository(initial: demoMemories.take(1));
      await _pump(tester, const FamilyScreen(), memories: memories);
      await tester.ensureVisible(find.byTooltip('Delete this family photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete this family photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('No family photos yet'), findsOneWidget);
    });
  });

  group('MemoryPhoto', () {
    // A 1x1 transparent PNG.
    const png =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAA'
        'DUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

    FamilyMemory memory({String? imagePath, MemoryScene? scene}) =>
        FamilyMemory(
          id: 'x',
          personName: 'A',
          relationship: 'r',
          place: 'p',
          year: 2000,
          caption: 'c',
          addedBy: 'b',
          scene: scene ?? MemoryScene.garden,
          imagePath: imagePath,
        );

    testWidgets('shows the scene icon when there is no photo', (tester) async {
      await _pump(tester, Scaffold(body: MemoryPhoto(memory: memory())));
      expect(find.byIcon(Icons.local_florist_rounded), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('shows a data: URL photo from memory', (tester) async {
      await _pump(
        tester,
        Scaffold(
          body: MemoryPhoto(memory: memory(imagePath: png)),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      // MemoryPhoto decodes at display size, so the memory image is wrapped
      // in a ResizeImage.
      final provider = image.image;
      expect(
        provider is ResizeImage ? provider.imageProvider : provider,
        isA<MemoryImage>(),
      );
      // Full width of a 1080-pixel-wide phone: never wider than shown.
      expect(provider, isA<ResizeImage>());
      expect((provider as ResizeImage).width, 1080);
      expect(provider.allowUpscaling, isFalse);
      expect(find.byIcon(Icons.local_florist_rounded), findsNothing);
    });

    testWidgets('a missing photo file falls back to the scene icon', (
      tester,
    ) async {
      await _pump(
        tester,
        Scaffold(
          body: MemoryPhoto(
            memory: memory(
              imagePath: '/nonexistent/kinfold/photo.jpg',
              scene: MemoryScene.beach,
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      expect(find.byIcon(Icons.beach_access_rounded), findsOneWidget);
    });
  });

  testWidgets('AppScope notifies dependents only when a store changes', (
    tester,
  ) async {
    final memories = MemoryRepository();
    final progress = ProgressStore();
    final stories = StoryRepository();
    final profile = Profile(name: 'Ada');
    final habits = HabitStore();
    final store = InMemoryStore();
    _ScopeDependent.builds = 0;
    Widget scope({MemoryRepository? m}) => AppScope(
      memories: m ?? memories,
      progress: progress,
      stories: stories,
      profile: profile,
      habits: habits,
      store: store,
      child: const _ScopeDependent(),
    );
    await tester.pumpWidget(scope());
    expect(_ScopeDependent.builds, 1);
    await tester.pumpWidget(scope());
    expect(_ScopeDependent.builds, 1);
    await tester.pumpWidget(scope(m: MemoryRepository()));
    expect(_ScopeDependent.builds, 2);
  });
}

class _ScopeDependent extends StatelessWidget {
  const _ScopeDependent();

  static var builds = 0;

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    builds++;
    return const SizedBox();
  }
}

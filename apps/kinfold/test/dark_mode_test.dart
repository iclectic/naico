// Every exercise and the main screens in dark mode: readable text, big
// enough targets and no errors. The colour checks of the theme itself are in
// accessibility_test.dart; this file checks the screens built from it.
import 'package:cognikit/cognikit.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/features/challenges/todays_challenge.dart';
import 'package:kinfold/theme.dart';
import 'package:kinfold/widgets/calm_error.dart';
import 'package:material_ui/material_ui.dart';

import 'accessibility_test.dart';

/// Makes the phone report dark mode for the rest of the test.
void useDarkMode(WidgetTester tester) {
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

void expectDark(WidgetTester tester) => expect(
  Theme.of(tester.element(find.byType(Scaffold).last)).brightness,
  Brightness.dark,
);

/// Text contrast, tap targets and no errors on whatever is showing.
Future<void> expectReadable(
  WidgetTester tester,
  String where, {
  bool targets = true,
}) async {
  expect(tester.takeException(), isNull, reason: where);
  expectDark(tester);
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  if (targets) {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  }
}

void main() {
  group('palettes against the dark page', () {
    final dark = kinfoldTheme(Brightness.dark).colorScheme;

    test('Colour Words answer dots stand out on their white discs', () {
      // The inks alone are about 2:1 on the dark page, so each answer dot
      // sits on a disc of the panel's white.
      for (final c in StroopColor.defaults) {
        expect(contrast(c.color, dark.surface), lessThan(3), reason: c.name);
        expect(
          contrast(c.color, StroopColor.background),
          greaterThanOrEqualTo(7),
          reason: c.name,
        );
      }
      expect(
        contrast(StroopColor.background, dark.surface),
        greaterThanOrEqualTo(3),
      );
    });

    test('the Colour Words mount is set apart from the page and panel', () {
      final mount = dark.surfaceContainerHighest;
      expect(contrast(StroopColor.background, mount), greaterThanOrEqualTo(3));
      expect(mount, isNot(dark.surface));
    });

    test('graphics drawn in theme colours reach 3:1', () {
      for (final brightness in Brightness.values) {
        final s = kinfoldTheme(brightness).colorScheme;
        final graphics = {
          // Quick Look: the field's edge, the dot, the shapes and the
          // position buttons; the reaction circle; the switching boxes.
          'outlineVariant on surface (Quick Look field)': (
            s.outlineVariant,
            s.surface,
          ),
          'outlineVariant on surfaceContainerHighest (calm field)': (
            s.outlineVariant,
            s.surfaceContainerHighest,
          ),
          'primary on surface (dot, reaction circle, active box)': (
            s.primary,
            s.surface,
          ),
          'onSurface on surface (Quick Look shapes)': (s.onSurface, s.surface),
          'onSurfaceVariant on surfaceContainerHighest (calm shapes)': (
            s.onSurfaceVariant,
            s.surfaceContainerHighest,
          ),
          'outline on surface (boxes, buttons, fields)': (s.outline, s.surface),
          // Progress sparklines and icons, on cards.
          'primary on surfaceContainerLow (sparklines)': (
            s.primary,
            s.surfaceContainerLow,
          ),
          'secondary on surfaceContainerLow (resting icons)': (
            s.secondary,
            s.surfaceContainerLow,
          ),
          // A family memory with no photo: its scene picture.
          'onPrimaryContainer on primaryContainer (scene)': (
            s.onPrimaryContainer,
            s.primaryContainer,
          ),
          'onPrimaryContainer on tertiaryContainer (scene)': (
            s.onPrimaryContainer,
            s.tertiaryContainer,
          ),
        };
        for (final MapEntry(:key, value: (fg, bg)) in graphics.entries) {
          expect(
            contrast(fg, bg),
            greaterThanOrEqualTo(3),
            reason: '${brightness.name}: $key',
          );
        }
      }
    });

    test('the error page follows the phone and stays at 7:1', () {
      for (final brightness in Brightness.values) {
        final (background, text) = CalmError.coloursFor(brightness);
        expect(
          contrast(text, background),
          greaterThanOrEqualTo(7),
          reason: brightness.name,
        );
      }
      expect(
        CalmError.coloursFor(Brightness.dark).$1.computeLuminance(),
        lessThan(0.05),
      );
    });
  });

  testWidgets('Remember the Letter keeps "Same" readable while it is off', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      final theme = kinfoldTheme(brightness);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(brightness),
          theme: theme,
          home: Scaffold(body: NBackTask(onComplete: (_) {})),
        ),
      );
      await tester.tap(find.text('Start'));
      // The first letter, which cannot be a repeat: the button is off.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(kThemeChangeDuration);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Same'))
            .onPressed,
        isNull,
      );
      final label = tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.text('Same'),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!
          .color!;
      expect(
        contrast(label, theme.colorScheme.surfaceContainerHighest),
        greaterThanOrEqualTo(7),
        reason: brightness.name,
      );
    }
  });

  group('in dark mode', () {
    testWidgets('the error page is dark too', (tester) async {
      useDarkMode(tester);
      await tester.pumpWidget(const MaterialApp(home: CalmError()));
      final box = tester.widget<ColoredBox>(
        find.descendant(
          of: find.byType(CalmError),
          matching: find.byType(ColoredBox),
        ),
      );
      expect(box.color, CalmError.coloursFor(Brightness.dark).$1);
    });

    for (final title in [
      'Memory Lane',
      'Story Recall',
      'Quick Reactions',
      'Colour Words',
      'Remember the Letter',
      'Quick Look',
      'Recall cards',
      'Today\'s challenge',
    ]) {
      testWidgets('exercise: $title', (tester) async {
        useDarkMode(tester);
        final handle = tester.ensureSemantics();
        await pumpApp(tester);
        await openTab(tester, 'Exercises');
        await tapInList(tester, find.text(title));
        await tester.pumpAndSettle();
        await expectReadable(tester, '$title intro');
        final start = find.text('Start');
        // Timed exercises open on an intro with a Start button; a renamed
        // button must not let the mid-task check be skipped quietly.
        const timed = {
          'Quick Reactions',
          'Colour Words',
          'Remember the Letter',
          'Quick Look',
        };
        if (timed.contains(title)) expect(start, findsOneWidget, reason: title);
        if (start.evaluate().isNotEmpty) {
          await tester.ensureVisible(start);
          await tester.tap(start);
          // Long enough for the first stimulus of every task to appear.
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 500));
            expect(tester.takeException(), isNull, reason: title);
          }
          // Mid-task: text only, as timed pictures come and go.
          await expectReadable(tester, title, targets: false);
        }
        handle.dispose();
        await tester.pageBack();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('Colour Words shows its white panel on a mount', (
      tester,
    ) async {
      useDarkMode(tester);
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      await openTab(tester, 'Exercises');
      await tapInList(tester, find.text('Colour Words'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(find.byKey(const ValueKey('stroop-mount')), findsOneWidget);
      // Every answer dot is on a white disc.
      final discs = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(StroopSwatch),
          matching: find.byType(Container),
        ),
      );
      expect(discs, hasLength(StroopColor.defaults.length));
      for (final d in discs) {
        expect((d.decoration! as BoxDecoration).color, StroopColor.background);
      }
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('every rotating challenge, started', (tester) async {
      tester.view.physicalSize = phone * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final handle = tester.ensureSemantics();
      for (final kind in ChallengeKind.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: kinfoldTheme(Brightness.light),
            darkTheme: kinfoldTheme(Brightness.dark),
            themeMode: ThemeMode.dark,
            home: Scaffold(
              appBar: AppBar(title: Text(kind.title)),
              body: SafeArea(
                child: TodaysChallenge(
                  key: ValueKey(kind),
                  store: InMemoryStore(),
                  kind: kind,
                  onComplete: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await expectReadable(tester, '${kind.name} intro');
        await tester.tap(find.text('Start'));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        await expectReadable(tester, kind.name);
      }
      handle.dispose();
    });

    for (final (name, open) in <(String, Future<void> Function(WidgetTester))>[
      (
        'Settings',
        (tester) async {
          await tester.tap(find.widgetWithText(TextButton, 'Settings'));
        },
      ),
      (
        'Your plan',
        (tester) async {
          await tester.tap(find.widgetWithText(TextButton, 'Settings'));
          await tester.pumpAndSettle();
          await tapInList(
            tester,
            find.text('Your name, goals, days and new words'),
          );
        },
      ),
      (
        'About Kinfold',
        (tester) async {
          await tester.tap(find.widgetWithText(TextButton, 'Settings'));
          await tester.pumpAndSettle();
          await tapInList(tester, find.text('About Kinfold'));
        },
      ),
      (
        'Photography course',
        (tester) async {
          await openTab(tester, 'Exercises');
          await tapInList(tester, find.text('Photography course'));
        },
      ),
      (
        'Photo of the day',
        (tester) async {
          await tapInList(tester, find.text('Photo of the day'));
        },
      ),
      (
        'Tell today\'s story',
        (tester) async {
          await tapInList(tester, find.text('Tell today\'s story'));
        },
      ),
      for (final link in [
        'What the research says',
        'Worried about your memory?',
        'Your data',
      ])
        (link, (tester) async => tapInList(tester, find.text(link))),
      (
        'Photos of the day',
        (tester) async => openFamilyPage(tester, 'Photos of the day'),
      ),
      (
        'Your stories',
        (tester) async => openFamilyPage(tester, 'Your stories'),
      ),
      (
        'Add a family photo',
        (tester) async {
          await openTab(tester, 'Family');
          await tester.tap(find.text('Add a family photo'));
        },
      ),
      (
        'Edit this family photo',
        (tester) async {
          await openTab(tester, 'Family');
          await tapFirstInList(
            tester,
            find.byTooltip('Edit this family photo'),
          );
        },
      ),
    ]) {
      testWidgets('screen: $name', (tester) async {
        useDarkMode(tester);
        final handle = tester.ensureSemantics();
        await pumpApp(
          tester,
          stories: sampleStories(),
          dailyPhotos: samplePhotos(),
        );
        await open(tester);
        await tester.pumpAndSettle();
        await expectReadable(tester, name);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await scrollThrough(tester, where: name);
        await expectReadable(tester, '$name, scrolled');
        handle.dispose();
      });
    }

    testWidgets('Welcome and each set-up step', (tester) async {
      useDarkMode(tester);
      final handle = tester.ensureSemantics();
      await pumpApp(tester, profile: Profile());
      await expectReadable(tester, 'Welcome');
      await tester.enterText(find.byType(TextField), 'Ngozi');
      await tester.tap(find.text('Let\'s begin'));
      await tester.pumpAndSettle();
      var step = 0;
      while (find.text('Next').evaluate().isNotEmpty) {
        await expectReadable(tester, 'Set-up step ${++step}');
        await tester.ensureVisible(find.text('Next'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      await expectReadable(tester, 'Set-up practice');
      handle.dispose();
    });
  });
}

import 'package:kinfold/features/challenges/todays_challenge.dart';
// Checks the Phase 1 accessibility rules: 7:1 text contrast, text no smaller
// than 18 pt, 48 dp touch targets, and screens that still fit at 200% text.
import 'package:cognikit/cognikit.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/settings.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/games/exercise_exit_guard.dart';
import 'package:kinfold/features/home/home_screen.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';
import 'package:kinfold/theme.dart';
import 'package:kinfold/widgets/form_text_field.dart';
import 'package:kinfold/widgets/heading.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

/// Every text-on-background pairing the app uses.
Map<String, (Color, Color)> textPairs(ColorScheme s) => {
  'onSurface on surface': (s.onSurface, s.surface),
  'onSurfaceVariant on surface': (s.onSurfaceVariant, s.surface),
  'onSurface on surfaceContainerLow (cards)': (
    s.onSurface,
    s.surfaceContainerLow,
  ),
  'onSurfaceVariant on surfaceContainerLow': (
    s.onSurfaceVariant,
    s.surfaceContainerLow,
  ),
  'onSurface on surfaceContainer (navigation bar)': (
    s.onSurface,
    s.surfaceContainer,
  ),
  'onSurfaceVariant on surfaceContainer (nav labels)': (
    s.onSurfaceVariant,
    s.surfaceContainer,
  ),
  'onSurface on surfaceContainerHigh (dialogs)': (
    s.onSurface,
    s.surfaceContainerHigh,
  ),
  'onSurfaceVariant on surfaceContainerHighest (disabled buttons)': (
    s.onSurfaceVariant,
    s.surfaceContainerHighest,
  ),
  'onSurface on surfaceContainerHighest': (
    s.onSurface,
    s.surfaceContainerHighest,
  ),
  'primary on surface (text buttons, links)': (s.primary, s.surface),
  'primary on surfaceContainerLow (skill labels)': (
    s.primary,
    s.surfaceContainerLow,
  ),
  'primary on primaryContainer (answered option)': (
    s.primary,
    s.primaryContainer,
  ),
  'onPrimary on primary (filled buttons)': (s.onPrimary, s.primary),
  'onPrimaryContainer on primaryContainer': (
    s.onPrimaryContainer,
    s.primaryContainer,
  ),
  'onSecondaryContainer on secondaryContainer (chips, nav pill)': (
    s.onSecondaryContainer,
    s.secondaryContainer,
  ),
  'onSurface on secondaryContainer (reveal card)': (
    s.onSurface,
    s.secondaryContainer,
  ),
  'onTertiary on tertiary': (s.onTertiary, s.tertiary),
  'onTertiaryContainer on tertiaryContainer': (
    s.onTertiaryContainer,
    s.tertiaryContainer,
  ),
  'onSurface on tertiaryContainer (Today story card)': (
    s.onSurface,
    s.tertiaryContainer,
  ),
  'error on surface (form errors)': (s.error, s.surface),
  'onError on error': (s.onError, s.error),
  'onErrorContainer on errorContainer': (s.onErrorContainer, s.errorContainer),
  'onInverseSurface on inverseSurface (snack bars)': (
    s.onInverseSurface,
    s.inverseSurface,
  ),
  'inversePrimary on inverseSurface (snack bar actions)': (
    s.inversePrimary,
    s.inverseSurface,
  ),
};

const phone = Size(390, 844);

Future<AppSettings> pumpApp(
  WidgetTester tester, {
  double textScale = 1,
  Profile? profile,
  MemoryRepository? memories,
  ProgressStore? progress,
  StoryRepository? stories,
  DailyPhotoStore? dailyPhotos,
  Size size = phone,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final settings = AppSettings(textScale: textScale);
  await tester.pumpWidget(
    KinfoldApp(
      profile: profile ?? Profile(name: 'Ngozi'),
      memories: memories ?? MemoryRepository(initial: demoMemories),
      stories: stories ?? StoryRepository(initial: demoStories()),
      progress: progress ?? ProgressStore(initial: demoHistory(), isDemo: true),
      settings: settings,
      dailyPhotos: dailyPhotos,
    ),
  );
  await tester.pumpAndSettle();
  return settings;
}

/// The four tabs, plus Family, which opens from the top of Exercises.
const tabs = ['Today', 'Exercises', 'My week', 'Family', 'Progress'];

Future<void> openTab(WidgetTester tester, String tab) async {
  if (tab == 'Family') {
    await openTab(tester, 'Exercises');
    await tester.tap(find.text('Family photos and stories'));
    await tester.pumpAndSettle();
    return;
  }
  await tester.tap(find.widgetWithText(NavigationDestination, tab));
  await tester.pumpAndSettle();
}

/// Two photos of the day, one resting, and a skipped story first, so the
/// Family pages show every kind of row.
DailyPhotoStore samplePhotos() => DailyPhotoStore(
  initial: [
    DailyPhoto(
      id: 'p1',
      takenOn: DateTime(2026, 6, 9),
      imagePath: 'photo_p1.jpg',
      note: 'A red bus in the rain',
      resting: true,
    ),
    DailyPhoto(
      id: 'p2',
      takenOn: DateTime(2026, 6, 10),
      imagePath: 'photo_p2.jpg',
      note: 'A robin on the fence, in the garden',
    ),
  ],
);

StoryRepository sampleStories() {
  final stories = demoStories();
  return StoryRepository(
    initial: [stories.first.withSkipped(true), ...stories.skip(1)],
  );
}

/// Opens [page] from the top of the Family screen.
Future<void> openFamilyPage(WidgetTester tester, String page) async {
  await openTab(tester, 'Family');
  await tapInList(tester, find.text(page));
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into view in the page's list and taps it.
Future<void> tapInList(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

/// Scrolls until one of [finder]'s widgets is built, then taps the first.
/// For lists of cards that each have the same button.
Future<void> tapFirstInList(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pump();
  }
  await tapInList(tester, finder.first);
}

/// Font sizes, in logical pixels after text scaling, of every visible piece
/// of text that is not an icon.
List<(String, double)> renderedFontSizes(WidgetTester tester) {
  final found = <(String, double)>[];
  for (final p in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    if (!p.attached || !p.hasSize || p.size.isEmpty) continue;
    void visit(InlineSpan span, double? inherited) {
      final style = span.style;
      final size = style?.fontSize ?? inherited;
      final isIcon = style?.fontFamily?.contains('Icons') ?? false;
      if (span is TextSpan) {
        final text = span.text;
        if (!isIcon && text != null && text.trim().isNotEmpty) {
          found.add((text, p.textScaler.scale(size ?? 14)));
        }
        for (final child in span.children ?? const <InlineSpan>[]) {
          visit(child, size);
        }
      }
    }

    visit(p.text, null);
  }
  return found;
}

/// Flutter's accessibility guidelines on whatever is showing: text contrast
/// (Flutter checks the 4.5:1 AA level; the 7:1 check of the colour pairs is
/// in "colour contrast" below) and, with [targets], tap targets of at least
/// 48 dp (Android) and 44 pt (iOS), each with a label.
Future<void> expectGuidelines(
  WidgetTester tester, {
  bool targets = true,
}) async {
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  if (!targets) return;
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
}

void expectNoSmallText(WidgetTester tester, String where) {
  final sizes = renderedFontSizes(tester);
  expect(sizes, isNotEmpty, reason: 'No text found on $where');
  final small = [
    for (final (text, size) in sizes)
      if (size < kMinFontSize - 0.01) '"$text" at ${size.toStringAsFixed(1)}',
  ];
  expect(small, isEmpty, reason: 'Text under 18 pt on $where');
}

/// Scrolls every scrollable on screen to the end, a step at a time, so
/// that lazily built content is laid out and checked too.
Future<void> scrollThrough(WidgetTester tester, {String? where}) async {
  final scrollables = find.byType(Scrollable).hitTestable();
  if (scrollables.evaluate().isEmpty) return;
  for (var i = 0; i < 30; i++) {
    final state = tester.state<ScrollableState>(scrollables.first);
    final position = state.position;
    if (position.pixels >= position.maxScrollExtent) break;
    position.jumpTo(
      (position.pixels + 300).clamp(0, position.maxScrollExtent).toDouble(),
    );
    await tester.pump();
    expect(tester.takeException(), isNull, reason: where);
  }
}

/// Every dialog, with how to open it from the app's first page.
final dialogs = <(String, Future<void> Function(WidgetTester))>[
  (
    'Delete this story?',
    (tester) async {
      await openFamilyPage(tester, 'Your stories');
      await tapFirstInList(tester, find.widgetWithText(TextButton, 'Delete'));
    },
  ),
  (
    'Delete this photo?',
    (tester) async {
      await openFamilyPage(tester, 'Photos of the day');
      await tapFirstInList(tester, find.widgetWithText(TextButton, 'Delete'));
    },
  ),
  (
    'Edit note',
    (tester) async {
      await openFamilyPage(tester, 'Photos of the day');
      await tapFirstInList(
        tester,
        find.widgetWithText(OutlinedButton, 'Edit note'),
      );
    },
  ),
  (
    'Delete family photo',
    (tester) async {
      await openTab(tester, 'Family');
      await tapFirstInList(
        tester,
        find.widgetWithText(TextButton, 'Delete photo'),
      );
    },
  ),
  (
    'Delete everything?',
    (tester) async {
      await tapInList(tester, find.text('Your data'));
      await tester.pumpAndSettle();
      await tapInList(
        tester,
        find.widgetWithText(FilledButton, 'Delete everything'),
      );
    },
  ),
];

void main() {
  group('colour contrast is at least 7:1 (WCAG AAA)', () {
    for (final brightness in Brightness.values) {
      test('${brightness.name} theme', () {
        final scheme = kinfoldTheme(brightness).colorScheme;
        final ratios = {
          for (final MapEntry(:key, :value) in textPairs(scheme).entries)
            key: contrast(value.$1, value.$2),
        };
        // Printed so the measured values can be quoted in reviews.
        // ignore: avoid_print
        print(
          '${brightness.name}:\n${[for (final e in ratios.entries) '  ${e.value.toStringAsFixed(2)}  ${e.key}'].join('\n')}',
        );
        final failing = {
          for (final e in ratios.entries)
            if (e.value < 7) e.key: e.value.toStringAsFixed(2),
        };
        expect(failing, isEmpty);
      });
    }

    // Graphics need 3:1 (WCAG 1.4.11). The shapes sit on the page itself.
    for (final brightness in Brightness.values) {
      test('pattern shapes stand out in the ${brightness.name} theme', () {
        final page = kinfoldTheme(brightness).colorScheme.surface;
        final colours = ShapeFigureIcon.coloursFor(brightness);
        for (final MapEntry(:key, :value) in colours.entries) {
          expect(
            contrast(value, page),
            greaterThanOrEqualTo(3),
            reason: key.name,
          );
        }
        // And the four stay distinct from each other.
        expect(colours.values.toSet(), hasLength(4));
      });
    }

    test('Colour Words inks on their panel', () {
      for (final c in StroopColor.defaults) {
        expect(
          contrast(c.color, StroopColor.background),
          greaterThanOrEqualTo(7),
          reason: c.name,
        );
      }
    });
  });

  testWidgets('theme type scale has nothing under 18 pt', (tester) async {
    final theme = kinfoldTheme(Brightness.light).textTheme;
    final styles = {
      'displayLarge': theme.displayLarge,
      'displayMedium': theme.displayMedium,
      'displaySmall': theme.displaySmall,
      'headlineLarge': theme.headlineLarge,
      'headlineMedium': theme.headlineMedium,
      'headlineSmall': theme.headlineSmall,
      'titleLarge': theme.titleLarge,
      'titleMedium': theme.titleMedium,
      'titleSmall': theme.titleSmall,
      'bodyLarge': theme.bodyLarge,
      'bodyMedium': theme.bodyMedium,
      'bodySmall': theme.bodySmall,
      'labelLarge': theme.labelLarge,
      'labelMedium': theme.labelMedium,
      'labelSmall': theme.labelSmall,
    };
    for (final MapEntry(:key, :value) in styles.entries) {
      expect(value?.fontSize, greaterThanOrEqualTo(kMinFontSize), reason: key);
    }
  });

  group('main tabs', () {
    for (final tab in tabs) {
      testWidgets('$tab: 48 dp targets, readable text, 18 pt minimum', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await pumpApp(tester);
        await openTab(tester, tab);
        await expectGuidelines(tester);
        expectNoSmallText(tester, tab);
        handle.dispose();
      });
    }

    for (final tab in tabs) {
      testWidgets('$tab in dark mode: readable text and targets', (
        tester,
      ) async {
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final handle = tester.ensureSemantics();
        await pumpApp(tester);
        await openTab(tester, tab);
        expect(
          Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
          Brightness.dark,
        );
        await expectGuidelines(tester);
        expectNoSmallText(tester, '$tab (dark)');
        handle.dispose();
      });
    }

    for (final tab in tabs) {
      testWidgets('$tab fits a small phone at 200% text', (tester) async {
        await pumpApp(tester, textScale: 2, size: const Size(320, 568));
        await openTab(tester, tab);
        expect(tester.takeException(), isNull, reason: tab);
        await scrollThrough(tester, where: tab);
      });
    }

    testWidgets('Settings fits a small phone at 200% text', (tester) async {
      await pumpApp(tester, textScale: 2, size: const Size(320, 568));
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollThrough(tester, where: 'Settings');
    });

    testWidgets('Settings screen meets the same rules', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      await expectGuidelines(tester);
      expectNoSmallText(tester, 'Settings');
      handle.dispose();
    });

    for (final (name, open) in <(String, Future<void> Function(WidgetTester))>[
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
          await tester.tap(find.text('Exercises'));
          await tester.pumpAndSettle();
          await tapInList(tester, find.text('Photography course'));
        },
      ),
    ]) {
      testWidgets('$name meets the same rules', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpApp(tester);
        await open(tester);
        await tester.pumpAndSettle();
        await expectGuidelines(tester);
        expectNoSmallText(tester, name);
        handle.dispose();
      });

      testWidgets('$name fits a small phone at 200% text', (tester) async {
        // 320 x 568: the smallest phone screen still in common use.
        await pumpApp(tester, textScale: 2, size: const Size(320, 568));
        expect(tester.takeException(), isNull, reason: 'Today, $name');
        await open(tester);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: name);
        await scrollThrough(tester, where: name);
      });

      testWidgets('$name fits at 200% text', (tester) async {
        await pumpApp(tester, textScale: 2);
        await tester.pumpAndSettle();
        await open(tester);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await scrollThrough(tester, where: name);
        expectNoSmallText(tester, name);
      });
    }

    testWidgets('the app is in British English', (tester) async {
      await pumpApp(tester);
      final context = tester.element(find.byType(HomeShell));
      expect(Localizations.localeOf(context), const Locale('en', 'GB'));
    });

    testWidgets('icons grow with the text', (tester) async {
      await pumpApp(tester, textScale: 2);
      // Button icons too, though buttons size them from their own style.
      Finder iconIn(Finder button) =>
          find.descendant(of: button, matching: find.byType(Icon));
      final settingsButton = find.widgetWithText(TextButton, 'Settings');
      expect(tester.getSize(iconIn(settingsButton)).width, 27);
      // Icons given their own size grow in step: 36 becomes 54.
      final mic = find.byIcon(Icons.mic_rounded);
      await tester.scrollUntilVisible(
        mic,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.getSize(mic).width, 54);
      await openTab(tester, 'Family');
      expect(
        tester
            .getSize(
              iconIn(find.widgetWithText(FilledButton, 'Add a family photo')),
            )
            .width,
        27,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openTab(tester, 'Today');
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      // The back arrow, from the theme's icon size.
      final back = find.descendant(
        of: find.byType(BackButton),
        matching: find.byType(Icon),
      );
      expect(tester.getSize(back).width, 36);
      for (final label in ['Smaller text', 'Larger text']) {
        expect(
          tester
              .getSize(iconIn(find.widgetWithText(OutlinedButton, label)))
              .width,
          27,
          reason: label,
        );
      }
    });

    for (final (scale, size, icon) in [
      (1.0, phone, 24.0),
      (2.0, const Size(320, 568), 30.0),
      // A phone on its side, with room for larger words.
      (2.0, const Size(844, 390), 30.0),
    ]) {
      testWidgets('the tab bar at ${(scale * 100).round()}% text on '
          '${size.width.round()} x ${size.height.round()}: icons of $icon, '
          'and words that fit', (tester) async {
        await pumpApp(tester, textScale: scale, size: size);
        final bar = find.byType(NavigationBar);
        final barRect = tester.getRect(bar);
        final tabWidth = size.width / 4;
        final labelScales = <double>{};
        for (final tab in ['Today', 'Exercises', 'My week', 'Progress']) {
          final destination = find.widgetWithText(NavigationDestination, tab);
          final iconFinder = find
              .descendant(of: destination, matching: find.byType(Icon))
              .first;
          final iconRect = tester.getRect(iconFinder);
          expect(iconRect.width, icon, reason: tab);
          // Inside the bar, and inside the highlight behind the chosen tab.
          expect(iconRect.height, lessThanOrEqualTo(32), reason: tab);
          expect(
            barRect.contains(iconRect.topLeft) &&
                barRect.contains(iconRect.bottomRight - const Offset(1, 1)),
            isTrue,
            reason: '$tab: $iconRect is outside the bar $barRect',
          );
          final label = tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.text(tab),
              matching: find.byType(RichText),
            ),
          );
          final labelScale = label.textScaler.scale(1);
          labelScales.add(labelScale);
          expect(labelScale, inInclusiveRange(1, 1.3), reason: tab);
          // Larger than 18 pt only while the word fits across its tab.
          if (labelScale > 1) {
            expect(
              label.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(tabWidth),
              reason: tab,
            );
          }
        }
        expect(labelScales, hasLength(1));
        if (size.width > 800) expect(labelScales.single, greaterThan(1));
        // The bar is tall enough for its words, however many lines they
        // take (the test font is far wider than a real one).
        for (final tab in ['Today', 'Exercises', 'My week', 'Progress']) {
          final rect = tester.getRect(find.text(tab));
          expect(
            rect.top >= barRect.top && rect.bottom <= barRect.bottom,
            isTrue,
            reason: '$tab: $rect is outside the bar $barRect',
          );
        }
        // The words are always shown, so no tooltip repeats them.
        expect(
          find.descendant(
            of: bar,
            matching: find.byWidgetPredicate(
              (w) => w is Tooltip && (w.message ?? '').isNotEmpty,
            ),
          ),
          findsNothing,
        );
      });
    }

    testWidgets('button icons keep Material\'s size at 100% text', (
      tester,
    ) async {
      await pumpApp(tester);
      final icon = find.descendant(
        of: find.widgetWithText(TextButton, 'Settings'),
        matching: find.byType(Icon),
      );
      expect(tester.getSize(icon).width, 18);
    });

    testWidgets('the bar at the top fits its words at 200% text', (
      tester,
    ) async {
      await pumpApp(tester, textScale: 2);
      await tester.pumpAndSettle();
      void expectInsideBars() {
        for (final bar in find.byType(AppBar).evaluate()) {
          final box = tester.getRect(find.byWidget(bar.widget));
          final texts = find.descendant(
            of: find.byWidget(bar.widget),
            matching: find.byType(RichText),
          );
          for (final t in texts.evaluate()) {
            final r = tester.getRect(find.byWidget(t.widget));
            expect(r.top, greaterThanOrEqualTo(box.top - 0.5));
            expect(r.bottom, lessThanOrEqualTo(box.bottom + 0.5));
            // A squeezed box looks inside the bar while its words are cut.
            final paragraph = t.renderObject! as RenderParagraph;
            expect(
              paragraph.size.height,
              greaterThanOrEqualTo(
                paragraph.getMaxIntrinsicHeight(paragraph.size.width) - 0.5,
              ),
              reason: (t.widget as RichText).text.toPlainText(),
            );
          }
        }
      }

      expectInsideBars();
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      expectInsideBars();
    });

    testWidgets('Photo of the day meets the same rules', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      await tapInList(tester, find.text('Photo of the day'));
      await tester.pumpAndSettle();
      expect(find.text('What is it, and where?'), findsOneWidget);
      await expectGuidelines(tester);
      expectNoSmallText(tester, 'Photo of the day');
      handle.dispose();
    });

    for (final page in ['Photos of the day', 'Your stories']) {
      testWidgets('$page meets the same rules', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpApp(
          tester,
          stories: sampleStories(),
          dailyPhotos: samplePhotos(),
        );
        await openFamilyPage(tester, page);
        expect(find.widgetWithText(AppBar, page), findsOneWidget);
        await expectGuidelines(tester);
        expectNoSmallText(tester, page);
        await scrollThrough(tester, where: page);
        expectNoSmallText(tester, page);
        handle.dispose();
      });
    }

    for (final (page, open) in <(String, Future<void> Function(WidgetTester))>[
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
      (
        'Edit your story',
        (tester) async {
          await openFamilyPage(tester, 'Your stories');
          await tapFirstInList(tester, find.widgetWithText(TextButton, 'Edit'));
        },
      ),
    ]) {
      testWidgets('$page meets the same rules', (tester) async {
        final handle = tester.ensureSemantics();
        await pumpApp(tester, stories: sampleStories());
        await open(tester);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, page), findsOneWidget);
        await expectGuidelines(tester);
        expectNoSmallText(tester, page);
        await scrollThrough(tester, where: page);
        expectNoSmallText(tester, page);
        handle.dispose();
      });

      testWidgets('$page fits at 200% text', (tester) async {
        await pumpApp(tester, textScale: 2, stories: sampleStories());
        await open(tester);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await scrollThrough(tester, where: page);
        expectNoSmallText(tester, page);
      });
    }

    testWidgets('exercise intros and tasks have no small text', (tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Exercises');
      for (final title in ['Colour Words', 'Remember the Letter']) {
        await tapInList(tester, find.text(title));
        await tester.pumpAndSettle();
        expectNoSmallText(tester, '$title intro');
        await tester.tap(find.text('Start'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expectNoSmallText(tester, title);
        // Part-way through, back asks first.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expectNoSmallText(tester, '$title: stop this exercise?');
        await tester.tap(find.text('Stop'));
        await tester.pumpAndSettle();
      }
    });
    testWidgets('Welcome, Add a family photo and the info pages', (
      tester,
    ) async {
      await pumpApp(tester, profile: Profile());
      expectNoSmallText(tester, 'Welcome');
      await tester.tap(find.text('Let\'s begin'));
      await tester.pumpAndSettle();
      // The error message under the name field.
      expectNoSmallText(tester, 'Welcome with error');
      await tester.enterText(find.byType(TextField), 'Ngozi');
      await tester.tap(find.text('Let\'s begin'));
      await tester.pumpAndSettle();
      // Each set-up step, then into the app.
      while (find.text('Next').evaluate().isNotEmpty) {
        expectNoSmallText(tester, 'Set-up step');
        await tester.ensureVisible(find.text('Next'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('Start using Kinfold'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start using Kinfold'));
      await tester.pumpAndSettle();

      for (final link in [
        'What the research says',
        'Worried about your memory?',
        'Your data',
      ]) {
        await tapInList(tester, find.text(link));
        await tester.pumpAndSettle();
        expectNoSmallText(tester, link);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }

      await openTab(tester, 'Family');
      await tester.tap(find.text('Add a family photo'));
      await tester.pumpAndSettle();
      final handle = tester.ensureSemantics();
      await expectGuidelines(tester);
      handle.dispose();
      await tester.enterText(find.byType(TextFormField).first, 'Kemi');
      await tester.pumpAndSettle();
      expectNoSmallText(tester, 'Add a family photo');
    });
  });

  group('Flutter\'s guidelines in light and dark', () {
    /// Shows [brightness] for the rest of the test.
    void useBrightness(WidgetTester tester, Brightness brightness) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    }

    void expectBrightness(WidgetTester tester, Brightness brightness) => expect(
      Theme.of(tester.element(find.byType(Scaffold).last)).brightness,
      brightness,
    );

    for (final brightness in Brightness.values) {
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
        testWidgets('${brightness.name}: $title, its task and leaving it', (
          tester,
        ) async {
          useBrightness(tester, brightness);
          final handle = tester.ensureSemantics();
          await pumpApp(tester);
          await openTab(tester, 'Exercises');
          await tapInList(tester, find.text(title));
          await tester.pumpAndSettle();
          expectBrightness(tester, brightness);
          await expectGuidelines(tester);
          final start = find.text('Start');
          // Timed exercises open on an intro with a Start button; a renamed
          // button must not let the mid-task check be skipped quietly.
          const timed = {
            'Quick Reactions',
            'Colour Words',
            'Remember the Letter',
            'Quick Look',
          };
          if (timed.contains(title)) {
            expect(start, findsOneWidget, reason: title);
          }
          if (start.evaluate().isNotEmpty) {
            await tester.ensureVisible(start);
            await tester.tap(start);
            // Long enough for the first stimulus of every task to appear.
            for (var i = 0; i < 4; i++) {
              await tester.pump(const Duration(milliseconds: 500));
              expect(tester.takeException(), isNull, reason: title);
            }
          }
          await expectGuidelines(tester);
          // Part-way through, back asks first, except for recall cards,
          // which save as they go.
          await tester.pageBack();
          await tester.pumpAndSettle();
          if (title != 'Recall cards') {
            expect(find.byType(AlertDialog), findsOneWidget, reason: title);
            await expectGuidelines(tester);
          }
          handle.dispose();
        });
      }

      testWidgets('${brightness.name}: every rotating challenge, started', (
        tester,
      ) async {
        tester.view.physicalSize = phone * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final handle = tester.ensureSemantics();
        for (final kind in ChallengeKind.values) {
          await tester.pumpWidget(
            MaterialApp(
              theme: kinfoldTheme(brightness),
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
          await expectGuidelines(tester);
          await tester.tap(find.text('Start'));
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 500));
          }
          expect(tester.takeException(), isNull, reason: kind.name);
          await expectGuidelines(tester);
        }
        handle.dispose();
      });

      for (final (dialog, open) in dialogs) {
        testWidgets('${brightness.name}: the "$dialog" dialog', (tester) async {
          useBrightness(tester, brightness);
          final handle = tester.ensureSemantics();
          await pumpApp(
            tester,
            stories: sampleStories(),
            dailyPhotos: samplePhotos(),
          );
          await open(tester);
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsOneWidget);
          expectBrightness(tester, brightness);
          await expectGuidelines(tester);
          expectNoSmallText(tester, dialog);
          handle.dispose();
        });
      }
    }
  });

  group('text size setting', () {
    testWidgets('Settings is reachable from Today and changes text size', (
      tester,
    ) async {
      final settings = await pumpApp(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Standard (100%)'), findsOneWidget);

      double previewScale() => tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.textContaining('This is how text will look'),
              matching: find.byType(RichText),
            ),
          )
          .textScaler
          .scale(1);
      expect(previewScale(), 1);

      await tester.tap(find.text('Larger text'));
      await tester.pumpAndSettle();
      expect(settings.textScale, 1.25);
      expect(find.text('125%'), findsOneWidget);
      expect(previewScale(), 1.25);

      for (var i = 0; i < 5; i++) {
        final larger = find.widgetWithText(OutlinedButton, 'Larger text');
        if (tester.widget<OutlinedButton>(larger).onPressed == null) break;
        await tester.tap(larger);
        await tester.pumpAndSettle();
      }
      expect(settings.textScale, 2);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Larger text'),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(find.text('Smaller text'));
      await tester.pumpAndSettle();
      expect(settings.textScale, 1.75);
    });

    testWidgets('the larger of the phone and app text size is used', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, textScale: 1.25);
      final scaler = MediaQuery.textScalerOf(
        tester.element(find.text('Hello, Ngozi')),
      );
      expect(scaler.scale(10), closeTo(16, 0.01));
    });

    testWidgets('phone text size above 200% is held at 200%', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester);
      final scaler = MediaQuery.textScalerOf(
        tester.element(find.text('Hello, Ngozi')),
      );
      expect(scaler.scale(10), closeTo(20, 0.01));
    });

    test('is saved and read back, and bad values fall back', () {
      final store = InMemoryStore();
      AppSettings(store: store)
        ..textScale = 1.5
        ..reduceMotion = true;
      final reloaded = AppSettings(store: store);
      expect(reloaded.textScale, 1.5);
      expect(reloaded.reduceMotion, isTrue);

      // Installs from before settings existed get the defaults.
      final fresh = AppSettings(store: InMemoryStore());
      expect(fresh.textScale, 1);
      expect(fresh.reduceMotion, isFalse);

      final odd = AppSettings(
        store: InMemoryStore({
          'settings.textScale': 'huge',
          'settings.reduceMotion': 'maybe',
        }),
      );
      expect(odd.textScale, 1);
      expect(odd.reduceMotion, isFalse);
      expect(
        AppSettings(store: InMemoryStore({'settings.textScale': '9'}))
            .textScale,
        2,
      );
    });
  });

  group('reduce motion', () {
    testWidgets('turns off page transitions and reaches exercises', (
      tester,
    ) async {
      final settings = await pumpApp(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reduce motion'));
      await tester.pumpAndSettle();
      expect(settings.reduceMotion, isTrue);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await openTab(tester, 'Exercises');
      await tapInList(tester, find.text('Colour Words'));
      // No slide: the new page is fully in place on its first frame.
      await tester.pump();
      await tester.pump();
      expect(tester.getTopLeft(find.byType(StroopTask)).dx, 0);
      expect(
        tester.widget<StroopTask>(find.byType(StroopTask)).reduceMotion,
        isTrue,
      );
    });

    testWidgets('the phone\'s own "remove animations" also stops slides', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final settings = await pumpApp(tester);
      expect(settings.reduceMotion, isFalse);
      // Settings says why motion is reduced although the switch is off.
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Your phone already reduces motion'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openTab(tester, 'Exercises');
      await tapInList(tester, find.text('Colour Words'));
      await tester.pump();
      await tester.pump();
      expect(tester.getTopLeft(find.byType(StroopTask)).dx, 0);
    });

    for (final on in [true, false]) {
      testWidgets(
        'dialogs and the tab highlight ${on ? 'appear at once' : 'animate'} '
        'when it is ${on ? 'on' : 'off'}',
        (tester) async {
          final settings = await pumpApp(tester, stories: sampleStories());
          settings.reduceMotion = on;
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<NavigationBar>(find.byType(NavigationBar))
                .animationDuration,
            on ? Duration.zero : isNot(Duration.zero),
          );
          await openFamilyPage(tester, 'Your stories');
          await tapFirstInList(
            tester,
            find.widgetWithText(TextButton, 'Delete'),
          );
          // The first frame of the dialog.
          await tester.pump();
          final fade = tester.widget<FadeTransition>(
            find
                .ancestor(
                  of: find.byType(AlertDialog),
                  matching: find.byType(FadeTransition),
                )
                .first,
          );
          expect(fade.opacity.value, on ? 1 : lessThan(1));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Keep it'));
          await tester.pump();
          // Gone at once, or still fading out.
          expect(find.byType(AlertDialog), on ? findsNothing : findsOneWidget);
          await tester.pumpAndSettle();
        },
      );
    }

    testWidgets('pages slide in as usual when it is off', (tester) async {
      await pumpApp(tester);
      await openTab(tester, 'Exercises');
      await tapInList(tester, find.text('Colour Words'));
      await tester.pump();
      await tester.pump();
      expect(tester.getTopLeft(find.byType(StroopTask)).dx, greaterThan(0));
      expect(
        tester.widget<StroopTask>(find.byType(StroopTask)).reduceMotion,
        isFalse,
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(StroopTask)).dx, 0);
    });
  });

  group('on a small phone at 200% text, timed exercises run to the end', () {
    for (final title in [
      'Quick Reactions',
      'Colour Words',
      'Remember the Letter',
      'Quick Look',
    ]) {
      testWidgets(title, (tester) async {
        await pumpApp(tester, textScale: 2, size: const Size(320, 568));
        await openTab(tester, 'Exercises');
        await tapInList(tester, find.text(title));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Start'));
        await tester.tap(find.text('Start'));
        final inTask = find.descendant(
          of: find.byType(ExerciseExitGuard),
          matching: find.byWidgetPredicate(
            (w) => w is ButtonStyleButton && w.onPressed != null,
          ),
        );
        final focus = find.byKey(const ValueKey('speed-focus'));
        for (var i = 0; i < 400 && find.text('Back').evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull, reason: '$title, step $i');
          // Every part of the task can be reached and answered, scrolling
          // if need be.
          final next = focus.evaluate().isNotEmpty
              ? focus
              : i.isOdd
              ? inTask
              : null;
          if (next == null || next.evaluate().isEmpty) continue;
          await tester.ensureVisible(next.first);
          await tester.pump();
          await tester.tap(next.first, warnIfMissed: false);
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$title, answer $i');
        }
        // The summary fits too.
        await tester.pumpAndSettle();
        expect(find.text('Back'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$title summary');
        // Screen readers can jump straight to the summary's message.
        expect(
          find.ancestor(
            of: find.text('Done. That\'s this exercise finished.'),
            matching: find.byType(Heading),
          ),
          findsOneWidget,
        );
      });
    }
  });

  group('everything fits at 200% text on a phone', () {
    for (final tab in tabs) {
      testWidgets(tab, (tester) async {
        await pumpApp(tester, textScale: 2);
        await openTab(tester, tab);
        expect(tester.takeException(), isNull);
        await scrollThrough(tester, where: tab);
        expectNoSmallText(tester, tab);
      });
    }

    testWidgets('Settings', (tester) async {
      await pumpApp(tester, textScale: 2);
      await tester.tap(find.widgetWithText(TextButton, 'Settings'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollThrough(tester, where: 'Settings');
    });

    testWidgets('Welcome', (tester) async {
      await pumpApp(tester, textScale: 2, profile: Profile());
      expect(find.text('Welcome to Kinfold'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await scrollThrough(tester, where: 'Welcome');
      await tester.enterText(find.byType(TextField), 'Ngozi');
      await tester.ensureVisible(find.text('Let\'s begin'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Let\'s begin'));
      await tester.pumpAndSettle();
      while (find.text('Next').evaluate().isNotEmpty) {
        expect(tester.takeException(), isNull);
        await scrollThrough(tester, where: 'Set-up step');
        await tester.ensureVisible(find.text('Next'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      await scrollThrough(tester, where: 'Set-up practice');
    });

    for (final page in ['Photos of the day', 'Your stories']) {
      testWidgets(page, (tester) async {
        await pumpApp(
          tester,
          textScale: 2,
          stories: sampleStories(),
          dailyPhotos: samplePhotos(),
        );
        await openFamilyPage(tester, page);
        expect(tester.takeException(), isNull);
        await scrollThrough(tester, where: page);
        expectNoSmallText(tester, page);
      });
    }

    testWidgets('Today links, story and Add a family photo', (tester) async {
      await pumpApp(tester, textScale: 2);
      for (final link in [
        // Top to bottom: the list stays scrolled when coming back.
        'Tell today\'s story',
        'What the research says',
        'Worried about your memory?',
        'Your data',
      ]) {
        await tapInList(tester, find.text(link));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: link);
        await scrollThrough(tester, where: link);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await openTab(tester, 'Family');
      await tester.tap(find.text('Add a family photo'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await scrollThrough(tester, where: 'Add a family photo');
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
        await pumpApp(tester, textScale: 2);
        await openTab(tester, 'Exercises');
        await tapInList(tester, find.text(title));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$title intro');
        await scrollThrough(tester, where: '$title intro');
        final start = find.text('Start');
        if (start.evaluate().isNotEmpty) {
          await tester.ensureVisible(start);
          await tester.tap(start);
          // Long enough for the first stimulus of every task to appear.
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 500));
            expect(tester.takeException(), isNull, reason: title);
          }
          expect(find.text('Start'), findsNothing, reason: 'task started');
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
      });
    }
  });

  group('screens from the product work', () {
    /// Recall cards with no photos or stories, so the first card teaches
    /// a new word.
    Future<void> newWord(
      WidgetTester tester, {
      double textScale = 1,
      Size size = phone,
    }) async {
      await pumpApp(
        tester,
        textScale: textScale,
        size: size,
        profile: Profile(
          name: 'Ngozi',
          preferences: const Preferences(learnWords: true),
        ),
        memories: MemoryRepository(),
        stories: StoryRepository(),
      );
      await openTab(tester, 'Exercises');
      await tapInList(tester, find.text('Recall cards'));
      await tester.pumpAndSettle();
      expect(find.text('A new word'), findsOneWidget);
    }

    Future<void> photoDeleted(
      WidgetTester tester, {
      double textScale = 1,
      Size size = phone,
    }) async {
      await pumpApp(tester, textScale: textScale, size: size);
      await openTab(tester, 'Family');
      await tapFirstInList(
        tester,
        find.widgetWithText(TextButton, 'Delete photo'),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Family photo deleted.'), findsOneWidget);
    }

    Future<void> addPhoto(
      WidgetTester tester, {
      double textScale = 1,
      Size size = phone,
    }) async {
      await pumpApp(tester, textScale: textScale, size: size);
      await openTab(tester, 'Family');
      await tapInList(tester, find.text('Add a family photo'));
      await tester.pumpAndSettle();
      // Saved with nothing filled in, so the error shows too.
      await tapInList(tester, find.text('Save family photo'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await tester.pumpAndSettle();
      expect(find.text('Please fill this in'), findsOneWidget);
    }

    Future<void> practised(
      WidgetTester tester, {
      double textScale = 1,
      Size size = phone,
    }) async {
      await pumpApp(
        tester,
        textScale: textScale,
        size: size,
        progress: ProgressStore(
          initial: [
            TaskSession(
              taskId: 'recall_cards',
              domain: CognitiveDomain.episodicMemory,
              startedAt: DateTime.now(),
              trials: const [Trial(correct: true)],
            ),
          ],
        ),
      );
      await tapInList(tester, find.text(SessionCard.practisedText));
      await tester.pumpAndSettle();
    }

    final screens =
        <
          (
            String,
            Future<void> Function(WidgetTester, {double textScale, Size size}),
          )
        >[
          ('A new word', newWord),
          ('Family photo deleted', photoDeleted),
          ('Add a family photo', addPhoto),
          ('Today, practised', practised),
        ];

    for (final (name, open) in screens) {
      for (final brightness in Brightness.values) {
        testWidgets('${brightness.name}: $name meets the guidelines', (
          tester,
        ) async {
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final handle = tester.ensureSemantics();
          await open(tester);
          expect(
            Theme.of(tester.element(find.byType(Scaffold).last)).brightness,
            brightness,
          );
          await expectGuidelines(tester);
          expectNoSmallText(tester, name);
          handle.dispose();
          // Lets the Undo time run out.
          await tester.pump(const Duration(seconds: 11));
          await tester.pumpAndSettle();
        });
      }

      testWidgets('$name fits a small phone at 200% text', (tester) async {
        await open(tester, textScale: 2, size: const Size(320, 568));
        expect(tester.takeException(), isNull);
        expectNoSmallText(tester, name);
        await scrollThrough(tester, where: name);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 11));
        await tester.pumpAndSettle();
      });
    }

    for (final (dialog, open) in [
      ...dialogs,
      (
        'Stop this exercise?',
        (WidgetTester tester) async {
          await openTab(tester, 'Exercises');
          await tapInList(tester, find.text('Memory Lane'));
          await tester.pumpAndSettle();
          await tester.pageBack();
        },
      ),
    ]) {
      testWidgets('the "$dialog" dialog fits a small phone at 200% text', (
        tester,
      ) async {
        await pumpApp(
          tester,
          textScale: 2,
          size: const Size(320, 568),
          stories: sampleStories(),
          dailyPhotos: samplePhotos(),
        );
        await open(tester);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(tester.takeException(), isNull, reason: dialog);
        // Both buttons can be scrolled to and tapped.
        final buttons = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        expect(buttons, findsNWidgets(2));
        for (final button in buttons.evaluate().toList().reversed) {
          final finder = find.byWidget(button.widget);
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          expect(finder.hitTestable(), findsOneWidget, reason: dialog);
        }
        expectNoSmallText(tester, dialog);
      });
    }

    for (final (page, open) in <(String, Future<void> Function(WidgetTester))>[
      ('Welcome', (tester) async {}),
      (
        'Add a family photo',
        (tester) async {
          await openTab(tester, 'Family');
          await tapInList(tester, find.text('Add a family photo'));
        },
      ),
      (
        'Tell today\'s story',
        (tester) async => tapInList(tester, find.text('Tell today\'s story')),
      ),
      (
        'Photo of the day',
        (tester) async => tapInList(tester, find.text('Photo of the day')),
      ),
    ]) {
      testWidgets('$page: every box\'s question is shown in full at 200% '
          'text', (tester) async {
        await pumpApp(
          tester,
          textScale: 2,
          profile: page == 'Welcome' ? Profile() : null,
        );
        await open(tester);
        await tester.pumpAndSettle();
        final boxes = find.byType(TextField);
        expect(boxes, findsWidgets);
        final cutOff = [
          for (final paragraph in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.byType(InputDecorator),
              matching: find.byType(RichText),
            ),
          ))
            // Examples ("For example: …") wrap onto up to four lines; the
            // test font is far wider than a real one, so only the
            // questions are checked here.
            if (paragraph.didExceedMaxLines &&
                !paragraph.text.toPlainText().startsWith('For example'))
              paragraph.text.toPlainText(),
        ];
        expect(cutOff, isEmpty);
        // Each box has its question, which wraps as it needs to.
        expect(find.byType(LabelAbove), findsNWidgets(boxes.evaluate().length));
      });
    }

    testWidgets('the Family page opening line is short at 200% text', (
      tester,
    ) async {
      await pumpApp(tester, textScale: 2, size: const Size(320, 568));
      await openTab(tester, 'Family');
      final intro = find.text(FamilyScreen.introText);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: intro, matching: find.byType(RichText)),
      );
      final style = paragraph.text.style!;
      final lineHeight =
          paragraph.textScaler.scale(style.fontSize!) * (style.height ?? 1);
      final lines = (tester.getSize(intro).height / lineHeight).round();
      // Test glyphs are square, so a line here holds about half the words
      // it would on a phone: eight lines here is about four there. The
      // old line took eighteen, filling three screens of this size.
      expect(lines, lessThanOrEqualTo(8));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Add a family photo stays on a small phone at 200% text', (
      tester,
    ) async {
      await pumpApp(tester, textScale: 2, size: const Size(320, 568));
      await openTab(tester, 'Family');
      final add = find.ancestor(
        of: find.text('Add a family photo'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      final rect = tester.getRect(add);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
      expect(rect.bottom, lessThanOrEqualTo(568));
      // Its words wrap rather than run off the screen.
      final words = tester.getRect(find.text('Add a family photo'));
      expect(rect.contains(words.topLeft), isTrue);
      expect(rect.contains(words.bottomRight - const Offset(1, 1)), isTrue);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text('Who is in the photo?'), findsOneWidget);
    });

    testWidgets('after only a new word, the end page fits at 200% text', (
      tester,
    ) async {
      await newWord(tester, textScale: 2, size: const Size(320, 568));
      await tester.scrollUntilVisible(find.text('Got it'), 300);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final note = find.text(RecallCardsScreen.onlyNewWordsText);
      expect(note, findsOneWidget);
      await tester.ensureVisible(find.text('Back'));
      await tester.pumpAndSettle();
      final back = tester.getRect(find.widgetWithText(FilledButton, 'Back'));
      expect(back.bottom, lessThanOrEqualTo(568));
      expect(back.height, greaterThanOrEqualTo(48));
    });

    testWidgets('screen readers: a new word', (tester) async {
      final handle = tester.ensureSemantics();
      await newWord(tester);
      expect(
        find.ancestor(
          of: find.text('A new word'),
          matching: find.byType(Heading),
        ),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Got it'), 300);
      expect(
        tester.getSemantics(find.widgetWithText(FilledButton, 'Got it')),
        isSemantics(isButton: true, label: 'Got it', hasTapAction: true),
      );
      handle.dispose();
    });

    testWidgets('screen readers: Family photo deleted, with Undo', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await photoDeleted(tester);
      // Announced when it appears.
      expect(
        tester.getSemantics(find.text('Family photo deleted.')),
        isSemantics(isLiveRegion: true),
      );
      expect(
        tester.getSemantics(find.widgetWithText(SnackBarAction, 'Undo')),
        isSemantics(isButton: true, label: 'Undo', hasTapAction: true),
      );
      handle.dispose();
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
    });

    testWidgets('screen readers: Add a family photo', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpApp(tester);
      await openTab(tester, 'Family');
      await tester.tap(find.text('Add a family photo'));
      await tester.pumpAndSettle();
      for (final label in [
        'Who is in the photo?',
        'How are they related? (optional)',
        'Where was it? (optional)',
        'What year? (optional)',
        'What\'s the story? (optional)',
        'Who is adding this photo? (optional)',
      ]) {
        final box = find.widgetWithText(FormTextField, label);
        await tester.ensureVisible(box);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(
            find.descendant(of: box, matching: find.byType(EditableText)),
          ),
          isSemantics(isTextField: true),
          reason: label,
        );
        // The question first, then any example.
        expect(
          tester
              .getSemantics(
                find.descendant(of: box, matching: find.byType(EditableText)),
              )
              .label,
          startsWith(label),
          reason: label,
        );
      }
      handle.dispose();
    });

    testWidgets('screen readers: Today, practised', (tester) async {
      final handle = tester.ensureSemantics();
      await practised(tester);
      expect(
        find.ancestor(
          of: find.text('Today\'s session'),
          matching: find.byType(Heading),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text(SessionCard.practisedText)),
        isSemantics(label: SessionCard.practisedText),
      );
      handle.dispose();
    });
  });

  for (final size in [phone, const Size(320, 568)]) {
    testWidgets('every rotating challenge fits at 200% text on '
        '${size.width.round()} x ${size.height.round()}', (tester) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      for (final kind in ChallengeKind.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: kinfoldTheme(Brightness.light),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: const TextScaler.linear(2),
              ),
              child: Scaffold(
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
          ),
        );
        await tester.pumpAndSettle();
        final start = find.text('Start');
        await tester.ensureVisible(start);
        await tester.tap(start);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull, reason: kind.name);
        }
        expectNoSmallText(tester, kind.name);
        // Answer a few, so feedback is shown too.
        for (var i = 0; i < 4; i++) {
          final answers = find.byWidgetPredicate(
            (w) => w is ButtonStyleButton && w.onPressed != null,
          );
          if (answers.evaluate().isEmpty) break;
          await tester.ensureVisible(answers.last);
          await tester.pump();
          await tester.tap(answers.last, warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull, reason: '${kind.name} answer');
        }
      }
    });
  }
}

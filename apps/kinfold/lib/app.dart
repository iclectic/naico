import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'data/daily_photo.dart';
import 'data/habit_store.dart';
import 'data/memory_repository.dart';
import 'data/persistence.dart';
import 'data/profile.dart';
import 'data/progress_store.dart';
import 'data/recall_store.dart';
import 'data/reminders.dart';
import 'data/settings.dart';
import 'data/story.dart';
import 'features/games/games_screen.dart';
import 'features/home/home_screen.dart';
import 'features/home/welcome_screen.dart';
import 'features/my_week/my_week_screen.dart';
import 'features/settings/settings_scope.dart';
import 'features/settings/settings_screen.dart';
import 'features/trends/trends_screen.dart';
import 'theme.dart';
import 'widgets/calm_scaffold_messenger.dart';

/// Shows save problems wherever the person is in the app.
final _messenger = GlobalKey<ScaffoldMessengerState>();

/// Tells the person, calmly, when Kinfold could not save a change.
class SaveProblemNotice extends StatefulWidget {
  const SaveProblemNotice({
    super.key,
    required this.messenger,
    required this.child,
  });

  final GlobalKey<ScaffoldMessengerState> messenger;
  final Widget child;

  static const message =
      'Kinfold could not save your last change. The phone, or the '
      'browser, may be running out of space.';

  @override
  State<SaveProblemNotice> createState() => _SaveProblemNoticeState();
}

class _SaveProblemNoticeState extends State<SaveProblemNotice> {
  DateTime? _lastShown;

  @override
  void initState() {
    super.initState();
    saveFailures.addListener(_tell);
  }

  @override
  void dispose() {
    saveFailures.removeListener(_tell);
    super.dispose();
  }

  void _tell() {
    // Once in a while is enough: one failure often brings others.
    final now = DateTime.now();
    if (_lastShown != null &&
        now.difference(_lastShown!) < const Duration(seconds: 30)) {
      return;
    }
    _lastShown = now;
    widget.messenger.currentState?.showSnackBar(
      const SnackBar(
        content: Text(SaveProblemNotice.message),
        duration: Duration(seconds: 10),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class KinfoldApp extends StatelessWidget {
  KinfoldApp({
    super.key,
    required this.memories,
    required this.progress,
    required this.stories,
    required this.profile,
    HabitStore? habits,
    KeyValueStore? store,
    this.recall,
    this.dailyPhotos,
    this.reminders,
    AppSettings? settings,
  }) : habits = habits ?? HabitStore(),
       store = store ?? InMemoryStore(),
       settings = settings ?? AppSettings();

  final MemoryRepository memories;
  final ProgressStore progress;
  final StoryRepository stories;
  final Profile profile;
  final HabitStore habits;
  final KeyValueStore store;

  /// Recall card progress. Kept in memory only when not given.
  final RecallStore? recall;

  /// Photos of the day. Kept in memory only when not given.
  final DailyPhotoStore? dailyPhotos;

  /// The optional daily reminder. Never shown when not given.
  final Reminders? reminders;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      memories: memories,
      progress: progress,
      stories: stories,
      profile: profile,
      habits: habits,
      store: store,
      recall: recall,
      dailyPhotos: dailyPhotos,
      reminders: reminders,
      child: SettingsScope(
        settings: settings,
        child: ListenableBuilder(
          listenable: settings,
          builder: (context, _) {
            // Kinfold's own switch, or the phone's "remove animations".
            final reduceMotion =
                settings.reduceMotion ||
                (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
            return SaveProblemNotice(
              messenger: _messenger,
              child: MaterialApp(
                title: 'Kinfold',
                // British English, so screen readers use British
                // pronunciation. Material's built-in English strings cover
                // it, with no extra packages.
                locale: const Locale('en', 'GB'),
                supportedLocales: const [Locale('en', 'GB')],
                debugShowCheckedModeBanner: false,
                theme: kinfoldTheme(
                  Brightness.light,
                  reduceMotion: reduceMotion,
                ),
                darkTheme: kinfoldTheme(
                  Brightness.dark,
                  reduceMotion: reduceMotion,
                ),
                themeAnimationDuration: reduceMotion
                    ? Duration.zero
                    : kThemeAnimationDuration,
                builder: (context, child) => ReadableWidth(
                  child: ApplySettings(
                    settings: settings,
                    // Below the settings, so snack bars know whether to
                    // reduce motion.
                    child: CalmScaffoldMessenger(
                      key: _messenger,
                      child: child!,
                    ),
                  ),
                ),
                // Ask for the player's name once, then go straight to the app.
                home: ListenableBuilder(
                  listenable: profile,
                  builder: (context, _) => profile.name == null
                      ? const WelcomeScreen()
                      : const HomeShell(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Four big, labelled tabs. Labels are always shown: icons alone are hard to
/// learn for people new to smartphones.
class HomeShell extends StatefulWidget {
  /// The time now. Tests change it to move to another day.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// The day the tabs were built for. When Kinfold comes back on a later
  /// day (left open overnight), the tabs are built afresh, so ticks,
  /// suggestions and today's session belong to the new day.
  late String _day = _today();
  late final _lifecycle = AppLifecycleListener(onResume: _resumed);

  static String _today() =>
      HomeShell.clock().toIso8601String().substring(0, 10);

  void _checkDay() {
    final today = _today();
    if (today != _day) setState(() => _day = today);
  }

  /// Kinfold is back in front. The person may have changed the phone's
  /// notification settings meanwhile, so the reminder checks again.
  void _resumed() {
    _checkDay();
    AppScope.of(context).reminders.checkAllowed();
  }

  @override
  void initState() {
    super.initState();
    _lifecycle; // Starts listening.
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  static const _tabs = [
    (title: 'Kinfold', label: 'Today', icon: Icons.wb_sunny_rounded),
    (title: 'Exercises', label: 'Exercises', icon: Icons.extension_rounded),
    (title: 'My week', label: 'My week', icon: Icons.event_available_rounded),
    (title: 'Your progress', label: 'Progress', icon: Icons.insights_rounded),
  ];

  /// The app bar has room for 150% text at most beside the Settings button.
  /// That is still well above the 18 pt minimum, and the page below grows
  /// to the full 200%.
  static Widget _clampText(Widget child) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5, child: child);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _clampText(Text(_tabs[_index].title)),
        actions: [
          // Labelled, not just a cog: icons alone are hard to recognise.
          if (_index == 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _clampText(
                TextButton.icon(
                  onPressed: () => SettingsScreen.open(context),
                  icon: const Icon(Icons.settings_rounded),
                  label: const Text('Settings'),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _index,
          children: [
            HomeScreen(key: ValueKey('today-$_day')),
            GamesScreen(key: ValueKey('exercises-$_day')),
            MyWeekScreen(key: ValueKey('week-$_day')),
            TrendsScreen(key: ValueKey('progress-$_day')),
          ],
        ),
      ),
      bottomNavigationBar: _tabBar(context),
    );
  }

  /// The tabs, with icons and words that grow with the text as far as
  /// they fit: on a small phone at large text, a tab's word (such as
  /// "Exercises") would otherwise break in the middle and be cut off at
  /// the bottom of the screen.
  Widget _tabBar(BuildContext context) {
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final style =
        theme.navigationBarTheme.labelTextStyle?.resolve(const {
          WidgetState.selected,
        }) ??
        theme.textTheme.labelMedium;
    // The largest size at which the longest word fits across one tab, and
    // never above Material's 130%. Never below 100%: words keep their
    // 18 pt, and wrap if they must, with the bar growing to show them.
    final tabWidth = MediaQuery.sizeOf(context).width / _tabs.length;
    TextPainter measure(String text, double scale, {double? width}) =>
        TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.linear(scale),
        )..layout(maxWidth: width ?? double.infinity);
    double widthOf(String text) {
      final painter = measure(text, 1);
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final widest = _tabs.map((t) => widthOf(t.label)).reduce(max);
    final fits = widest == 0 ? 1.3 : (tabWidth - 8) / widest;
    final labelScale = min(scale, fits.clamp(1, 1.3)).toDouble();
    // Room for the words as they are laid out, on as many lines as they
    // take, above Material's 80 for one line at 100%.
    double heightOf(String text, double scale, {double? width}) {
      final painter = measure(text, scale, width: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final oneLine = heightOf('Today', 1);
    final tallest = _tabs
        .map((t) => heightOf(t.label, labelScale, width: tabWidth))
        .reduce(max);
    final barHeight = 80.0 + max(0.0, tallest - oneLine);
    final scheme = theme.colorScheme;
    final iconSize = navigationIconSizeFor(scale);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: labelScale,
      child: NavigationBar(
        height: barHeight,
        // The highlight behind the chosen tab grows into place, unless
        // motion is reduced.
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : null,
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final t in _tabs)
            NavigationDestination(
              icon: Icon(
                t.icon,
                size: iconSize,
                color: scheme.onSurfaceVariant,
              ),
              selectedIcon: Icon(
                t.icon,
                size: iconSize,
                color: scheme.onSecondaryContainer,
              ),
              label: t.label,
              // The word is always shown, so a tooltip repeating it only
              // covers the page after a long press or a mouse click.
              tooltip: '',
            ),
        ],
      ),
    );
  }
}

/// On a tablet or a wide browser window, keeps the app in a centred
/// column so lines of text stay a comfortable length. Inside it, the screen
/// size reported to widgets is the column's.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child});

  static const maxWidth = 720.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Tablets and wide windows only: a phone on its side keeps the full
    // width.
    if (media.size.width <= maxWidth || media.size.shortestSide < 600) {
      return child;
    }
    // The column is well clear of any notch or rounded corner at the sides.
    EdgeInsets noSides(EdgeInsets e) => e.copyWith(left: 0, right: 0);
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          child: MediaQuery(
            data: media.copyWith(
              size: Size(maxWidth, media.size.height),
              padding: noSides(media.padding),
              viewPadding: noSides(media.viewPadding),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

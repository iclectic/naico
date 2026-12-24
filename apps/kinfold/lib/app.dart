import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'data/habit_store.dart';
import 'data/memory_repository.dart';
import 'data/persistence.dart';
import 'data/profile.dart';
import 'data/progress_store.dart';
import 'data/recall_store.dart';
import 'data/story.dart';
import 'features/games/games_screen.dart';
import 'features/home/home_screen.dart';
import 'features/home/welcome_screen.dart';
import 'features/my_week/my_week_screen.dart';
import 'features/trends/trends_screen.dart';
import 'theme.dart';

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
  }) : habits = habits ?? HabitStore(),
       store = store ?? InMemoryStore();

  final MemoryRepository memories;
  final ProgressStore progress;
  final StoryRepository stories;
  final Profile profile;
  final HabitStore habits;
  final KeyValueStore store;

  /// Recall card progress. Kept in memory only when not given.
  final RecallStore? recall;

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
      child: MaterialApp(
        title: 'Kinfold',
        debugShowCheckedModeBanner: false,
        theme: kinfoldTheme(Brightness.light),
        darkTheme: kinfoldTheme(Brightness.dark),
        // Ask for the player's name once, then go straight to the app.
        home: ListenableBuilder(
          listenable: profile,
          builder: (context, _) =>
              profile.name == null ? const WelcomeScreen() : const HomeShell(),
        ),
      ),
    );
  }
}

/// Four big, labelled tabs. Labels are always shown: icons alone are hard to
/// learn for people new to smartphones.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _tabs = [
    (title: 'Kinfold', label: 'Today', icon: Icons.wb_sunny_rounded),
    (title: 'Exercises', label: 'Exercises', icon: Icons.extension_rounded),
    (title: 'My week', label: 'My week', icon: Icons.event_available_rounded),
    (title: 'Your progress', label: 'Progress', icon: Icons.insights_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_tabs[_index].title)),
      body: SafeArea(
        child: IndexedStack(
          index: _index,
          children: const [
            HomeScreen(),
            GamesScreen(),
            MyWeekScreen(),
            TrendsScreen(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final t in _tabs)
            NavigationDestination(icon: Icon(t.icon), label: t.label),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'data/memory_repository.dart';
import 'data/progress_store.dart';
import 'features/family/family_screen.dart';
import 'features/games/games_screen.dart';
import 'features/home/home_screen.dart';
import 'features/trends/trends_screen.dart';
import 'theme.dart';

class KinfoldApp extends StatelessWidget {
  const KinfoldApp({
    super.key,
    required this.memories,
    required this.progress,
    this.playerName = 'Ngozi',
  });

  final MemoryRepository memories;
  final ProgressStore progress;
  final String playerName;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      memories: memories,
      progress: progress,
      playerName: playerName,
      child: MaterialApp(
        title: 'Kinfold',
        debugShowCheckedModeBanner: false,
        theme: kinfoldTheme(Brightness.light),
        darkTheme: kinfoldTheme(Brightness.dark),
        home: const HomeShell(),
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
    (title: 'Games', label: 'Games', icon: Icons.extension_rounded),
    (title: 'Family', label: 'Family', icon: Icons.family_restroom_rounded),
    (title: 'Your trends', label: 'Trends', icon: Icons.insights_rounded),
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
            FamilyScreen(),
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

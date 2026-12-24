import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../games/game_catalog.dart';
import '../games/games_screen.dart';
import 'mind_garden.dart';

/// Today: the garden, a streak, and three suggested games.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final streak = progress.streakDays();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Hello, ${scope.playerName}',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              streak > 1
                  ? 'You have played $streak days in a row.'
                  : 'A few minutes of play is a lovely start to the day.',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            MindGarden(points: progress.gardenPoints),
            const SizedBox(height: 8),
            Text(
              '${progress.gardenPoints} flowers in your garden',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            Text('Today\'s games', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final game in gameCatalog.take(3))
              GameCard(
                game: game,
                playedToday: progress.playedToday(game.taskId),
              ),
          ],
        );
      },
    );
  }
}

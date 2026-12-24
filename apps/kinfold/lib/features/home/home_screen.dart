import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../games/game_catalog.dart';
import '../games/games_screen.dart';
import '../stories/tell_story_screen.dart';
import '../../data/progress_store.dart';
import '../info/info_pages.dart';

/// Today: the weekly goal, today's story and suggested exercises.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([progress, scope.stories, scope.profile]),
      builder: (context, _) {
        final toldToday = scope.stories.toldToday();
        final thisWeek = progress.daysPlayedThisWeek();
        final returning =
            thisWeek == 0 &&
            progress.daysPlayedLastWeek() == 0 &&
            progress.sessions.isNotEmpty;
        const goal = ProgressStore.weeklyGoalDays;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Hello, ${scope.profile.name ?? 'there'}',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              returning
                  ? 'Welcome back. Shall we start with a short one?'
                  : 'This week: ${thisWeek.clamp(0, goal)} of $goal sessions.',
              style: theme.textTheme.titleLarge,
            ),
            if (!returning && thisWeek >= goal)
              Text(
                'You have reached this week\'s goal.',
                style: theme.textTheme.bodyLarge,
              ),
            const SizedBox(height: 24),
            Card(
              color: theme.colorScheme.tertiaryContainer,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: Icon(
                  toldToday ? Icons.check_circle_rounded : Icons.mic_rounded,
                  size: 36,
                ),
                title: Text(
                  toldToday ? 'Story told today' : 'Tell today\'s story',
                  style: theme.textTheme.titleLarge,
                ),
                subtitle: Text(
                  toldToday
                      ? 'Tell another, or come back tomorrow to recall it.'
                      : 'A few sentences about anything. Tomorrow, see what '
                            'you remember.',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TellStoryScreen()),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text('Today\'s exercises', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final game in gameCatalog.take(3))
              GameCard(
                game: game,
                playedToday: progress.playedToday(game.taskId),
              ),
            const SizedBox(height: 24),
            const InfoLinks(),
          ],
        );
      },
    );
  }
}

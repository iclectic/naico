import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../games/game_catalog.dart';
import '../games/games_screen.dart';
import '../stories/tell_story_screen.dart';
import '../info/info_pages.dart';
import '../session/session_plan.dart';
import '../session/session_screen.dart';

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
        final goal = scope.profile.preferences.weeklyGoalDays;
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
            const SessionCard(),
            const SizedBox(height: 16),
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
            for (final game in gameCatalog.where((g) => g.inExercises).take(3))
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

/// Start a short or standard session, or carry on with today's.
class SessionCard extends StatefulWidget {
  const SessionCard({super.key});

  @override
  State<SessionCard> createState() => _SessionCardState();
}

class _SessionCardState extends State<SessionCard> {
  /// Opens a session, then refreshes: stopping part-way changes what this
  /// card offers even when no exercise was saved.
  Future<void> _open(SessionKind kind, {int startAt = 0}) async {
    await SessionScreen.open(context, kind, startAt: startAt);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = AppScope.of(context);
    final unfinished = SessionProgress.unfinishedToday(scope.store);
    Widget button(
      String label,
      VoidCallback onPressed, {
      bool main = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: main
          ? FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: onPressed,
              child: Text(label),
            )
          : OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: onPressed,
              child: Text(label),
            ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Today\'s session', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Speed first, then recall, then a challenge. You can stop '
              'between exercises.',
              style: theme.textTheme.bodyLarge,
            ),
            if (unfinished != null)
              button(
                'Carry on: ${unfinished.nextIndex} of '
                '${unfinished.kind.taskIds.length} done',
                () => _open(unfinished.kind, startAt: unfinished.nextIndex),
                main: true,
              ),
            for (final kind in SessionKind.values)
              button(
                '${kind.title} (about ${kind.minutes} minutes)',
                () => _open(kind),
                main: unfinished == null && kind == SessionKind.short,
              ),
          ],
        ),
      ),
    );
  }
}

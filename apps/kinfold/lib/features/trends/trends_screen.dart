import 'package:cognikit/cognikit.dart' show TaskSession, screenReaderTrialKey;
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/habit_store.dart';
import '../games/game_catalog.dart';
import 'exercise_progress.dart';
import 'sparkline.dart';
import '../../widgets/heading.dart';

/// Progress per exercise: early results compared with recent ones.
///
/// Deliberately says nothing about health. Results going down get the same
/// calm explanation every time and never a medical suggestion.
/// Whether [session] was run with a screen reader, which gives more time
/// and includes speech in reaction times.
bool spokenSession(TaskSession session) =>
    session.trials.any((t) => t.data?[screenReaderTrialKey] == true);

/// The sessions to put on one trend: those run the same way as the latest,
/// with or without a screen reader, so that switching one on or off does
/// not look like a sudden change.
List<TaskSession> comparableSessions(List<TaskSession> sessions) {
  if (sessions.isEmpty) return sessions;
  final spoken = spokenSession(sessions.last);
  return [
    for (final s in sessions)
      if (spokenSession(s) == spoken) s,
  ];
}

class TrendsScreen extends StatelessWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([progress, scope.habits]),
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _HabitsCard(habits: scope.habits),
          if (progress.isDemo)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: theme.colorScheme.tertiaryContainer,
              child: const ListTile(
                leading: Icon(Icons.science_rounded),
                title: Text('Demo history'),
                subtitle: Text(
                  'These charts use made-up sessions so you '
                  'can see how Progress works.',
                ),
              ),
            ),
          // Exercises with results first; the rest are named in one card,
          // so a new user is not shown a long column of empty charts.
          for (final game in gameCatalog.where(
            (g) => g.inProgress && progress.sessionsFor(g.taskId).isNotEmpty,
          ))
            _TrendCard(
              game: game,
              scores: [
                for (final s in comparableSessions(
                  progress.sessionsFor(game.taskId),
                ))
                  ?game.metric.scoreOf(s),
              ],
            ),
          if ([
                for (final g in gameCatalog)
                  if (g.inProgress && progress.sessionsFor(g.taskId).isEmpty)
                    g.title,
              ]
              case final untried when untried.isNotEmpty)
            Card(
              // The same width as the cards above it.
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Heading(
                      'Not tried yet',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${untried.join(', ')}. Results appear here after '
                      'your first go.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Progress shows how you are doing at each exercise compared with '
            'when you started. It is not a measure of brain health.',
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}

/// Habits come first: what people do in real life matters at least as much
/// as exercise results.
class _HabitsCard extends StatelessWidget {
  const _HabitsCard({required this.habits});

  final HabitStore habits;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final week = habits.thisWeek();
    final last = habits.lastWeek();
    final done = week.where((h) => h.done).length;
    final lastDone = last.where((h) => h.done).length;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Heading('My week', style: theme.textTheme.titleLarge),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              week.isEmpty
                  ? 'No plan for this week yet. Choose one in My week.'
                  : 'Habits done this week: $done of ${week.length}.',
              style: theme.textTheme.bodyLarge,
            ),
            if (last.isNotEmpty)
              Text(
                'Last week: $lastDone of ${last.length} done.',
                style: theme.textTheme.bodyLarge,
              ),
          ],
        ),
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.game, required this.scores});

  final GameInfo game;
  final List<double> scores;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metric = game.metric;
    final progress = ExerciseProgress.compare(
      scores,
      higherIsBetter: metric.higherIsBetter,
    );
    final needed = ExerciseProgress.sessionsNeeded();

    final List<String> lines = switch (progress) {
      null => [
        scores.isEmpty
            ? 'Not played yet.'
            : 'Played ${scores.length} of $needed times. Your progress '
                  'appears after $needed sessions.',
      ],
      final p => [
        'When you started: ${metric.format(p.first)}. '
            'Recently: ${metric.format(p.recent)}.',
        p.improved
            ? 'This shows you are improving at this exercise.'
            : 'Scores go up and down with sleep, stress, screen size and '
                  'time of day.',
      ],
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(game.icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Heading(game.title, style: theme.textTheme.titleLarge),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(metric.label, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            for (final line in lines)
              Text(line, style: theme.textTheme.bodyLarge),
            if (scores.length >= 2) ...[
              const SizedBox(height: 12),
              Sparkline(values: scores, higherIsBetter: metric.higherIsBetter),
              // The chart is drawn so that up is always the good way, even
              // for times, where a smaller number is quicker.
              Text(
                'Your first go is on the left and your latest on the right. '
                'Higher on the line means '
                '${metric.higherIsBetter ? 'better' : 'quicker'}.',
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

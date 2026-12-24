import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../games/game_catalog.dart';
import 'sparkline.dart';

/// The "cognitive weather report": each game compared with the player's own
/// early baseline.
class TrendsScreen extends StatelessWidget {
  const TrendsScreen({super.key});

  static const analyzer = TrendAnalyzer();

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (progress.isDemo)
            Card(
              color: theme.colorScheme.tertiaryContainer,
              child: const ListTile(
                leading: Icon(Icons.science_rounded),
                title: Text('Demo history'),
                subtitle: Text(
                  'These charts use made-up sessions so you '
                  'can see how Trends works.',
                ),
              ),
            ),
          for (final game in gameCatalog)
            _TrendCard(
              game: game,
              scores: [
                for (final s in progress.sessionsFor(game.taskId))
                  ?game.metric.score(s),
              ],
            ),
          const SizedBox(height: 8),
          Text(
            'Kinfold compares you with yourself, not with anyone else. Scores '
            'naturally go up and down with sleep, mood and health. Kinfold is '
            'not a medical device and cannot diagnose any condition. If you '
            'are worried about your memory, please talk to your GP.',
            style: theme.textTheme.bodyMedium,
          ),
        ],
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
    final report = TrendsScreen.analyzer.analyze(
      scores,
      higherIsBetter: game.metric.higherIsBetter,
    );
    final (icon, headline, detail) = switch (report.status) {
      TrendStatus.insufficientData => (
        Icons.eco_rounded,
        'Getting to know you',
        '${report.sessionsAvailable} of ${report.sessionsNeeded} sessions '
            'played. Trends appear once Kinfold learns your usual level.',
      ),
      TrendStatus.steady => (
        Icons.wb_sunny_rounded,
        'Steady',
        'You are performing at your usual level.',
      ),
      TrendStatus.improving => (
        Icons.trending_up_rounded,
        'Brightening',
        'Recently better than your early sessions. Practice pays off!',
      ),
      TrendStatus.declining => (
        Icons.cloud_rounded,
        'A bit cloudy lately',
        'Recent sessions are below your usual level. This happens with '
            'tiredness or illness. If it continues, a chat with your GP '
            'could help.',
      ),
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
                  child: Text(game.title, style: theme.textTheme.titleLarge),
                ),
                Icon(icon, size: 32, color: theme.colorScheme.primary),
              ],
            ),
            const SizedBox(height: 8),
            Text(headline, style: theme.textTheme.titleMedium),
            Text(detail, style: theme.textTheme.bodyLarge),
            if (scores.length >= 2) ...[
              const SizedBox(height: 12),
              Sparkline(values: scores),
              const SizedBox(height: 4),
              Text(
                '${game.metric.label}: latest '
                '${game.metric.format(scores.last)}'
                '${game.metric.higherIsBetter ? '' : ' (lower is better)'}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

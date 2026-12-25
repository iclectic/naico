import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../widgets/heading.dart';
import 'exercise_builder.dart';
import 'exercise_exit_guard.dart';
import 'game_catalog.dart';

/// Hosts one game full screen, saves the result and shows a kind summary.
class GameRunnerScreen extends StatelessWidget {
  const GameRunnerScreen({super.key, required this.game});

  final GameInfo game;

  static Future<void> open(BuildContext context, GameInfo game) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => GameRunnerScreen(game: game)));

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);

    void finish(TaskSession session) {
      scope.progress.add(session);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => _ResultScreen(game: game, session: session),
        ),
      );
    }

    final body = buildExercise(context, game, onComplete: finish);

    return Scaffold(
      appBar: AppBar(title: Text(game.title)),
      body: SafeArea(child: ExerciseExitGuard(child: body)),
    );
  }
}

class _ResultScreen extends StatelessWidget {
  const _ResultScreen({required this.game, required this.session});

  final GameInfo game;
  final TaskSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = game.metric.score(session);
    return Scaffold(
      appBar: AppBar(title: Text(game.title)),
      // Scrolls, so the message and Back fit a small phone at large text.
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  size: 96,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Heading(
                  'Done. That\'s this exercise finished.',
                  style: theme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                if (score != null)
                  Text(
                    '${game.metric.label}: ${game.metric.format(score)}',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Back'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../memory_lane/memory_lane_game.dart';
import '../recall_cards/recall_cards_screen.dart';
import '../speed/quick_look_game.dart';
import '../stories/story_recall_game.dart';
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
    // Set from the Settings screen or the phone's own setting.
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    void finish(TaskSession session) {
      scope.progress.add(session);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => _ResultScreen(game: game, session: session),
        ),
      );
    }

    final Widget body = switch (game.taskId) {
      MemoryLaneGame.taskId => MemoryLaneGame(
        memories: scope.memories.memories,
        onComplete: finish,
      ),
      StoryRecallGame.taskId => StoryRecallGame(
        stories: scope.stories.stories,
        memories: scope.memories.memories,
        onComplete: finish,
      ),
      QuickLookGame.taskId => QuickLookGame(
        store: scope.store,
        onComplete: finish,
      ),
      ReactionTimeTask.taskId => ReactionTimeTask(
        onComplete: finish,
        reduceMotion: reduceMotion,
      ),
      StroopTask.taskId => StroopTask(
        onComplete: finish,
        reduceMotion: reduceMotion,
      ),
      NBackTask.taskId => NBackTask(
        onComplete: finish,
        reduceMotion: reduceMotion,
      ),
      // Shows its own end screen and saves its own session.
      RecallCardsScreen.taskId => const RecallCardsScreen(),
      _ => Center(child: Text('Unknown game ${game.taskId}')),
    };

    return Scaffold(
      appBar: AppBar(title: Text(game.title)),
      body: SafeArea(child: body),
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
      body: Center(
        child: Padding(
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
              Text(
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
                child: const Text('Back to Today'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

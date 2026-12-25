import 'package:cognikit/cognikit.dart' show screenReaderOn;
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../family/family_screen.dart';
import '../course/photo_course_screen.dart';
import '../../widgets/heading.dart';
import 'game_catalog.dart';
import 'game_runner_screen.dart';
import '../settings/settings_scope.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = AppScope.of(context).progress;
    final reader = screenReaderOn(context);
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            clipBehavior: Clip.antiAlias,
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: ListTile(
              minTileHeight: 72,
              leading: Icon(
                Icons.family_restroom_rounded,
                size: scaledIconSize(context, 32),
              ),
              title: Text(
                'Family photos and stories',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: const Text('Add or change what the exercises use.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: AppBar(
                      title: const Text('Family photos and stories'),
                    ),
                    body: const SafeArea(child: FamilyScreen()),
                  ),
                ),
              ),
            ),
          ),
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              minTileHeight: 72,
              leading: Icon(
                Icons.photo_camera_rounded,
                size: scaledIconSize(context, 32),
              ),
              title: Text(
                'Photography course',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: const Text(
                'Eight short ideas to try with Photo of the day.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PhotoCourseScreen(),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: Heading(
              'All exercises',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (final game in gameCatalog.where(
            (g) => g.inExercises && !(reader && g.visualOnly),
          ))
            GameCard(game: game, playedToday: playedToday(progress, game)),
          if (reader)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                visualOnlyNote,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
        ],
      ),
    );
  }
}

class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.game, this.playedToday = false});

  final GameInfo game;
  final bool playedToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      // One tap target, so a screen reader reads it as one sentence: the
      // title, what it is, the skill and, when it applies, Played today.
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: () => GameRunnerScreen.open(context, game),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(
                      game.icon,
                      size: 34,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(game.title, style: theme.textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          game.description,
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          game.skill,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        if (playedToday) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.check_circle_rounded,
                                size: scaledIconSize(context, 28),
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Played today',
                                  style: theme.textTheme.labelLarge,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/story.dart';
import '../daily_photo/daily_photo_screen.dart' show dayLabel;

/// The stories the person has told, newest first. Stories skipped in
/// recall cards are shown too, and can be used in recall cards again.
class YourStoriesScreen extends StatelessWidget {
  const YourStoriesScreen({super.key, this.clock});

  /// The current time, used when bringing recall cards back. Defaults to
  /// [DateTime.now]; tests pass a fixed day.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stories = AppScope.of(context).stories;
    return Scaffold(
      appBar: AppBar(title: const Text('Your stories')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: stories,
          builder: (context, _) {
            final newestFirst = [...stories.stories]
              ..sort((a, b) => b.toldAt.compareTo(a.toldAt));
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (newestFirst.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No stories yet',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tell one from Today: a few sentences about '
                            'anything. It will be kept here.',
                            style: theme.textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                for (final s in newestFirst)
                  _StoryTile(key: ValueKey(s.id), story: s, clock: clock),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({super.key, required this.story, required this.clock});

  final Story story;
  final DateTime Function()? clock;

  void _useAgain(BuildContext context) {
    final scope = AppScope.of(context);
    scope.stories.setSkipped(story.id, skipped: false);
    scope.recall.sync(
      scope.memories.memories,
      scope.stories.stories,
      dailyPhotos: scope.dailyPhotos.photos,
      now: (clock ?? DateTime.now)(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(story.title, style: theme.textTheme.titleLarge),
            Text(
              'Told on ${dayLabel(story.toldAt, now: (clock ?? DateTime.now)())}',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(story.text, style: theme.textTheme.bodyLarge),
            if (story.who.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Who: ${story.who}', style: theme.textTheme.bodyMedium),
            ],
            if (story.where.trim().isNotEmpty)
              Text('Where: ${story.where}', style: theme.textTheme.bodyMedium),
            if (story.skipped) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.bedtime_outlined,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Not in recall cards',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => _useAgain(context),
                child: const Text('Use in recall cards again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

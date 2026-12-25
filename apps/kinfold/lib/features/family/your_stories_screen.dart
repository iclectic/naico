import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/recall_store.dart';
import '../../data/story.dart';
import '../daily_photo/daily_photo_screen.dart' show dayLabel;
import '../stories/tell_story_screen.dart';
import '../../widgets/heading.dart';

/// The stories the person has told, newest first. Stories skipped in
/// recall cards are shown too, and can be used in recall cards again.
///
/// Each story can be corrected or deleted.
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
                          Heading(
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

  Future<void> _confirmDelete(BuildContext context) async {
    final scope = AppScope.of(context);
    final delete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this story?'),
        content: Text(
          '"${story.title}" will be removed from Kinfold, with its recall '
          'card.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!(delete ?? false)) return;
    scope.stories.remove(story.id);
    scope.recall.removeSource(RecallCardSource.story, story.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const button = Size(48, 48);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Heading(story.title, style: theme.textTheme.titleLarge),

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
            const SizedBox(height: 8),
            // Words beside the icons: icons alone are easy to miss.
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: button),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TellStoryScreen(editing: story),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: button),
                  onPressed: () => _confirmDelete(context),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

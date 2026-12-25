import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/demo_data.dart';
import '../../data/family_memory.dart';
import '../../data/photo_store.dart';
import '../../data/recall_store.dart';
import '../../widgets/memory_photo.dart';
import '../daily_photo/photos_of_the_day_screen.dart';
import 'add_memory_screen.dart';
import 'your_stories_screen.dart';
import '../../widgets/heading.dart';
import '../../widgets/confirm_dialog.dart';
import '../settings/settings_scope.dart';

/// The family's shared memories, and the way to add more.
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key, this.photos});

  /// Where photos are kept. Defaults to [PhotoStore.shared].
  final PhotoStore? photos;

  /// The page's opening line: short, so at 200% text on a small phone it
  /// does not push everything else off the screen.
  static const introText = 'The exercises ask about these photos and stories.';

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).memories;
    final theme = Theme.of(context);
    final actionStyle = TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
    return Scaffold(
      body: ListenableBuilder(
        listenable: repo,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // A full-width button first, rather than a floating one: a
            // floating button's words cannot wrap, so at large text it was
            // wider than a small phone and covered the list.
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AddMemoryScreen(photos: photos),
                ),
              ),
              icon: const Icon(Icons.add_photo_alternate_rounded),
              label: const Text('Add a family photo'),
            ),
            const SizedBox(height: 16),
            Text(introText, style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            _LinkCard(
              icon: Icons.photo_camera_rounded,
              title: 'Photos of the day',
              subtitle: 'See, change or delete the photos you have taken.',
              builder: (_) => PhotosOfTheDayScreen(photos: photos),
            ),
            _LinkCard(
              icon: Icons.auto_stories_rounded,
              title: 'Your stories',
              subtitle: 'Read, change or delete the stories you have told.',
              builder: (_) => const YourStoriesScreen(),
            ),
            const SizedBox(height: 8),
            if (repo.memories.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Heading(
                        'No family photos yet',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Ask a family member to add a photo, or try Kinfold '
                        'with a sample family first. You can remove the '
                        'samples later.',
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => repo.addAll(demoMemories),
                        child: const Text('Try a sample family'),
                      ),
                    ],
                  ),
                ),
              ),
            for (final m in repo.memories.reversed)
              Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Who, where and when are read from the text below.
                      MemoryPhoto(memory: m, height: 140, label: 'Photo'),
                      const SizedBox(height: 12),
                      Heading(m.whoLine, style: theme.textTheme.titleLarge),
                      // Only what was filled in: everything but who is in
                      // the photo is optional.
                      if (m.whereAndWhen(separator: ' · ') case final whereWhen
                          when whereWhen.isNotEmpty)
                        Text(whereWhen, style: theme.textTheme.titleSmall),
                      if (m.caption.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(m.caption, style: theme.textTheme.bodyLarge),
                      ],
                      if (m.sharedBy case final sharedBy?) ...[
                        const SizedBox(height: 8),
                        Text(sharedBy, style: theme.textTheme.bodyMedium),
                      ],
                      if (m.resting) _RestingRow(memory: m),
                      const SizedBox(height: 4),
                      // Words beside the icons: icons alone are easy to
                      // miss. Snug padding keeps both on one line on most
                      // phones; they wrap when the text is larger.
                      Wrap(
                        spacing: 4,
                        children: [
                          Tooltip(
                            message: 'Edit this family photo',
                            child: TextButton.icon(
                              style: actionStyle,
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AddMemoryScreen(
                                    photos: photos,
                                    editing: m,
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit'),
                            ),
                          ),
                          Tooltip(
                            message: 'Delete this family photo',
                            child: TextButton.icon(
                              style: actionStyle,
                              onPressed: () => _confirmRemove(context, m),
                              icon: const Icon(Icons.delete_outline_rounded),
                              label: const Text('Delete photo'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmRemove(BuildContext context, FamilyMemory m) async {
    final repo = AppScope.of(context).memories;
    final recall = AppScope.of(context).recall;
    final remove = await confirmDialog(
      context,
      title: 'Delete this family photo?',
      content:
          'This photo of ${m.personName} will be deleted from Kinfold, '
          'with its recall cards.',
      keepLabel: 'Keep it',
      actionLabel: 'Delete',
    );
    if (!remove || !context.mounted) return;
    final takenMemory = repo.takeWhere((o) => o.id == m.id);
    final takenCards = recall.takeSource(RecallCardSource.memory, m.id);
    final store = photos ?? PhotoStore.shared;
    var undone = false;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final closed = messenger
        .showSnackBar(
          SnackBar(
            content: const Text('Family photo deleted.'),
            duration: undoTime,
            // Gone after [undoTime], as a snack bar with an action would
            // otherwise stay until tapped. With a screen reader it stays
            // until dismissed, so there is time to reach Undo.
            persist: MediaQuery.accessibleNavigationOf(context),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                undone = true;
                // Exactly as it was: same place in the list, and its
                // recall cards with their progress.
                repo.restore(takenMemory);
                recall.restore(takenCards);
              },
            ),
          ),
        )
        .closed;
    await closed;
    if (undone) {
      // Said, as well as seen, so a screen reader user knows Undo worked.
      messenger.showSnackBar(
        const SnackBar(content: Text('Family photo put back.')),
      );
      return;
    }
    // The photo file is only removed once Undo has gone, and only if no
    // other memory shares it.
    final path = m.imagePath;
    if (path != null && !repo.memories.any((o) => o.imagePath == path)) {
      await store.delete(path);
    }
  }

  /// How long Undo is offered after a family photo is deleted.
  static const undoTime = Duration(seconds: 10);
}

/// Shown on a resting photo: it is left out of Recall cards until the
/// family chooses to use it again.
class _RestingRow extends StatelessWidget {
  const _RestingRow({required this.memory});

  final FamilyMemory memory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Icon(
            Icons.notifications_off_outlined,
            color: theme.colorScheme.secondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Kinfold does not ask about this photo',
              style: theme.textTheme.titleMedium,
            ),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () {
              final scope = AppScope.of(context);
              scope.memories.setResting(memory.id, resting: false);
              scope.recall.sync(
                scope.memories.memories,
                scope.stories.stories,
                dailyPhotos: scope.dailyPhotos.photos,
              );
            },
            child: const Text('Start asking again'),
          ),
        ],
      ),
    );
  }
}

/// A card that opens another page from the Family screen.
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.builder,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minTileHeight: 72,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon, size: scaledIconSize(context, 32)),
        title: Text(title, style: theme.textTheme.titleLarge),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: builder)),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/daily_photo.dart';
import '../../data/photo_store.dart';
import '../../data/recall_store.dart';
import '../../widgets/memory_photo.dart';
import 'daily_photo_screen.dart';
import '../../widgets/heading.dart';
import '../../widgets/confirm_dialog.dart';
import '../../clock.dart';

/// Every photo of the day taken so far, newest first, with the day and the
/// note. Each can be rested, used again or deleted.
class PhotosOfTheDayScreen extends StatelessWidget {
  const PhotosOfTheDayScreen({super.key, this.photos, this.clock});

  /// Where photos are kept. Defaults to [PhotoStore.shared].
  final PhotoStore? photos;

  /// The current time. Defaults to [AppClock.now]; tests pass a fixed day.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final daily = AppScope.of(context).dailyPhotos;
    return Scaffold(
      appBar: AppBar(title: const Text('Photos of the day')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: daily,
          builder: (context, _) {
            final newestFirst = daily.photos.reversed.toList();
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
                            'No photos of the day yet',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Take one from Today: a photo of something you '
                            'notice, and a few words about it. It will be '
                            'kept here.',
                            style: theme.textTheme.bodyLarge,
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  Text(
                    'A few days after each photo, Kinfold asks what it was. '
                    'To leave one out, tap Stop asking about this photo.',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  for (final p in newestFirst)
                    _DailyPhotoTile(
                      key: ValueKey(p.id),
                      photo: p,
                      photos: photos,
                      clock: clock,
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DailyPhotoTile extends StatelessWidget {
  const _DailyPhotoTile({
    super.key,
    required this.photo,
    required this.photos,
    required this.clock,
  });

  final DailyPhoto photo;
  final PhotoStore? photos;
  final DateTime Function()? clock;

  static const _button = Size(48, 48);

  void _setResting(BuildContext context, bool resting) {
    final scope = AppScope.of(context);
    scope.dailyPhotos.setResting(photo.id, resting: resting);
    if (resting) {
      scope.recall.removeSource(RecallCardSource.daily, photo.id);
    } else {
      // Its card comes back, starting afresh.
      scope.recall.sync(
        scope.memories.memories,
        scope.stories.stories,
        dailyPhotos: scope.dailyPhotos.photos,
        now: (clock ?? AppClock.now)(),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final scope = AppScope.of(context);
    final delete = await confirmDialog(
      context,
      title: 'Delete this photo?',
      content:
          'The photo from ${dayLabel(photo.takenOn, now: (clock ?? AppClock.now)())} and your note will be '
          'removed from this device.',
      keepLabel: 'Keep it',
      actionLabel: 'Delete',
    );
    if (!delete) return;
    scope.dailyPhotos.remove(photo.id);
    scope.recall.removeSource(RecallCardSource.daily, photo.id);
    await (photos ?? PhotoStore.shared).delete(photo.imagePath);
  }

  Future<void> _editNote(BuildContext context) async {
    final scope = AppScope.of(context);
    final note = await showDialog<String>(
      context: context,
      animationStyle: dialogAnimationStyle(context),
      builder: (context) => _NoteDialog(initial: photo.note),
    );
    if (note != null) scope.dailyPhotos.setNote(photo.id, note);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = dayLabel(photo.takenOn, now: (clock ?? AppClock.now)());
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MemoryPhoto.daily(
              imagePath: photo.imagePath,
              height: 160,
              // The date is read from the heading below.
              label: 'Your photo of the day',
            ),
            const SizedBox(height: 12),
            Heading(day, style: theme.textTheme.titleLarge),

            const SizedBox(height: 4),
            Text(photo.note, style: theme.textTheme.bodyLarge),
            if (photo.resting)
              Padding(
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
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (photo.resting)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: _button),
                    onPressed: () => _setResting(context, false),
                    child: const Text('Start asking again'),
                  )
                else
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: _button),
                    onPressed: () => _setResting(context, true),
                    icon: const Icon(Icons.notifications_off_outlined),
                    label: const Text('Stop asking about this photo'),
                  ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: _button),
                  onPressed: () => _editNote(context),
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('Edit note'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: _button),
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

/// Asks for a new note. Owns its text controller, so it is disposed only
/// after the dialog has finished closing.
class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.initial});

  final String initial;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  void _save() {
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = 'Please write a few words.');
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    // Announced when the dialog opens, rather than Android's "Alert".
    semanticLabel: 'What is it, and where?',
    // At large text on a small phone, it scrolls rather than run off the
    // bottom of the screen.
    scrollable: true,
    title: const Text('What is it, and where?'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLines: 3,
      maxLength: 140,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        labelText: 'Your note',
        errorText: _error,
        // At large text the message wraps rather than being cut off.
        errorMaxLines: 3,
      ),
      // The message goes once something is typed.
      onChanged: (_) {
        if (_error != null) setState(() => _error = null);
      },
    ),
    actions: [
      TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: _save,
        child: const Text('Save'),
      ),
    ],
  );
}

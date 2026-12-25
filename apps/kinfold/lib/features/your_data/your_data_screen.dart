import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'package:cognikit/cognikit.dart' show ChallengeKind;

import '../../app_scope.dart';
import '../challenges/todays_challenge.dart';
import '../../data/persistence.dart';
import '../../data/photo_store.dart';
import '../../widgets/copy_text.dart';
import '../../widgets/heading.dart';
import '../../theme.dart';
import '../../widgets/confirm_dialog.dart';

/// What Kinfold keeps, a copy of it, and a way to delete all of it.
class YourDataScreen extends StatelessWidget {
  const YourDataScreen({super.key, this.photos});

  /// Defaults to [PhotoStore.shared]; tests pass a fake.
  final PhotoStore? photos;

  /// Shown on Welcome once everything has been deleted.
  static const deletedMessage = 'Everything has been deleted.';

  /// Everything Kinfold has saved, as readable JSON. Photos are listed by
  /// file name only.
  static String exportJson(AppScope scope) {
    String? photoName(String? p) =>
        p == null ? null : (p.startsWith('data:') ? 'photo (web)' : p);
    return const JsonEncoder.withIndent('  ').convert({
      'name': scope.profile.name,
      'memories': [
        for (final m in scope.memories.memories)
          {...m.toJson(), 'imagePath': photoName(m.imagePath)},
      ],
      'stories': [for (final s in scope.stories.stories) s.toJson()],
      'photosOfTheDay': [
        for (final p in scope.dailyPhotos.photos)
          {...p.toJson(), 'imagePath': photoName(p.imagePath)},
      ],
      'sessions': [for (final s in scope.progress.sessions) s.toJson()],
      'weeklyPlans': [for (final h in scope.habits.items) h.toJson()],
      'recallCards': [for (final c in scope.recall.items) c.toJson()],
      'preferences': scope.profile.preferences.toJson(),
      'reminders': scope.reminders.toJson(),
      'quickLookDifficulty': _decodeOrNull(
        scope.store.read('speed.staircase.v1'),
      ),
      'challengeLevels': {
        for (final kind in ChallengeKind.values)
          kind.taskId: TodaysChallenge.savedLevel(scope.store, kind.taskId),
      },
      'photographyCourseWeeksTried': scope.store.read('course.photo.done'),
      'settings': {
        'textSize': scope.store.read('settings.textScale'),
        'reduceMotion': scope.store.read('settings.reduceMotion'),
      },
      // Copies of saved data Kinfold could not read, kept as they were.
      'unreadable': {
        for (final key in scope.store.keys.toList()..sort())
          if (key.contains(PersistedList.unreadableSuffix))
            key: scope.store.read(key),
      },
    });
  }

  static Object? _decodeOrNull(String? raw) {
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return raw;
    }
  }

  /// Deletes every memory, photo, story, result, plan and the name.
  static Future<void> deleteEverything(
    AppScope scope, {
    PhotoStore? photos,
  }) async {
    final photoStore = photos ?? PhotoStore.shared;
    // Reminders come off the phone first, so none arrives after this.
    await scope.reminders.clear();
    for (final m in scope.memories.memories) {
      await photoStore.delete(m.imagePath);
    }
    for (final p in scope.dailyPhotos.photos) {
      await photoStore.delete(p.imagePath);
    }
    await photoStore.deleteAll();
    scope.memories.clear();
    scope.stories.clear();
    scope.progress.clear();
    scope.habits.clear();
    scope.recall.clear();
    scope.dailyPhotos.clear();
    await Future.wait([
      scope.dailyPhotos.saved,
      scope.recall.saved,
      scope.memories.saved,
      scope.stories.saved,
      scope.progress.saved,
      scope.habits.saved,
    ]);
    await scope.store.clear();
    scope.profile.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Your data')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Kinfold keeps your name, family photos, photos of the day, '
              'stories, exercise results and weekly plans on this device only. It has no '
              'servers and sends nothing to the internet.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 12),
            Text(
              'Your phone\'s own backup (Google or iCloud) may include this '
              'data, as it does for most apps.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            Heading('Copy my data', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Copies everything you have added and done, except the photos '
              'themselves, as text you can paste into an email or a document.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy my data'),
              onPressed: () => copyText(
                context,
                exportJson(scope),
                done:
                    'Copied. Open an email or a document, then choose '
                    'Paste.',
              ),
            ),
            const SizedBox(height: 32),
            Heading('Delete everything', style: theme.textTheme.titleLarge),

            const SizedBox(height: 4),
            Text(
              'Removes your name, photos, stories, results and plans from '
              'Kinfold. This cannot be undone.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 52),
              ).merge(destructiveButtonStyle(theme.colorScheme, filled: true)),
              icon: const Icon(Icons.delete_forever_rounded),
              label: const Text('Delete everything'),
              onPressed: () => _confirmDelete(context, scope),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AppScope scope) async {
    final navigator = Navigator.of(context);
    // The app's own messenger, so the message stays when this page has
    // gone and Welcome shows instead.
    final messenger = ScaffoldMessenger.of(context);
    final sure = await confirmDialog(
      context,
      title: 'Delete everything?',
      content:
          'Your name, photos, stories, results and plans will be removed '
          'from Kinfold. This cannot be undone.',
      keepLabel: 'Keep my data',
      actionLabel: 'Delete everything',
    );
    if (!sure) return;
    // An Undo still offered, such as for a deleted family photo, must not
    // bring anything back once everything is gone.
    messenger
      ..clearSnackBars()
      ..removeCurrentSnackBar();
    navigator.popUntil((route) => route.isFirst);
    await deleteEverything(scope, photos: photos);
    // Without a word, jumping to Welcome can look like something broke.
    messenger.showSnackBar(
      const SnackBar(
        content: Text(YourDataScreen.deletedMessage),
        duration: Duration(seconds: 10),
      ),
    );
  }
}

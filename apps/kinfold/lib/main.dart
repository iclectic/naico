import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/daily_photo.dart';
import 'data/demo_data.dart';
import 'data/habit_store.dart';
import 'data/memory_repository.dart';
import 'data/migrations.dart';
import 'data/persistence.dart';
import 'data/photo_store.dart';
import 'data/platform_reminder_scheduler.dart';
import 'data/profile.dart';
import 'data/progress_store.dart';
import 'data/recall_store.dart';
import 'data/reminders.dart';
import 'data/settings.dart';
import 'data/story.dart';
import 'features/your_data/share_data.dart';
import 'logging.dart';
import 'widgets/calm_error.dart';

/// `--dart-define=KINFOLD_DEMO=true` starts with a sample family, stories and
/// three weeks of made-up history. Demo mode keeps everything in memory, so
/// it never mixes with, or overwrites, real saved data.
const _demo = bool.fromEnvironment('KINFOLD_DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  CalmError.install();
  installReleaseErrorLogging();
  await PhotoStore.init();
  // A copy of the person's data shared earlier and not yet removed (see
  // ExportFiles). Not waited for: it never throws and nothing depends on it.
  if (PhotoStore.temporaryPath case final temp?) {
    unawaited(
      ExportFiles.deleteLeftovers(temp, olderThan: const Duration(hours: 1)),
    );
  }

  if (_demo) {
    runApp(
      KinfoldApp(
        profile: Profile(name: 'Ngozi'),
        memories: MemoryRepository(initial: demoMemories),
        stories: StoryRepository(initial: demoStories()),
        progress: ProgressStore(initial: demoHistory(), isDemo: true),
        habits: HabitStore(initial: demoHabits()),
        recall: RecallStore(),
        dailyPhotos: DailyPhotoStore(),
        settings: AppSettings(),
      ),
    );
    return;
  }

  final store = await PrefsStore.open();
  await migrate(store);
  final profile = Profile(store: store);
  final reminders = Reminders(
    profile: profile,
    store: store,
    scheduler: platformReminderScheduler(),
  );
  // Puts saved reminders back on the phone, without holding up the start.
  unawaited(reminders.start());
  runApp(
    KinfoldApp(
      profile: profile,
      memories: MemoryRepository(store: store),
      stories: StoryRepository(store: store),
      progress: ProgressStore(store: store),
      habits: HabitStore(store: store),
      store: store,
      recall: RecallStore(store: store),
      dailyPhotos: DailyPhotoStore(store: store),
      settings: AppSettings(store: store),
      reminders: reminders,
    ),
  );
}

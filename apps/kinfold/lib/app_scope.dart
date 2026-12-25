import 'package:material_ui/material_ui.dart';

import 'data/daily_photo.dart';
import 'data/habit_store.dart';
import 'data/memory_repository.dart';
import 'data/persistence.dart';
import 'data/profile.dart';
import 'data/progress_store.dart';
import 'data/recall_store.dart';
import 'data/reminders.dart';
import 'data/story.dart';

/// Makes the app's shared state available to every screen.
///
/// Screens listen to the individual notifiers with [ListenableBuilder], so
/// only the parts that change rebuild.
class AppScope extends InheritedWidget {
  AppScope({
    super.key,
    required this.memories,
    required this.progress,
    required this.stories,
    required this.profile,
    HabitStore? habits,
    KeyValueStore? store,
    RecallStore? recall,
    DailyPhotoStore? dailyPhotos,
    Reminders? reminders,
    required super.child,
  }) : reminders =
           reminders ??
           (_unsavedReminders[profile] ??= Reminders(profile: profile)),
       habits = habits ?? HabitStore(),
       store = store ?? InMemoryStore(),
       recall = recall ?? (_unsavedRecall[memories] ??= RecallStore()),
       dailyPhotos =
           dailyPhotos ?? (_unsavedDaily[memories] ??= DailyPhotoStore());

  /// Recall progress kept in memory only, for scopes made without a
  /// [RecallStore] (tests). One per memory repository, so rebuilding the
  /// scope keeps the same store.
  static final _unsavedRecall = Expando<RecallStore>();

  /// Photos of the day kept in memory only, like [_unsavedRecall].
  static final _unsavedDaily = Expando<DailyPhotoStore>();

  /// Reminders that are never shown, for scopes made without [Reminders]
  /// (tests). One per profile, like [_unsavedRecall].
  static final _unsavedReminders = Expando<Reminders>();

  final MemoryRepository memories;
  final ProgressStore progress;
  final StoryRepository stories;
  final Profile profile;
  final HabitStore habits;

  /// Where everything is saved. Used by Delete everything.
  final KeyValueStore store;
  final RecallStore recall;

  /// Photos of the day.
  final DailyPhotoStore dailyPhotos;

  /// The optional daily reminder.
  final Reminders reminders;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this context');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope old) =>
      memories != old.memories ||
      progress != old.progress ||
      stories != old.stories ||
      profile != old.profile ||
      habits != old.habits ||
      store != old.store ||
      recall != old.recall ||
      dailyPhotos != old.dailyPhotos ||
      reminders != old.reminders;
}

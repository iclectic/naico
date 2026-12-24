import 'package:material_ui/material_ui.dart';

import 'data/habit_store.dart';
import 'data/memory_repository.dart';
import 'data/persistence.dart';
import 'data/profile.dart';
import 'data/progress_store.dart';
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
    required super.child,
  }) : habits = habits ?? HabitStore(),
       store = store ?? InMemoryStore();

  final MemoryRepository memories;
  final ProgressStore progress;
  final StoryRepository stories;
  final Profile profile;
  final HabitStore habits;

  /// Where everything is saved. Used by Delete everything.
  final KeyValueStore store;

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
      store != old.store;
}

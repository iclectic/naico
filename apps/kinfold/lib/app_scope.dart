import 'package:material_ui/material_ui.dart';

import 'data/memory_repository.dart';
import 'data/progress_store.dart';

/// Makes the app's shared state available to every screen.
///
/// Screens listen to the individual notifiers with [ListenableBuilder], so
/// only the parts that change rebuild.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.memories,
    required this.progress,
    required this.playerName,
    required super.child,
  });

  final MemoryRepository memories;
  final ProgressStore progress;
  final String playerName;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this context');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope old) =>
      memories != old.memories ||
      progress != old.progress ||
      playerName != old.playerName;
}

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/demo_data.dart';
import 'data/memory_repository.dart';
import 'data/progress_store.dart';

/// Seed sample memories and history so the app is explorable straight away.
/// Turn off with `--dart-define=KINFOLD_DEMO=false`.
const _useDemoData = bool.fromEnvironment('KINFOLD_DEMO', defaultValue: true);

void main() {
  runApp(
    KinfoldApp(
      memories: MemoryRepository(_useDemoData ? demoMemories : const []),
      progress: _useDemoData
          ? ProgressStore(initial: demoHistory(), isDemo: true)
          : ProgressStore(),
    ),
  );
}

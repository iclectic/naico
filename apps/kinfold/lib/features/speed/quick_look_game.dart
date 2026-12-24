import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/persistence.dart';

/// `--dart-define=KINFOLD_DEV=true` shows timing details during Quick Look.
const _developer = bool.fromEnvironment('KINFOLD_DEV');

/// The speed exercise, carrying its difficulty from one session to the next.
class QuickLookGame extends StatefulWidget {
  const QuickLookGame({
    super.key,
    required this.store,
    required this.onComplete,
    this.showDebug = _developer,
  });

  static const taskId = SpeedTask.taskId;
  static const stateKey = 'speed.staircase.v1';

  final KeyValueStore store;
  final ValueChanged<TaskSession> onComplete;
  final bool showDebug;

  /// The saved difficulty, or null on the first session or if unreadable.
  static SpeedStaircaseState? savedState(KeyValueStore store) {
    final raw = store.read(stateKey);
    if (raw == null) return null;
    try {
      return SpeedStaircaseState.fromJson(
        jsonDecode(raw) as Map<String, Object?>,
      );
    } on Object catch (error) {
      debugPrint('Could not read $stateKey: $error');
      return null;
    }
  }

  @override
  State<QuickLookGame> createState() => _QuickLookGameState();
}

class _QuickLookGameState extends State<QuickLookGame> {
  static const _config = SpeedConfig();
  final _debug = ValueNotifier<SpeedTaskDebug?>(null);

  @override
  void dispose() {
    _debug.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saved = QuickLookGame.savedState(widget.store);
    final task = SpeedTask(
      onComplete: widget.onComplete,
      config: _config,
      initialState: saved?.forNextSession(_config),
      reduceMotion: MediaQuery.of(context).disableAnimations,
      onStaircaseChanged: (state) => safeWrite(
        widget.store,
        QuickLookGame.stateKey,
        jsonEncode(state.toJson()),
      ),
      onDebug: widget.showDebug ? (d) => _debug.value = d : null,
    );
    if (!widget.showDebug) return task;
    return Column(
      children: [
        Expanded(child: task),
        ValueListenableBuilder(
          valueListenable: _debug,
          builder: (context, d, _) => Container(
            width: double.infinity,
            color: Colors.black,
            padding: const EdgeInsets.all(8),
            child: Text(
              d?.toString() ?? 'Developer: waiting for the first trial',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}

/// One number per session for Progress: higher stages and shorter display
/// times both count as further along. Stage 1 at the slowest setting is 1.
double? quickLookLevel(TaskSession session) {
  const config = SpeedConfig();
  SpeedTrial? last;
  for (final t in session.trials) {
    final data = t.data;
    if (data == null) continue;
    try {
      last = SpeedTrial.fromJson(data);
    } on Object {
      continue;
    }
  }
  if (last == null) return null;
  final range = config.maxFrames - config.minFrames + 1;
  return ((last.stage - 1) * range +
          (config.maxFrames - last.displayFrames) +
          1)
      .toDouble();
}

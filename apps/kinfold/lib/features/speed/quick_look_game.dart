import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../data/persistence.dart';
import '../../logging.dart';

/// `--dart-define=KINFOLD_DEV=true` shows timing details during Quick Look.
const _developer = bool.fromEnvironment('KINFOLD_DEV');

/// The speed exercise, carrying its difficulty from one session to the next.
class QuickLookGame extends StatefulWidget {
  const QuickLookGame({
    super.key,
    required this.store,
    required this.onComplete,
    this.showDebug = _developer,
    this.onSkip,
  });

  static const taskId = SpeedTask.taskId;
  static const stateKey = 'speed.staircase.v1';

  /// Browsers do not report exactly when a picture reached the screen.
  static const webNote =
      'In a web browser, pictures are timed less exactly than in the '
      'phone app.';

  final KeyValueStore store;
  final ValueChanged<TaskSession> onComplete;
  final bool showDebug;

  /// Called from the "nothing was saved" message to move on (in a
  /// session). Without it, the button goes back.
  final VoidCallback? onSkip;

  /// The saved difficulty, or null on the first session or if unreadable.
  static SpeedStaircaseState? savedState(KeyValueStore store) {
    final raw = store.read(stateKey);
    if (raw == null) return null;
    try {
      return SpeedStaircaseState.fromJson(
        jsonDecode(raw) as Map<String, Object?>,
      );
    } on Object catch (error) {
      logProblem('Could not read $stateKey', error);
      return null;
    }
  }

  @override
  State<QuickLookGame> createState() => _QuickLookGameState();
}

class _QuickLookGameState extends State<QuickLookGame> {
  static const _config = SpeedConfig();
  final _debug = ValueNotifier<SpeedTaskDebug?>(null);
  bool _endedEarly = false;

  @override
  void dispose() {
    _debug.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_endedEarly) return _EndedEarly(onSkip: widget.onSkip);
    final saved = QuickLookGame.savedState(widget.store);
    final task = SpeedTask(
      introNote: kIsWeb ? QuickLookGame.webNote : null,
      onComplete: widget.onComplete,
      // Nothing could be timed properly: save nothing and say so.
      onEndedEarly: () => setState(() => _endedEarly = true),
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

/// Shown when no picture could be timed properly. Nothing is saved.
class _EndedEarly extends StatelessWidget {
  const _EndedEarly({this.onSkip});

  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                SpeedTask.endedEarlyMessage,
                style: theme.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onSkip ?? () => Navigator.of(context).maybePop(),
              style: FilledButton.styleFrom(minimumSize: const Size(160, 56)),
              child: Text(onSkip == null ? 'Back' : 'Continue'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Trials at the end of a session that the level is based on.
const _levelTrials = 6;

/// One number per session for Progress: higher stages and shorter display
/// times both count as further along.
///
/// It uses the stage of the session's last trial and the mean display time
/// of up to its last [_levelTrials] trials at that stage, in milliseconds,
/// so one late mistake barely moves it and it means the same on 60 Hz and
/// 120 Hz screens. Each 60 Hz frame (about 16.7 ms) shorter adds 1 and each
/// stage adds 30; stage 1 at the slowest setting is 1. Sessions saved
/// before display times were kept in milliseconds are read as 60 Hz frames.
double? quickLookLevel(TaskSession session) {
  const config = SpeedConfig();
  final trials = <SpeedTrial>[];
  for (final t in session.trials) {
    final data = t.data;
    if (data == null) continue;
    try {
      // Unreadable trials are skipped, never counted over readable ones.
      if (SpeedTrial.fromJson(data) case final trial?) trials.add(trial);
    } on Object {
      continue;
    }
  }
  if (trials.isEmpty) return null;
  final stage = trials.last.stage;
  final recent = trials.reversed
      .takeWhile((t) => t.stage == stage)
      .take(_levelTrials)
      .map((t) => t.displayMs.clamp(config.minMs, config.maxMs))
      .toList();
  final meanMs = recent.reduce((a, b) => a + b) / recent.length;
  final stageRange = (config.maxMs - config.minMs) / msPer60HzFrame + 1;
  return (stage - 1) * stageRange +
      (config.maxMs - meanMs) / msPer60HzFrame +
      1;
}

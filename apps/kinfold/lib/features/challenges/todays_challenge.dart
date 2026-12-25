import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/persistence.dart';
import '../../clock.dart';

/// The rotating challenge: everyday maths, patterns, words or switching,
/// a different one each day. Each keeps its own level between sessions.
///
/// The challenge is chosen once, when this widget is first shown, so one
/// started just before midnight is not swapped for the next day's.
class TodaysChallenge extends StatefulWidget {
  const TodaysChallenge({
    super.key,
    required this.store,
    required this.onComplete,
    this.date,
    this.kind,
  });

  /// The catalogue entry that opens whichever challenge is on today.
  static const taskId = 'challenge_today';

  final KeyValueStore store;
  final ValueChanged<TaskSession> onComplete;

  /// The day to use. Defaults to today.
  final DateTime? date;

  /// A particular challenge, instead of the one for [date].
  final ChallengeKind? kind;

  static String levelKey(String taskId) => 'challenge.$taskId.level';

  /// The saved level for [taskId], 1 if none or unreadable.
  static int savedLevel(KeyValueStore store, String taskId) =>
      int.tryParse(store.read(levelKey(taskId)) ?? '')?.clamp(1, 3) ?? 1;

  @override
  State<TodaysChallenge> createState() => _TodaysChallengeState();
}

class _TodaysChallengeState extends State<TodaysChallenge> {
  late ChallengeKind _kind;

  ChallengeKind _choose() =>
      widget.kind ?? ChallengeRotation.forDate(widget.date ?? AppClock.now());

  @override
  void initState() {
    super.initState();
    _kind = _choose();
  }

  @override
  void didUpdateWidget(TodaysChallenge oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only a different day or challenge asked for by the caller changes it;
    // the clock passing midnight does not.
    if (widget.kind != oldWidget.kind || widget.date != oldWidget.date) {
      _kind = _choose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind;
    final store = widget.store;
    final onComplete = widget.onComplete;
    final level = TodaysChallenge.savedLevel(store, kind.taskId);
    void saveLevel(int l) =>
        safeWrite(store, TodaysChallenge.levelKey(kind.taskId), '$l');
    return switch (kind) {
      ChallengeKind.maths => EverydayMathsChallenge(
        onComplete: onComplete,
        initialLevel: level,
        onLevelChanged: saveLevel,
      ),
      ChallengeKind.patterns => PatternsChallenge(
        onComplete: onComplete,
        initialLevel: level,
        onLevelChanged: saveLevel,
      ),
      ChallengeKind.words => WordsChallenge(
        onComplete: onComplete,
        initialLevel: level,
        onLevelChanged: saveLevel,
      ),
      ChallengeKind.switching => SwitchingChallenge(onComplete: onComplete),
    };
  }
}

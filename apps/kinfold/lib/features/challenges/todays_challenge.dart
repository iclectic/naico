import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/persistence.dart';

/// The rotating challenge: everyday maths, patterns, words or switching,
/// a different one each day. Each keeps its own level between sessions.
class TodaysChallenge extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final kind = this.kind ?? ChallengeRotation.forDate(date ?? DateTime.now());
    final level = savedLevel(store, kind.taskId);
    void saveLevel(int l) => safeWrite(store, levelKey(kind.taskId), '$l');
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

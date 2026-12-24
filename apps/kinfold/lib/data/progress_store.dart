import 'package:cognikit/cognikit.dart';

import 'persistence.dart';

/// Every completed game session, oldest first, saved on the device.
class ProgressStore extends PersistedList<TaskSession> {
  ProgressStore({
    super.store,
    Iterable<TaskSession> initial = const [],
    this.isDemo = false,
  }) : super(
         storageKey: 'sessions.v1',
         fromJson: TaskSession.fromJson,
         toJson: (s) => s.toJson(),
         initial: [...initial]
           ..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
       );

  /// True when the history was generated for demonstration.
  final bool isDemo;

  List<TaskSession> get sessions => items;

  List<TaskSession> sessionsFor(String taskId) =>
      items.where((s) => s.taskId == taskId).toList();

  /// Garden growth: every finished session counts, whatever the score.
  /// Showing up is what matters, so there is no way to lose points.
  int get gardenPoints => items.length;

  bool playedToday(String taskId, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    return items.any(
      (s) => s.taskId == taskId && _dateOnly(s.startedAt) == today,
    );
  }

  /// Consecutive days, ending today or yesterday, with at least one session.
  int streakDays({DateTime? now}) {
    final days = {for (final s in items) _dateOnly(s.startedAt)};
    var day = _dateOnly(now ?? DateTime.now());
    if (!days.contains(day)) day = DateTime(day.year, day.month, day.day - 1);
    var streak = 0;
    while (days.contains(day)) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

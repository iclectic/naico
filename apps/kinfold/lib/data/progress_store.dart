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

  bool playedToday(String taskId, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    return items.any(
      (s) => s.taskId == taskId && _dateOnly(s.startedAt) == today,
    );
  }

  /// Weekly goal: aim for sessions on this many days a week.
  static const weeklyGoalDays = 3;

  /// Days this week (Monday to Sunday) with at least one session.
  int daysPlayedThisWeek({DateTime? now}) =>
      _daysPlayedInWeekStarting(_weekStart(now ?? DateTime.now()));

  /// Days last week with at least one session.
  int daysPlayedLastWeek({DateTime? now}) {
    final start = _weekStart(now ?? DateTime.now());
    return _daysPlayedInWeekStarting(
      DateTime(start.year, start.month, start.day - 7),
    );
  }

  int _daysPlayedInWeekStarting(DateTime start) {
    final end = DateTime(start.year, start.month, start.day + 7);
    return {
      for (final s in items)
        if (!s.startedAt.isBefore(start) && s.startedAt.isBefore(end))
          _dateOnly(s.startedAt),
    }.length;
  }

  static DateTime _weekStart(DateTime now) =>
      DateTime(now.year, now.month, now.day - (now.weekday - 1));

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

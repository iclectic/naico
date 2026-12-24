import 'package:cognikit/cognikit.dart';
import 'package:flutter/foundation.dart';

/// Every completed game session, oldest first.
///
/// In-memory for now; persist with Drift (sessions already serialise to JSON
/// via [TaskSession.toJson]).
class ProgressStore extends ChangeNotifier {
  ProgressStore({Iterable<TaskSession> initial = const [], this.isDemo = false})
    : _sessions = [...initial]
        ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

  final List<TaskSession> _sessions;

  /// True when the history was generated for demonstration.
  final bool isDemo;

  List<TaskSession> get sessions => List.unmodifiable(_sessions);

  List<TaskSession> sessionsFor(String taskId) =>
      _sessions.where((s) => s.taskId == taskId).toList();

  void add(TaskSession session) {
    _sessions.add(session);
    notifyListeners();
  }

  /// Garden growth: every finished session counts, whatever the score.
  /// Showing up is what matters, so there is no way to lose points.
  int get gardenPoints => _sessions.length;

  bool playedToday(String taskId, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    return _sessions.any(
      (s) => s.taskId == taskId && _dateOnly(s.startedAt) == today,
    );
  }

  /// Consecutive days, ending today or yesterday, with at least one session.
  int streakDays({DateTime? now}) {
    final days = {for (final s in _sessions) _dateOnly(s.startedAt)};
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

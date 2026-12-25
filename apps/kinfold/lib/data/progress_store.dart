import 'package:cognikit/cognikit.dart';

import 'persistence.dart';
import '../clock.dart';

/// Every completed game session, oldest first, saved on the device.
class ProgressStore extends PersistedList<TaskSession> {
  ProgressStore({super.store, super.initial, this.isDemo = false})
    : super(
        storageKey: 'sessions.v1',
        fromJson: TaskSession.fromJson,
        toJson: (s) => s.toJson(),
        order: (a, b) => a.startedAt.compareTo(b.startedAt),
      );

  /// True when the history was generated for demonstration.
  final bool isDemo;

  List<TaskSession> get sessions => items;

  List<TaskSession> sessionsFor(String taskId) => [...?_index.byTask[taskId]];

  bool playedToday(String taskId, {DateTime? now}) =>
      _index.daysByTask[taskId]?.contains(_dateOnly(now ?? AppClock.now())) ??
      false;

  /// Sessions by task, and the days each task was played on, worked out
  /// once per change rather than on every look-up.
  _SessionIndex get _index {
    final all = items;
    final index = _indexCache;
    if (index != null && identical(index.of, all)) return index;
    return _indexCache = _SessionIndex(all);
  }

  _SessionIndex? _indexCache;

  /// Whether anything was practised on the day of [now]: the same test
  /// that counts a day in [daysPlayedThisWeek].
  bool practisedToday({DateTime? now}) => practisedOn(now ?? AppClock.now());

  /// Whether anything was practised on [day] (any time that day).
  bool practisedOn(DateTime day) {
    final date = _dateOnly(day);
    return items.any((s) => _dateOnly(s.startedAt) == date);
  }

  /// Days this week (Monday to Sunday) with at least one session.
  int daysPlayedThisWeek({DateTime? now}) =>
      _daysPlayedInWeekStarting(_weekStart(now ?? AppClock.now()));

  /// Days last week with at least one session.
  int daysPlayedLastWeek({DateTime? now}) {
    final start = _weekStart(now ?? AppClock.now());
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
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class _SessionIndex {
  _SessionIndex(this.of) {
    for (final s in of) {
      (byTask[s.taskId] ??= []).add(s);
      (daysByTask[s.taskId] ??= {}).add(_dateOnly(s.startedAt));
    }
  }

  /// The [ProgressStore.items] this was made from.
  final List<TaskSession> of;
  final byTask = <String, List<TaskSession>>{};
  final daysByTask = <String, Set<DateTime>>{};
}

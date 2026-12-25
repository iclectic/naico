import '../content/habit_suggestions.dart';
import 'persistence.dart';
import '../clock.dart';

/// One action chosen for one week, and how many times it has been done.
class PlannedHabit {
  const PlannedHabit({
    required this.weekStart,
    required this.habitId,
    this.timesDone = 0,
  });

  /// Monday of the week, at midnight local time.
  final DateTime weekStart;
  final String habitId;
  final int timesDone;

  HabitSuggestion? get suggestion => habitById(habitId);
  int get target => suggestion?.timesPerWeek ?? 1;
  bool get done => timesDone >= target;

  PlannedHabit copyWith({int? timesDone}) => PlannedHabit(
    weekStart: weekStart,
    habitId: habitId,
    timesDone: timesDone ?? this.timesDone,
  );

  Map<String, Object?> toJson() => {
    'weekStart': _dateKey(weekStart),
    'habitId': habitId,
    'timesDone': timesDone,
  };

  factory PlannedHabit.fromJson(Map<String, Object?> json) => PlannedHabit(
    weekStart: DateTime.parse(json['weekStart']! as String),
    habitId: json['habitId']! as String,
    timesDone: (json['timesDone'] as int?) ?? 0,
  );
}

String _dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The weekly plan: three to five real-world actions each week.
class HabitStore extends PersistedList<PlannedHabit> {
  HabitStore({super.store, super.initial})
    : super(
        storageKey: 'habits.v1',
        fromJson: PlannedHabit.fromJson,
        toJson: (h) => h.toJson(),
      );

  static const minPerWeek = 3;
  static const maxPerWeek = 5;

  static DateTime weekStartOf(DateTime now) =>
      DateTime(now.year, now.month, now.day - (now.weekday - 1));

  List<PlannedHabit> weekOf(DateTime weekStart) => [
    for (final h in items)
      if (h.weekStart == weekStart && h.suggestion != null) h,
  ];

  List<PlannedHabit> thisWeek({DateTime? now}) =>
      weekOf(weekStartOf(now ?? AppClock.now()));

  List<PlannedHabit> lastWeek({DateTime? now}) {
    final start = weekStartOf(now ?? AppClock.now());
    return weekOf(DateTime(start.year, start.month, start.day - 7));
  }

  /// Replaces this week's plan, keeping progress on actions that stay.
  void plan(List<String> habitIds, {DateTime? now}) {
    assert(habitIds.length <= maxPerWeek);
    final start = weekStartOf(now ?? AppClock.now());
    final kept = {for (final h in weekOf(start)) h.habitId: h};
    replaceWhere((h) => h.weekStart == start, [
      for (final id in habitIds)
        kept[id] ?? PlannedHabit(weekStart: start, habitId: id),
    ]);
  }

  /// Counts one more time for [habitId]. [weekStart] picks the week, so a
  /// card still on screen after midnight on Sunday updates its own week.
  void markDone(String habitId, {DateTime? now, DateTime? weekStart}) =>
      _adjust(habitId, 1, now: now, weekStart: weekStart);

  void undo(String habitId, {DateTime? now, DateTime? weekStart}) =>
      _adjust(habitId, -1, now: now, weekStart: weekStart);

  void _adjust(String habitId, int by, {DateTime? now, DateTime? weekStart}) {
    final start = weekStart ?? weekStartOf(now ?? AppClock.now());
    final current = weekOf(start).where((h) => h.habitId == habitId);
    if (current.isEmpty) return;
    final h = current.first;
    final times = (h.timesDone + by).clamp(0, h.target);
    if (times == h.timesDone) return;
    replaceWhere((x) => x.weekStart == start && x.habitId == habitId, [
      h.copyWith(timesDone: times),
    ]);
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/features/trends/exercise_progress.dart';
import 'package:cognikit/cognikit.dart';

void main() {
  test('needs six sessions before comparing', () {
    expect(
      ExerciseProgress.compare([1, 2, 3, 4, 5], higherIsBetter: true),
      isNull,
    );
  });

  test('compares the median of the first and last three', () {
    final p = ExerciseProgress.compare([
      400,
      380,
      390,
      300,
      310,
      290,
    ], higherIsBetter: false)!;
    expect(p.first, 390);
    expect(p.recent, 300);
    expect(p.improved, isTrue);
  });

  test('small or negative changes are not called improvement', () {
    expect(
      ExerciseProgress.compare([
        0.8,
        0.8,
        0.8,
        0.81,
        0.8,
        0.8,
      ], higherIsBetter: true)!.improved,
      isFalse,
    );
    expect(
      ExerciseProgress.compare([
        0.9,
        0.9,
        0.9,
        0.6,
        0.6,
        0.6,
      ], higherIsBetter: true)!.improved,
      isFalse,
    );
  });

  test('weekly goal counts distinct days from Monday', () {
    TaskSession on(DateTime d) => TaskSession(
      taskId: 't',
      domain: CognitiveDomain.attention,
      startedAt: d,
      trials: const [],
    );
    // Thursday 24 December 2026; the week started Monday 21 December.
    final now = DateTime(2026, 12, 24, 20);
    final progress = ProgressStore(
      initial: [
        on(DateTime(2026, 12, 20, 9)), // Sunday, previous week
        on(DateTime(2026, 12, 21, 9)),
        on(DateTime(2026, 12, 21, 18)), // same day, counted once
        on(DateTime(2026, 12, 23, 9)),
      ],
    );
    expect(progress.daysPlayedThisWeek(now: now), 2);
    expect(progress.daysPlayedLastWeek(now: now), 1);
  });
}

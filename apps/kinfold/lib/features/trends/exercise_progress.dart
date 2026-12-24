import 'package:cognikit/cognikit.dart' show median;

/// A person's early results on one exercise compared with their recent ones.
///
/// This describes improvement *at the exercise* only. It must never be
/// presented as a measure of brain health or used to raise an alarm.
class ExerciseProgress {
  const ExerciseProgress({
    required this.first,
    required this.recent,
    required this.improved,
  });

  /// Typical result in the first few sessions.
  final double first;

  /// Typical result in the latest few sessions.
  final double recent;

  /// True when recent results are clearly better than early ones.
  final bool improved;

  /// Sessions needed before a comparison is shown.
  static int sessionsNeeded({int window = 3}) => window * 2;

  /// Compares the median of the first [window] scores with the median of the
  /// last [window]. Returns null until there are enough sessions.
  static ExerciseProgress? compare(
    List<double> scores, {
    required bool higherIsBetter,
    int window = 3,
  }) {
    if (scores.length < sessionsNeeded(window: window)) return null;
    final first = median(scores.take(window));
    final recent = median(scores.skip(scores.length - window));
    // Ignore changes under 2%, which are just everyday variation.
    final tolerance = first.abs() * 0.02;
    final improved = higherIsBetter
        ? recent > first + tolerance
        : recent < first - tolerance;
    return ExerciseProgress(first: first, recent: recent, improved: improved);
  }
}

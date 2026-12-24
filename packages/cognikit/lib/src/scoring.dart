import 'dart:math' as math;

import 'models.dart';

/// Median of [values]. Throws [ArgumentError] when empty.
double median(Iterable<num> values) {
  final sorted = values.map((v) => v.toDouble()).toList()..sort();
  if (sorted.isEmpty) throw ArgumentError('median of an empty list');
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// Arithmetic mean of [values]. Throws [ArgumentError] when empty.
double mean(Iterable<num> values) {
  if (values.isEmpty) throw ArgumentError('mean of an empty list');
  return values.fold<double>(0, (sum, v) => sum + v) / values.length;
}

/// Sample standard deviation (n - 1). Returns 0 for fewer than two values.
double sampleStandardDeviation(Iterable<num> values) {
  if (values.length < 2) return 0;
  final m = mean(values);
  final sumSquares = values.fold<double>(
    0,
    (sum, v) => sum + math.pow(v - m, 2),
  );
  return math.sqrt(sumSquares / (values.length - 1));
}

/// Reaction times, in milliseconds, of the correct trials that have one.
List<double> correctReactionTimesMs(
  Iterable<Trial> trials, {
  String? condition,
}) => [
  for (final t in trials)
    if (t.correct &&
        t.reactionTime != null &&
        (condition == null || t.condition == condition))
      t.reactionTime!.inMicroseconds / 1000,
];

/// Median reaction time of correct trials in milliseconds, or null if none.
///
/// The median is used rather than the mean because reaction times are skewed
/// by the occasional slow, distracted response.
double? medianReactionTimeMs(TaskSession session, {String? condition}) {
  final rts = correctReactionTimesMs(session.trials, condition: condition);
  return rts.isEmpty ? null : median(rts);
}

/// Inverse efficiency score: median correct RT divided by accuracy.
///
/// Combines speed and accuracy into one number, so someone cannot look better
/// by rushing and making mistakes. Lower is better. Null when no trial was
/// answered correctly.
double? inverseEfficiencyMs(TaskSession session) {
  final rt = medianReactionTimeMs(session);
  if (rt == null || session.accuracy == 0) return null;
  return rt / session.accuracy;
}

/// The Stroop interference effect: how much slower someone is when the word
/// and ink colour disagree. Lower means better inhibitory control.
double? stroopInterferenceMs(TaskSession session) {
  final incongruent = medianReactionTimeMs(session, condition: 'incongruent');
  final congruent = medianReactionTimeMs(session, condition: 'congruent');
  if (incongruent == null || congruent == null) return null;
  return incongruent - congruent;
}

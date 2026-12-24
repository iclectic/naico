import 'dart:math' as math;

import 'scoring.dart';

/// Direction of someone's recent performance against their own baseline.
enum TrendStatus { insufficientData, steady, improving, declining }

/// Result of [TrendAnalyzer.analyze].
class TrendReport {
  const TrendReport({
    required this.status,
    required this.sessionsAvailable,
    required this.sessionsNeeded,
    this.baselineMean,
    this.recentMean,
    this.effectSize,
  });

  final TrendStatus status;
  final int sessionsAvailable;
  final int sessionsNeeded;
  final double? baselineMean;
  final double? recentMean;

  /// How far the recent average sits from the baseline, in baseline standard
  /// deviations, signed so that positive always means "better".
  final double? effectSize;
}

/// Compares someone's recent scores with their own early baseline.
///
/// Comparing a person with themselves, not with population norms, makes the
/// signal far less sensitive to age, education and familiarity with phones.
///
/// This describes practice data only. It is not a diagnosis or a health
/// measure, and should not be presented as one.
class TrendAnalyzer {
  const TrendAnalyzer({
    this.baselineSize = 10,
    this.recentSize = 5,
    this.threshold = 1.0,
    this.minSpread = 0,
  }) : assert(baselineSize >= 2),
       assert(recentSize >= 1),
       assert(threshold > 0),
       assert(minSpread >= 0);

  /// Number of earliest sessions that form the personal baseline. Early
  /// sessions include a practice effect, so keep this generous.
  final int baselineSize;

  /// Number of latest sessions compared against the baseline.
  final int recentSize;

  /// Effect size (in baseline standard deviations) needed to call a change.
  final double threshold;

  /// Smallest spread, in score units, used to scale changes.
  ///
  /// Guards against ceiling effects: when every baseline session scored the
  /// same (say 100% accuracy) the baseline spread is near zero, and a single
  /// missed answer would otherwise look like a large change. For scores
  /// between 0 and 1, about 0.1 is a reasonable choice; for reaction times in
  /// milliseconds, a few tens. Defaults to 0 (no absolute floor).
  final double minSpread;

  int get sessionsNeeded => baselineSize + recentSize;

  /// Analyses [scores], ordered oldest first.
  TrendReport analyze(List<double> scores, {bool higherIsBetter = true}) {
    if (scores.length < sessionsNeeded) {
      return TrendReport(
        status: TrendStatus.insufficientData,
        sessionsAvailable: scores.length,
        sessionsNeeded: sessionsNeeded,
      );
    }

    final baseline = scores.take(baselineSize).toList();
    final recent = scores.skip(scores.length - recentSize).toList();
    final baselineMean = mean(baseline);
    final recentMean = mean(recent);

    // Floor the spread so a perfectly consistent baseline does not turn a
    // trivial change into a huge effect.
    final spread = [
      sampleStandardDeviation(baseline),
      baselineMean.abs() * 0.02,
      minSpread,
      1e-9,
    ].reduce(math.max);
    var effect = (recentMean - baselineMean) / spread;
    if (!higherIsBetter) effect = -effect;

    final status = effect >= threshold
        ? TrendStatus.improving
        : effect <= -threshold
        ? TrendStatus.declining
        : TrendStatus.steady;

    return TrendReport(
      status: status,
      sessionsAvailable: scores.length,
      sessionsNeeded: sessionsNeeded,
      baselineMean: baselineMean,
      recentMean: recentMean,
      effectSize: effect,
    );
  }
}

import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';

Trial _hit(int ms, {String? condition}) => Trial(
  correct: true,
  reactionTime: Duration(milliseconds: ms),
  condition: condition,
);

void main() {
  group('scoring', () {
    test('median handles odd and even lengths', () {
      expect(median([3, 1, 2]), 2);
      expect(median([4, 1, 3, 2]), 2.5);
      expect(() => median(<num>[]), throwsArgumentError);
    });

    test('sample standard deviation', () {
      expect(
        sampleStandardDeviation([2, 4, 4, 4, 5, 5, 7, 9]),
        closeTo(2.138, 0.001),
      );
      expect(sampleStandardDeviation([5]), 0);
    });

    test('median RT ignores errors and misses', () {
      final session = TaskSession(
        taskId: 't',
        domain: CognitiveDomain.processingSpeed,
        startedAt: DateTime(2026),
        trials: [
          _hit(300),
          _hit(500),
          const Trial(
            correct: false,
            reactionTime: Duration(milliseconds: 100),
          ),
          const Trial(correct: false),
        ],
      );
      expect(medianReactionTimeMs(session), 400);
      expect(session.accuracy, 0.5);
      expect(inverseEfficiencyMs(session), 800);
    });

    test('Stroop interference is incongruent minus congruent RT', () {
      final session = TaskSession(
        taskId: 'stroop',
        domain: CognitiveDomain.executiveFunction,
        startedAt: DateTime(2026),
        trials: [
          _hit(600, condition: 'congruent'),
          _hit(800, condition: 'incongruent'),
        ],
      );
      expect(stroopInterferenceMs(session), 200);
    });
  });

  group('TrendAnalyzer', () {
    const analyzer = TrendAnalyzer(baselineSize: 5, recentSize: 3);
    final baseline = <double>[100, 102, 98, 101, 99];

    test('needs enough sessions', () {
      final report = analyzer.analyze(baseline);
      expect(report.status, TrendStatus.insufficientData);
      expect(report.sessionsAvailable, 5);
      expect(report.sessionsNeeded, 8);
    });

    test('steady when recent matches baseline', () {
      expect(
        analyzer.analyze(<double>[...baseline, 100, 101, 99]).status,
        TrendStatus.steady,
      );
    });

    test('direction respects higherIsBetter', () {
      final lower = <double>[...baseline, 90, 91, 89];
      expect(analyzer.analyze(lower).status, TrendStatus.declining);
      // For reaction times lower is better, so the same drop is improvement.
      expect(
        analyzer.analyze(lower, higherIsBetter: false).status,
        TrendStatus.improving,
      );
    });

    test('constant baseline does not explode on tiny changes', () {
      final report = analyzer.analyze(<double>[
        50,
        50,
        50,
        50,
        50,
        50.1,
        50.1,
        50.1,
      ]);
      expect(report.status, TrendStatus.steady);
    });

    test('minSpread stops one miss after a perfect baseline reading as a '
        'decline', () {
      // Perfect accuracy throughout the baseline, then one missed answer
      // out of four in a single recent session.
      final scores = [for (var i = 0; i < 7; i++) 1.0, 0.75];
      expect(analyzer.analyze(scores).status, TrendStatus.declining);

      const floored = TrendAnalyzer(
        baselineSize: 5,
        recentSize: 3,
        minSpread: 0.1,
      );
      final report = floored.analyze(scores);
      expect(report.status, TrendStatus.steady);
      expect(report.effectSize, closeTo(-0.83, 0.01));
      // A sustained drop is still reported.
      expect(
        floored.analyze([1, 1, 1, 1, 1, 0.75, 0.75, 0.75]).status,
        TrendStatus.declining,
      );
    });
  });

  group('sequences', () {
    test('n-back targets appear only where generated', () {
      for (var seed = 0; seed < 50; seed++) {
        final seq = NBackSequence.generate(
          n: 2,
          length: 40,
          random: Random(seed),
          targetRate: 0.3,
        );
        expect(seq, hasLength(40));
        expect(seq.every((i) => i >= 0 && i < 8), isTrue);
      }
      final seq = NBackSequence.generate(
        n: 1,
        length: 2000,
        random: Random(1),
        targetRate: 0.3,
      );
      final targets = [
        for (var i = 0; i < seq.length; i++) NBackSequence.isTarget(seq, i, 1),
      ].where((t) => t).length;
      expect(targets / (seq.length - 1), closeTo(0.3, 0.04));
    });

    test('Stroop congruence follows the rate', () {
      final stimuli = StroopSequence.generate(
        count: 2000,
        random: Random(2),
        congruentRate: 0.25,
      );
      final congruent = stimuli.where((s) => s.congruent).length;
      expect(congruent / stimuli.length, closeTo(0.25, 0.04));
    });
  });

  test('TaskSession JSON round trip', () {
    final session = TaskSession(
      taskId: 'n_back',
      domain: CognitiveDomain.workingMemory,
      startedAt: DateTime.utc(2026, 12, 24, 10),
      trials: [
        _hit(412, condition: 'target'),
        const Trial(correct: false),
      ],
    );
    final copy = TaskSession.fromJson(session.toJson());
    expect(copy.taskId, 'n_back');
    expect(copy.domain, CognitiveDomain.workingMemory);
    expect(copy.startedAt, session.startedAt);
    expect(copy.trials.first.reactionTime, const Duration(milliseconds: 412));
    expect(copy.trials.last.reactionTime, isNull);
    expect(copy.accuracy, 0.5);
  });
}

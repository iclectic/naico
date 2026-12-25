import 'dart:math';
import 'dart:ui' show Color;

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';

Trial _hit(int ms, {String? condition}) => Trial(
  correct: true,
  reactionTime: Duration(milliseconds: ms),
  condition: condition,
);

TaskSession _session(List<Trial> trials) => TaskSession(
  taskId: 't',
  domain: CognitiveDomain.attention,
  startedAt: DateTime(2026),
  trials: trials,
);

void main() {
  group('scoring edge cases', () {
    test('mean and median of single values and errors on empty input', () {
      expect(mean([4]), 4);
      expect(mean([1, 2, 3, 4]), 2.5);
      expect(() => mean(<num>[]), throwsArgumentError);
      expect(median([7]), 7);
      expect(median([1.5, 2.5]), 2);
    });

    test('median does not reorder the caller list', () {
      final values = [3, 1, 2];
      median(values);
      expect(values, [3, 1, 2]);
    });

    test('sample standard deviation of two values and of constants', () {
      expect(sampleStandardDeviation([1, 3]), closeTo(sqrt(2), 1e-12));
      expect(sampleStandardDeviation([5, 5, 5]), 0);
      expect(sampleStandardDeviation(<num>[]), 0);
    });

    test('correctReactionTimesMs filters by condition and keeps '
        'sub-millisecond precision', () {
      final trials = [
        const Trial(
          correct: true,
          reactionTime: Duration(microseconds: 412500),
          condition: 'a',
        ),
        _hit(300, condition: 'b'),
        const Trial(correct: true, condition: 'a'), // correct but no RT
      ];
      expect(correctReactionTimesMs(trials), [412.5, 300]);
      expect(correctReactionTimesMs(trials, condition: 'a'), [412.5]);
      expect(correctReactionTimesMs(trials, condition: 'zzz'), isEmpty);
    });

    test('empty session scores', () {
      final s = _session(const []);
      expect(s.accuracy, 0);
      expect(s.correctCount, 0);
      expect(medianReactionTimeMs(s), isNull);
      expect(inverseEfficiencyMs(s), isNull);
      expect(stroopInterferenceMs(s), isNull);
    });

    test('inverse efficiency is null when nothing was answered correctly', () {
      final s = _session(const [
        Trial(correct: false, reactionTime: Duration(milliseconds: 200)),
        Trial(correct: false),
      ]);
      expect(inverseEfficiencyMs(s), isNull);
    });

    test('inverse efficiency equals median RT at full accuracy', () {
      expect(inverseEfficiencyMs(_session([_hit(400), _hit(600)])), 500);
    });

    test('Stroop interference needs both conditions', () {
      expect(
        stroopInterferenceMs(_session([_hit(500, condition: 'congruent')])),
        isNull,
      );
      expect(
        stroopInterferenceMs(_session([_hit(500, condition: 'incongruent')])),
        isNull,
      );
      // Can be negative when incongruent trials happen to be faster.
      expect(
        stroopInterferenceMs(
          _session([
            _hit(700, condition: 'congruent'),
            _hit(600, condition: 'incongruent'),
          ]),
        ),
        -100,
      );
    });

    test('TaskSession trials cannot be modified', () {
      final source = [_hit(100)];
      final s = _session(source);
      source.add(_hit(200));
      expect(s.trials, hasLength(1));
      expect(() => s.trials.add(_hit(1)), throwsUnsupportedError);
    });
  });

  group('TrendAnalyzer edge cases', () {
    const analyzer = TrendAnalyzer(baselineSize: 4, recentSize: 2);

    test('reports counts for empty input', () {
      final r = analyzer.analyze(const []);
      expect(r.status, TrendStatus.insufficientData);
      expect(r.sessionsAvailable, 0);
      expect(r.sessionsNeeded, 6);
      expect(r.baselineMean, isNull);
      expect(r.recentMean, isNull);
      expect(r.effectSize, isNull);
    });

    test('exactly sessionsNeeded scores is enough', () {
      final r = analyzer.analyze([10, 12, 10, 12, 11, 11]);
      expect(r.status, TrendStatus.steady);
      expect(r.baselineMean, 11);
      expect(r.recentMean, 11);
      expect(r.effectSize, 0);
    });

    test('uses the first scores as baseline and the last as recent, '
        'ignoring the middle', () {
      final r = analyzer.analyze([
        10, 12, 10, 12, // baseline, mean 11
        1000, -1000, 500, // middle: ignored
        11, 11, // recent
      ]);
      expect(r.baselineMean, 11);
      expect(r.recentMean, 11);
      expect(r.status, TrendStatus.steady);
      expect(r.sessionsAvailable, 9);
    });

    test('effect size is in baseline standard deviations and signed so '
        'positive means better', () {
      // Baseline 10,12,10,12: mean 11, sample SD ~1.1547.
      final sd = sampleStandardDeviation([10, 12, 10, 12]);
      final up = analyzer.analyze([10, 12, 10, 12, 13, 13]);
      expect(up.effectSize, closeTo(2 / sd, 1e-9));
      expect(up.status, TrendStatus.improving);
      final upButLowerIsBetter = analyzer.analyze([
        10,
        12,
        10,
        12,
        13,
        13,
      ], higherIsBetter: false);
      expect(upButLowerIsBetter.effectSize, closeTo(-2 / sd, 1e-9));
      expect(upButLowerIsBetter.status, TrendStatus.declining);
    });

    test('an effect exactly at the threshold counts as a change', () {
      // Baseline 0,2,0,2: mean 1, SD = 2/sqrt(3).
      final sd = sampleStandardDeviation([0, 2, 0, 2]);
      final at = TrendAnalyzer(baselineSize: 4, recentSize: 1, threshold: 1);
      expect(at.analyze([0, 2, 0, 2, 1 + sd]).status, TrendStatus.improving);
      expect(at.analyze([0, 2, 0, 2, 1 - sd]).status, TrendStatus.declining);
      expect(
        at.analyze([0, 2, 0, 2, 1 + sd * 0.99]).status,
        TrendStatus.steady,
      );
    });

    test('a larger threshold needs a larger change', () {
      const strict = TrendAnalyzer(
        baselineSize: 4,
        recentSize: 2,
        threshold: 3,
      );
      expect(
        strict.analyze([10, 12, 10, 12, 13, 13]).status,
        TrendStatus.steady,
      );
    });

    test('works with negative scores', () {
      final r = analyzer.analyze([-10, -12, -10, -12, -20, -20]);
      expect(r.baselineMean, -11);
      expect(r.status, TrendStatus.declining);
    });

    test('rejects invalid configuration in debug builds', () {
      expect(() => TrendAnalyzer(baselineSize: 1), throwsAssertionError);
      expect(() => TrendAnalyzer(recentSize: 0), throwsAssertionError);
      expect(() => TrendAnalyzer(threshold: 0), throwsAssertionError);
    });

    test('one wrong answer after a perfect-accuracy baseline is not flagged '
        'as declining', () {
      // Accuracy scores (0..1). A perfect baseline has SD 0, so without
      // an absolute floor one wrong answer reads as a large change.
      // minSpread gives proportions a sensible floor.
      const analyzer = TrendAnalyzer(minSpread: 0.1);
      final scores = [for (var i = 0; i < 14; i++) 1.0, 0.8];
      expect(analyzer.analyze(scores).status, isNot(TrendStatus.declining));
    });
  });

  group('sequence argument errors and limits', () {
    test('NBackSequence rejects bad n and alphabet size', () {
      expect(
        () => NBackSequence.generate(n: 0, length: 5, random: Random(1)),
        throwsArgumentError,
      );
      expect(
        () => NBackSequence.generate(
          n: 1,
          length: 5,
          random: Random(1),
          alphabetSize: 1,
        ),
        throwsArgumentError,
      );
    });

    test('NBackSequence with length 0 is empty', () {
      expect(
        NBackSequence.generate(n: 1, length: 0, random: Random(1)),
        isEmpty,
      );
    });

    test('targetRate 0 gives no targets and 1 gives only targets', () {
      final none = NBackSequence.generate(
        n: 2,
        length: 200,
        random: Random(5),
        targetRate: 0,
      );
      final all = NBackSequence.generate(
        n: 2,
        length: 200,
        random: Random(5),
        targetRate: 1,
      );
      for (var i = 0; i < 200; i++) {
        expect(NBackSequence.isTarget(none, i, 2), isFalse);
        expect(NBackSequence.isTarget(all, i, 2), i >= 2);
      }
    });

    test('a two-letter alphabet still avoids unintended targets', () {
      final seq = NBackSequence.generate(
        n: 1,
        length: 100,
        random: Random(9),
        targetRate: 0,
        alphabetSize: 2,
      );
      expect(seq.every((i) => i == 0 || i == 1), isTrue);
      for (var i = 1; i < seq.length; i++) {
        expect(seq[i], isNot(seq[i - 1]));
      }
    });

    test('isTarget is false before index n', () {
      expect(NBackSequence.isTarget([1, 1, 1], 0, 1), isFalse);
      expect(NBackSequence.isTarget([1, 1, 1], 1, 2), isFalse);
      expect(NBackSequence.isTarget([1, 1, 1], 2, 2), isTrue);
    });

    test('generation is deterministic for a seed', () {
      expect(
        NBackSequence.generate(n: 2, length: 30, random: Random(11)),
        NBackSequence.generate(n: 2, length: 30, random: Random(11)),
      );
      List<String> stroop() => [
        for (final s in StroopSequence.generate(count: 30, random: Random(11)))
          '${s.word.name}/${s.ink.name}',
      ];
      expect(stroop(), stroop());
    });

    test('StroopSequence needs at least two colours', () {
      expect(
        () => StroopSequence.generate(
          count: 3,
          random: Random(1),
          palette: const [StroopColor('RED', Color(0xFFFF0000))],
        ),
        throwsArgumentError,
      );
    });

    test('Stroop congruentRate 0 and 1, colours always from the palette', () {
      const palette = [
        StroopColor('A', Color(0xFF000001)),
        StroopColor('B', Color(0xFF000002)),
      ];
      final never = StroopSequence.generate(
        count: 100,
        random: Random(3),
        congruentRate: 0,
        palette: palette,
      );
      final always = StroopSequence.generate(
        count: 100,
        random: Random(3),
        congruentRate: 1,
        palette: palette,
      );
      expect(never.any((s) => s.congruent), isFalse);
      expect(always.every((s) => s.congruent), isTrue);
      for (final s in [...never, ...always]) {
        expect(palette, contains(s.ink));
        expect(palette, contains(s.word));
      }
    });
  });

  group('malformed JSON', () {
    test('Trial accepts an integer rtMs and a missing condition', () {
      final t = Trial.fromJson({'correct': true, 'rtMs': 350});
      expect(t.reactionTime, const Duration(milliseconds: 350));
      expect(t.condition, isNull);
    });

    test('Trial round trip keeps microseconds', () {
      const t = Trial(
        correct: false,
        reactionTime: Duration(microseconds: 1234567),
        condition: 'target',
      );
      final copy = Trial.fromJson(t.toJson());
      expect(copy.reactionTime, t.reactionTime);
      expect(copy.correct, isFalse);
      expect(copy.condition, 'target');
    });

    test('Trial keeps the answer when the time is impossible', () {
      // jsonDecode reads 1e400 as infinity.
      for (final rt in [double.infinity, double.nan, -5, 1e300]) {
        final t = Trial.fromJson({'correct': true, 'rtMs': rt});
        expect(t.correct, isTrue, reason: '$rt');
        expect(t.reactionTime, isNull, reason: '$rt');
      }
      expect(
        Trial.fromJson({'correct': true, 'rtMs': 0}).reactionTime,
        Duration.zero,
      );
    });

    test('Trial rejects missing or wrongly typed fields', () {
      expect(() => Trial.fromJson({}), throwsA(isA<TypeError>()));
      expect(
        () => Trial.fromJson({'correct': 'yes'}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => Trial.fromJson({'correct': true, 'rtMs': '12'}),
        throwsA(isA<TypeError>()),
      );
    });

    Map<String, Object?> valid() => {
      'taskId': 'stroop',
      'domain': 'executiveFunction',
      'startedAt': '2026-12-24T10:00:00.000',
      'trials': <Object?>[],
    };

    test('TaskSession parses a valid minimal map', () {
      final s = TaskSession.fromJson(valid());
      expect(s.trials, isEmpty);
      expect(s.startedAt, DateTime(2026, 12, 24, 10));
    });

    test('TaskSession tolerates unknown domains, rejects bad dates and '
        'trials', () {
      // An unknown domain (for example from a newer app version) must not
      // lose the session; the task id identifies it.
      expect(
        TaskSession.fromJson({...valid(), 'domain': 'telepathy'}).taskId,
        valid()['taskId'],
      );
      expect(
        () => TaskSession.fromJson({...valid(), 'startedAt': 'yesterday'}),
        throwsFormatException,
      );
      expect(
        () => TaskSession.fromJson({...valid(), 'trials': null}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => TaskSession.fromJson({
          ...valid(),
          'trials': [null],
        }),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => TaskSession.fromJson({...valid()}..remove('taskId')),
        throwsA(isA<TypeError>()),
      );
    });
  });
}

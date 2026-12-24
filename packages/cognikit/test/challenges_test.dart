import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget task) => MaterialApp(home: Scaffold(body: task));

/// Amounts of money in [text], in pence, in order.
List<int> _money(String text) => [
  for (final m in RegExp(r'£(\d+)(?:\.(\d\d))?|(\d+)p\b').allMatches(text))
    m.group(3) != null
        ? int.parse(m.group(3)!)
        : int.parse(m.group(1)!) * 100 + int.parse(m.group(2) ?? '0'),
];

/// A clock time in minutes after midnight.
int _clock(String text) {
  final m = RegExp(r'(\d{1,2}):(\d\d)(am|pm)?').firstMatch(text)!;
  var h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (m.group(3) == 'am' && h == 12) h = 0;
  if (m.group(3) == 'pm' && h != 12) h += 12;
  return h * 60 + min;
}

int _duration(String text) {
  final h = RegExp(r'(\d+) hours?').firstMatch(text);
  final m = RegExp(r'(\d+) minutes?').firstMatch(text);
  return (h == null ? 0 : int.parse(h.group(1)!) * 60) +
      (m == null ? 0 : int.parse(m.group(1)!));
}

const _words = [
  'zero',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
];

/// Works out a maths question's answer from its prompt alone.
String _solveMaths(ChallengeQuestion q) {
  switch (q.kind) {
    case 'change':
      final amounts = _money(q.prompt);
      final note = amounts.last;
      final cost = amounts
          .sublist(0, amounts.length - 1)
          .fold(0, (a, b) => a + b);
      return formatMoney(note - cost);
    case 'total':
      return formatMoney(_money(q.prompt).fold(0, (a, b) => a + b));
    case 'split':
      final bill = _money(q.prompt).single;
      final word = RegExp(r'The (\w+) of you').firstMatch(q.prompt)!.group(1)!;
      final people = _words.indexOf(word);
      expect(bill % people, 0, reason: q.prompt);
      return formatMoney(bill ~/ people);
    case 'time':
      final start = _clock(q.prompt);
      final length = _duration(
        q.prompt.substring(q.prompt.indexOf(RegExp('takes|lasts'))),
      );
      return formatClock(start + length, twelveHour: q.level == 3);
  }
  throw StateError(q.kind);
}

void _expectWellFormed(ChallengeQuestion q) {
  expect(q.options, hasLength(4), reason: q.prompt);
  expect(q.options.toSet(), hasLength(4), reason: 'distinct: ${q.options}');
  expect(q.options.where((o) => o == q.answer), hasLength(1));
  // Only the first letter may change for use mid-sentence.
  expect(q.answerInSentence.toLowerCase(), q.answer.toLowerCase());
  expect(q.answerInSentence.substring(1), q.answer.substring(1));
}

/// The same restricted words the app's claims check uses.
final _restricted = RegExp(
  r'dementia|alzheimer|memory loss|prevent|delay|fight|combat|'
  r'protect|treat|detect|screen(s|ing)? for|predict|\brisk|brain age|'
  r'diagnos|declin|intelligen|\bIQ\b|cure',
  caseSensitive: false,
);

void _expectPlainWording(ChallengeQuestion q) {
  final text = [q.prompt, ...q.options, ?q.explanation].join(' ');
  expect(_restricted.hasMatch(text), isFalse, reason: text);
}

void main() {
  group('formatting', () {
    test('money', () {
      expect(formatMoney(85), '85p');
      expect(formatMoney(100), '£1.00');
      expect(formatMoney(1205), '£12.05');
    });

    test('clock and duration', () {
      expect(formatClock(9 * 60 + 5), '09:05');
      expect(formatClock(14 * 60 + 30), '14:30');
      expect(formatClock(12 * 60 + 10, twelveHour: true), '12:10pm');
      expect(formatClock(9 * 60 + 5, twelveHour: true), '9:05am');
      expect(formatClock(24 * 60 + 15), '00:15');
      expect(formatDuration(35), '35 minutes');
      expect(formatDuration(110), '1 hour 50 minutes');
      expect(formatDuration(120), '2 hours');
    });
  });

  group('EverydayMathsGenerator', () {
    test('every question has one right answer, worked out independently', () {
      final g = EverydayMathsGenerator(random: Random(1));
      for (var level = 1; level <= 3; level++) {
        for (var i = 0; i < 200; i++) {
          final q = g.next(level);
          _expectWellFormed(q);
          _expectPlainWording(q);
          expect(q.level, level);
          expect(_solveMaths(q), q.answer, reason: q.prompt);
        }
      }
    });

    test('distractors are near misses', () {
      final g = EverydayMathsGenerator(random: Random(2));
      for (var i = 0; i < 200; i++) {
        final q = g.change(2);
        final answer = _money(q.answer).single;
        for (final o in q.options) {
          expect((_money(o).single - answer).abs(), lessThanOrEqualTo(100));
        }
        final t = g.time(2);
        final end = _clock(t.answer);
        for (final o in t.options) {
          expect((_clock(o) - end).abs(), lessThanOrEqualTo(60));
        }
      }
    });

    test('levels differ: round amounts at 1, four items at 3', () {
      final g = EverydayMathsGenerator(random: Random(3));
      for (var i = 0; i < 50; i++) {
        for (final p in _money(g.total(1).prompt)) {
          expect(p % 50, 0);
        }
        expect(_money(g.total(3).prompt), hasLength(4));
        expect(g.time(3).answer, matches(RegExp(r'(am|pm)$')));
        expect(g.time(1).answer, isNot(contains('m')));
      }
    });

    test('kind and every level are covered', () {
      final g = EverydayMathsGenerator(random: Random(4));
      final kinds = {for (var i = 0; i < 100; i++) g.next(2).kind};
      expect(kinds, EverydayMathsGenerator.kinds.toSet());
    });
  });

  group('PatternsGenerator', () {
    int nextNumber(List<int> t, String rule) => switch (rule) {
      'numbers_add' || 'numbers_subtract' => t.last + (t[1] - t[0]),
      'numbers_double' => t.last * 2,
      'numbers_growing_steps' => t.last + (t[4] - t[3]) + 1,
      'numbers_alternating' => t[4] + (t[4] - t[2]),
      'numbers_sum_of_two' => t[4] + t[5],
      _ => throw StateError(rule),
    };

    test('number sequences have one right answer', () {
      final g = PatternsGenerator(random: Random(5));
      final rules = <String>{};
      for (var level = 1; level <= 3; level++) {
        for (var i = 0; i < 200; i++) {
          final q = g.numbers(level);
          _expectWellFormed(q);
          _expectPlainWording(q);
          rules.add(q.kind);
          final terms = [
            for (final s in q.prompt.split('\n').first.split(', '))
              if (s != '?') int.parse(s),
          ];
          expect('${nextNumber(terms, q.kind)}', q.answer, reason: q.prompt);
          for (final o in q.options) {
            expect(int.parse(o), greaterThanOrEqualTo(0));
          }
        }
      }
      expect(rules, hasLength(6));
    });

    test('picture sequences have one right picture and labels', () {
      final g = PatternsGenerator(random: Random(6));
      for (var level = 1; level <= 3; level++) {
        for (var i = 0; i < 200; i++) {
          final q = g.shapes(level);
          _expectWellFormed(q);
          final figures = q.optionFigures!;
          expect(figures.toSet(), hasLength(4));
          expect(q.sequence, hasLength(5));
          final answer = figures[q.correctIndex];
          // Every rule repeats with a period of 1 to 4 within six pictures,
          // so the answer continues the period that fits the five shown.
          final seq = q.sequence!;
          final period = [1, 2, 3, 4].firstWhere(
            (p) =>
                [for (var j = p; j < 5; j++) seq[j] == seq[j - p]]
                    .every((x) => x),
            orElse: () => 0,
          );
          if (period > 0) {
            expect(answer, seq[5 - period], reason: q.kind);
          }
          // Distractors differ from the answer and are plausible: same
          // kind of thing, one detail changed.
          for (final f in figures) {
            if (f == answer) continue;
            final diffs = [
              f.kind != answer.kind,
              f.colour != answer.colour,
              f.size != answer.size,
              f.kind == ShapeKind.arrow && f.turns % 4 != answer.turns % 4,
            ].where((d) => d).length;
            expect(diffs, inInclusiveRange(1, 3));
          }
          for (var j = 0; j < 4; j++) {
            expect(q.options[j].toLowerCase(), figures[j].label);
          }
          // Mid-sentence, the answer starts in lower case.
          expect(q.answerInSentence, answer.label);
        }
      }
    });
  });

  group('WordList', () {
    test('has no restricted words', () {
      expect(WordList.allWords.where(_restricted.hasMatch), isEmpty);
    });

    test('ways to travel are clear everyday ones', () {
      expect(WordList.categories['way to travel'], isNot(contains('lorry')));
      for (final entry in WordList.looseFits.entries) {
        expect(WordList.categories, contains(entry.key));
        for (final w in entry.value) {
          expect(WordList.allWords, contains(w));
          expect(WordList.categoryOf(w), isNot(entry.key));
        }
      }
    });

    test('has no duplicate words', () {
      final all = WordList.allWords.toList();
      expect(all.toSet(), hasLength(all.length));
    });

    test('words are lower case letters and categories are mixable', () {
      for (final w in WordList.allWords) {
        expect(w, matches(RegExp(r'^[a-z]+$')));
      }
      for (final (a, b) in WordList.related) {
        expect(WordList.categories, contains(a));
        expect(WordList.categories, contains(b));
        expect(WordList.canMix(a, b), isTrue);
      }
    });
  });

  group('WordsGenerator', () {
    test('odd one out has exactly one word from another category', () {
      final g = WordsGenerator(random: Random(7));
      for (var level = 1; level <= 3; level++) {
        for (var i = 0; i < 200; i++) {
          final q = g.oddOneOut(level);
          _expectWellFormed(q);
          _expectPlainWording(q);
          final cats = [for (final o in q.options) WordList.categoryOf(o)!];
          final odd = WordList.categoryOf(q.answer)!;
          expect(cats.where((c) => c == odd), hasLength(1));
          final main = cats.firstWhere((c) => c != odd);
          expect(cats.where((c) => c == main), hasLength(3));
          expect(WordList.canMix(main, odd), isTrue);
          if (level > 1) expect(WordList.isRelated(main, odd), isTrue);
          if (level == 1) expect(WordList.isRelated(main, odd), isFalse);
        }
      }
    });

    test('clue questions have exactly one word fitting both clues', () {
      final g = WordsGenerator(random: Random(8));
      for (var level = 1; level <= 3; level++) {
        for (var i = 0; i < 200; i++) {
          final q = g.clue(level);
          _expectWellFormed(q);
          _expectPlainWording(q);
          final category = WordList.categoryOf(q.answer)!;
          bool fits(String w) {
            if (WordList.categoryOf(w) != category) return false;
            return level == 3
                ? w.length == q.answer.length
                : w[0] == q.answer[0];
          }

          expect(q.options.where(fits), [q.answer], reason: q.prompt);
          // No wrong option from another category could fairly be said to
          // be in this one.
          for (final o in q.options) {
            if (WordList.categoryOf(o) == category) continue;
            expect(WordList.couldFit(o, category), isFalse, reason: q.prompt);
          }
          // Numbers are written as words.
          expect(q.prompt, isNot(matches(RegExp(r'\d'))));
        }
      }
    });

    test('sport clues never offer a horse or a hammer as wrong options', () {
      final g = WordsGenerator(random: Random(21));
      var sport = 0;
      for (var level = 1; level <= 3; level++) {
        for (var i = 0; i < 400; i++) {
          final q = g.clue(level);
          if (!q.prompt.contains('a sport')) continue;
          sport++;
          expect(q.options, isNot(contains('horse')), reason: q.prompt);
          expect(q.options, isNot(contains('hammer')), reason: q.prompt);
          expect(q.options, isNot(contains('bicycle')), reason: q.prompt);
        }
      }
      expect(sport, greaterThan(0));
    });

    test('odd one out never mixes in a word that fits both groups', () {
      final g = WordsGenerator(random: Random(22));
      for (var level = 1; level <= 3; level++) {
        for (var i = 0; i < 400; i++) {
          final q = g.oddOneOut(level);
          final odd = WordList.categoryOf(q.answer)!;
          final main = WordList.categoryOf(
            q.options.firstWhere((o) => o != q.answer),
          )!;
          expect(WordList.couldFit(q.answer, main), isFalse);
          for (final o in q.options) {
            if (o != q.answer) expect(WordList.couldFit(o, odd), isFalse);
          }
        }
      }
    });

    test('long words are counted in words, like short ones', () {
      final g = WordsGenerator(random: Random(23));
      final seen = <String>{};
      for (var i = 0; i < 2000; i++) {
        final m = RegExp(r'has (\w+) letters').firstMatch(g.clue(3).prompt);
        seen.add(m!.group(1)!);
      }
      expect(seen.where((w) => RegExp(r'\d').hasMatch(w)), isEmpty);
      expect(seen, contains('eleven'));
    });
  });

  group('ChallengeDifficulty', () {
    test('two right answers move up, a wrong answer moves down', () {
      final d = ChallengeDifficulty();
      expect(d.level, 1);
      expect(d.record(correct: true), 1);
      expect(d.record(correct: true), 2);
      expect(d.record(correct: true), 2);
      expect(d.record(correct: true), 3);
      expect(d.record(correct: true), 3);
      expect(d.record(correct: true), 3);
      expect(d.record(correct: false), 2);
      expect(d.record(correct: true), 2);
      expect(d.record(correct: false), 1);
      expect(d.record(correct: false), 1);
    });

    test('a wrong answer resets the run of right answers', () {
      final d = ChallengeDifficulty(level: 2);
      d.record(correct: true);
      d.record(correct: false);
      expect(d.level, 1);
      expect(d.record(correct: true), 1);
      expect(d.record(correct: true), 2);
    });

    test('starting level is clamped', () {
      expect(ChallengeDifficulty(level: 9).level, 3);
      expect(ChallengeDifficulty(level: 0).level, 1);
    });
  });

  group('ChallengeRotation', () {
    test('is deterministic and ignores the time of day', () {
      final a = ChallengeRotation.forDate(DateTime(2026, 12, 24, 0, 1));
      final b = ChallengeRotation.forDate(DateTime(2026, 12, 24, 23, 59));
      expect(a, b);
      expect(ChallengeRotation.forDate(DateTime(2026, 12, 24)), a);
    });

    test('any four days in a row cover all four challenges', () {
      var day = DateTime(2026, 1, 1);
      for (var i = 0; i < 800; i++) {
        final seen = {
          for (var j = 0; j < 4; j++)
            ChallengeRotation.forDate(
              DateTime(day.year, day.month, day.day + j),
            ),
        };
        expect(seen, hasLength(4), reason: '$day');
        day = DateTime(day.year, day.month, day.day + 1);
      }
    });

    test('task ids match the widgets', () {
      expect(ChallengeKind.maths.taskId, EverydayMathsChallenge.taskId);
      expect(ChallengeKind.patterns.taskId, PatternsChallenge.taskId);
      expect(ChallengeKind.words.taskId, WordsChallenge.taskId);
      expect(ChallengeKind.switching.taskId, SwitchingChallenge.taskId);
      expect(ChallengeKind.fromTaskId('challenge_words'), ChallengeKind.words);
      expect(ChallengeKind.fromTaskId('stroop'), isNull);
    });
  });

  group('switching', () {
    test('sequence never repeats a number back to back, never shows 5', () {
      final seq = SwitchingSequence.generate(count: 200, random: Random(9));
      for (var i = 0; i < seq.length; i++) {
        expect(seq[i].number, isNot(5));
        if (i > 0) expect(seq[i].number, isNot(seq[i - 1].number));
      }
      final conditions = {
        for (var i = 0; i < seq.length; i++)
          SwitchingSequence.conditionAt(seq, i),
      };
      expect(conditions, {'start', 'switch', 'repeat'});
    });

    test('correct answers follow the box rule', () {
      const odd = SwitchingStimulus(number: 3, rule: SwitchingRule.oddEven);
      const high = SwitchingStimulus(number: 3, rule: SwitchingRule.lowHigh);
      expect(odd.correctAnswer, SwitchingAnswer.left);
      expect(odd.correctLabel, 'Odd');
      expect(high.correctAnswer, SwitchingAnswer.left);
      expect(high.correctLabel, 'Lower');
      const eight = SwitchingStimulus(number: 8, rule: SwitchingRule.lowHigh);
      expect(eight.correctLabel, 'Higher');
    });

    test('switchCostMs is the median switch minus median repeat', () {
      Trial t(String c, int ms, {bool ok = true}) => Trial(
        correct: ok,
        reactionTime: Duration(milliseconds: ms),
        condition: c,
      );
      final session = TaskSession(
        taskId: SwitchingChallenge.taskId,
        domain: CognitiveDomain.executiveFunction,
        startedAt: DateTime(2026),
        trials: [
          t('start', 2000),
          t('switch', 900),
          t('switch', 1100),
          t('switch', 1000),
          t('switch', 5000, ok: false),
          t('repeat', 700),
          t('repeat', 800),
          t('repeat', 100, ok: false),
          const Trial(correct: false, condition: 'switch'),
        ],
      );
      expect(switchCostMs(session), closeTo(1000 - 750, 1e-9));

      final noRepeats = TaskSession(
        taskId: SwitchingChallenge.taskId,
        domain: CognitiveDomain.executiveFunction,
        startedAt: DateTime(2026),
        trials: [t('switch', 900)],
      );
      expect(switchCostMs(noRepeats), isNull);
    });

    testWidgets('widget records conditions, boxes and reaction times', (
      tester,
    ) async {
      TaskSession? result;
      const count = 12;
      final expected = SwitchingSequence.generate(
        count: count,
        random: Random(10),
      );
      await tester.pumpWidget(
        _host(
          SwitchingChallenge(
            trialCount: count,
            random: Random(10),
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump();
      for (var i = 0; i < count; i++) {
        final s = expected[i];
        expect(find.text('${s.number}'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 300));
        // Answer every third one the other way.
        final label = i % 3 == 2
            ? switchingAnswerLabel(
                s.rule,
                s.correctAnswer == SwitchingAnswer.left
                    ? SwitchingAnswer.right
                    : SwitchingAnswer.left,
              )
            : s.correctLabel;
        await tester.tap(find.text(label));
        await tester.pump();
        expect(
          find.textContaining(i % 3 == 2 ? 'Not this time.' : 'Right.'),
          findsOneWidget,
        );
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pump();
      }
      final session = result!;
      expect(session.taskId, 'challenge_switching');
      expect(session.trials, hasLength(count));
      for (var i = 0; i < count; i++) {
        final trial = session.trials[i];
        expect(trial.condition, SwitchingSequence.conditionAt(expected, i));
        expect(trial.correct, i % 3 != 2);
        expect(trial.reactionTime, isNotNull);
        expect(trial.data!['number'], expected[i].number);
        expect(trial.data!['box'], expected[i].inTopBox ? 'top' : 'bottom');
      }
      expect(TaskSession.fromJson(session.toJson()).trials, hasLength(count));
    });

    testWidgets('leaving the app shows the number again, marked start', (
      tester,
    ) async {
      TaskSession? result;
      final expected = SwitchingSequence.generate(count: 2, random: Random(11));
      await tester.pumpWidget(
        _host(
          SwitchingChallenge(
            trialCount: 2,
            random: Random(11),
            onComplete: (s) => result = s,
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(find.text(expected[0].correctLabel));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      expect(find.text('${expected[1].number}'), findsOneWidget);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('${expected[1].number}'), findsNothing);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('${expected[1].number}'), findsOneWidget);
      await tester.tap(find.text(expected[1].correctLabel));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      expect(result!.trials.map((t) => t.condition), ['start', 'start']);
      expect(result!.trials.every((t) => t.correct), isTrue);
    });
  });

  group('choice challenges', () {
    Future<TaskSession? Function()> run(
      WidgetTester tester,
      Widget Function(ValueChanged<TaskSession>) build,
    ) async {
      TaskSession? result;
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(build((s) => result = s)));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump();
      return () => result;
    }

    testWidgets('maths: answering records trials and calm feedback', (
      tester,
    ) async {
      final levels = <int>[];
      // The same seed gives the widget's questions to the test.
      final mirror = EverydayMathsGenerator(random: Random(12));
      final mirrorLevel = ChallengeDifficulty();
      final result = await run(
        tester,
        (done) => EverydayMathsChallenge(
          questionCount: 3,
          random: Random(12),
          onLevelChanged: levels.add,
          onComplete: done,
        ),
      );
      final answers = <bool>[true, false, true];
      for (var i = 0; i < 3; i++) {
        final q = mirror.next(mirrorLevel.level);
        expect(find.text(q.prompt), findsOneWidget);
        expect(find.text('${i + 1} of 3'), findsOneWidget);
        final pickIndex = answers[i]
            ? q.correctIndex
            : (q.correctIndex + 1) % 4;
        await tester.tap(find.text(q.options[pickIndex]));
        await tester.pump();
        mirrorLevel.record(correct: answers[i]);
        expect(
          find.text(
            answers[i] ? 'Right.' : 'Not this time. It was ${q.answer}.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('rong'), findsNothing);
        await tester.tap(find.text(i == 2 ? 'Finish' : 'Next'));
        await tester.pump();
        await tester.pump();
      }
      final session = result()!;
      expect(session.taskId, 'challenge_maths');
      expect(session.trials.map((t) => t.correct), answers);
      expect(session.trials.first.data!['level'], 1);
      expect(session.trials.every((t) => t.reactionTime != null), isTrue);
      expect(levels, [1, 1, 1]);
    });

    testWidgets('leaving the app keeps the unanswered question', (
      tester,
    ) async {
      final mirror = WordsGenerator(random: Random(13));
      final result = await run(
        tester,
        (done) => WordsChallenge(
          questionCount: 1,
          random: Random(13),
          onComplete: done,
        ),
      );
      final first = mirror.next(1);
      expect(find.text(first.prompt), findsOneWidget);

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(find.text(first.prompt), findsOneWidget);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      await tester.pump();

      // The same question, still the first of one; nothing recorded.
      expect(find.text(first.prompt), findsOneWidget);
      expect(find.text('1 of 1'), findsOneWidget);
      expect(result(), isNull);
      await tester.tap(find.text(first.answer));
      await tester.pump();
      await tester.tap(find.text('Finish'));
      await tester.pump();
      expect(result()!.trials, hasLength(1));
      expect(result()!.trials.single.correct, isTrue);
    });

    testWidgets('patterns show pictures with text labels', (tester) async {
      final result = await run(
        tester,
        (done) => PatternsChallenge(
          questionCount: 6,
          random: Random(14),
          onComplete: done,
        ),
      );
      final mirror = PatternsGenerator(random: Random(14));
      final level = ChallengeDifficulty();
      var sawPictures = false;
      for (var i = 0; i < 6; i++) {
        final q = mirror.next(level.level);
        if (q.sequence != null) {
          sawPictures = true;
          expect(find.byType(ShapeFigureIcon), findsNWidgets(5 + 4));
          expect(find.text(q.sequence!.first.label), findsWidgets);
        }
        await tester.tap(find.text(q.answer));
        await tester.pump();
        level.record(correct: true);
        await tester.tap(find.text(i == 5 ? 'Finish' : 'Next'));
        await tester.pump();
        await tester.pump();
      }
      expect(sawPictures, isTrue);
      final session = result()!;
      expect(session.accuracy, 1);
      expect(session.trials.last.data!['level'], 3);
    });
  });
}

import 'dart:math';

import 'challenge_question.dart';
import 'challenge_util.dart';

/// "What comes next?" questions with number sequences and picture
/// sequences, as four-option questions.
///
/// Number rules by level: 1, add or take away the same amount; 2, doubling
/// or steps that grow by one; 3, two sequences taking turns, or each number
/// the sum of the two before.
///
/// Picture rules by level: 1, colours taking turns or sizes growing; 2, an
/// arrow turning a quarter each time, or shapes in a repeating cycle; 3, two
/// rules at once. Every picture also has a text label.
class PatternsGenerator implements ChallengeGenerator {
  /// Creates a generator. Pass a seeded [random] for repeatable questions.
  PatternsGenerator({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  int get maxLevel => 3;

  @override
  ChallengeQuestion next(int level) {
    final l = level.clamp(1, maxLevel);
    return _random.nextBool() ? numbers(l) : shapes(l);
  }

  /// A number sequence. The question's prompt lists the numbers.
  ChallengeQuestion numbers(int level) {
    final List<int> terms;
    final int answer;
    // A tempting answer from a slightly different rule.
    final int nearRule;
    final String rule;
    switch ((level, _random.nextInt(2))) {
      case (1, 0):
        final step = between(_random, 2, 9);
        final first = between(_random, 1, 20);
        terms = [for (var i = 0; i < 5; i++) first + step * i];
        answer = first + step * 5;
        nearRule = answer + step;
        rule = 'add';
      case (1, _):
        final step = between(_random, 2, 9);
        final first = step * 6 + between(_random, 1, 20);
        terms = [for (var i = 0; i < 5; i++) first - step * i];
        answer = first - step * 5;
        nearRule = answer - step;
        rule = 'subtract';
      case (2, 0):
        final first = between(_random, 1, 6);
        terms = [for (var i = 0; i < 5; i++) first << i];
        answer = first << 5;
        nearRule = terms.last + (terms[4] - terms[3]);
        rule = 'double';
      case (2, _):
        final first = between(_random, 1, 12);
        final step = between(_random, 1, 3);
        terms = [first];
        for (var i = 0; i < 4; i++) {
          terms.add(terms.last + step + i);
        }
        answer = terms.last + step + 4;
        nearRule = terms.last + step + 3;
        rule = 'growing_steps';
      case (_, 0):
        // Two sequences taking turns: one going up, one going down.
        final up = between(_random, 1, 9);
        final upStep = between(_random, 2, 5);
        final downStep = between(_random, 2, 5);
        final down = up + 30 + between(_random, 0, 20);
        terms = [
          for (var i = 0; i < 6; i++)
            i.isEven ? up + upStep * (i ~/ 2) : down - downStep * (i ~/ 2),
        ];
        answer = up + upStep * 3;
        nearRule = down - downStep * 3;
        rule = 'alternating';
      case (_, _):
        final a = between(_random, 1, 4);
        final b = between(_random, a, a + 4);
        terms = [a, b];
        while (terms.length < 6) {
          terms.add(terms[terms.length - 1] + terms[terms.length - 2]);
        }
        answer = terms[4] + terms[5];
        nearRule = terms[5] + (terms[5] - terms[4]);
        rule = 'sum_of_two';
    }
    final step = (terms.last - terms[terms.length - 2]).abs();
    return buildQuestion(
      random: _random,
      kind: 'numbers_$rule',
      level: level,
      prompt: '${terms.join(', ')}, ?\nWhat comes next?',
      answer: '$answer',
      candidates: [
        for (final c in [
          nearRule,
          answer + 1,
          answer - 1,
          answer + 2,
          answer - 2,
          answer + step,
          answer - step,
          answer + 10,
        ])
          if (c >= 0) '$c',
      ],
    );
  }

  /// A picture sequence. The question's [ChallengeQuestion.sequence] holds
  /// the pictures and [ChallengeQuestion.optionFigures] the choices.
  ChallengeQuestion shapes(int level) {
    final colours = [...ShapeColour.values]..shuffle(_random);
    final kinds = [ShapeKind.circle, ShapeKind.square, ShapeKind.triangle]
      ..shuffle(_random);
    final colour = colours[0];
    final other = colours[1];
    final List<ShapeFigure> seq;
    final String rule;
    switch ((level, _random.nextInt(2))) {
      case (1, 0):
        final kind = kinds[0];
        seq = [
          for (var i = 0; i < 6; i++)
            ShapeFigure(kind: kind, colour: i.isEven ? colour : other),
        ];
        rule = 'colours_take_turns';
      case (1, _):
        final kind = kinds[0];
        seq = [
          for (var i = 0; i < 6; i++)
            ShapeFigure(
              kind: kind,
              colour: colour,
              size: ShapeSize.values[i % 3],
            ),
        ];
        rule = 'sizes_grow';
      case (2, 0):
        final start = _random.nextInt(4);
        seq = [
          for (var i = 0; i < 6; i++)
            ShapeFigure(
              kind: ShapeKind.arrow,
              colour: colour,
              turns: (start + i) % 4,
            ),
        ];
        rule = 'arrow_turns';
      case (2, _):
        seq = [
          for (var i = 0; i < 6; i++)
            ShapeFigure(kind: kinds[i % 3], colour: colour),
        ];
        rule = 'shapes_cycle';
      case (_, 0):
        seq = [
          for (var i = 0; i < 6; i++)
            ShapeFigure(kind: kinds[i % 3], colour: i.isEven ? colour : other),
        ];
        rule = 'shapes_and_colours';
      case (_, _):
        final start = _random.nextInt(4);
        seq = [
          for (var i = 0; i < 6; i++)
            ShapeFigure(
              kind: ShapeKind.arrow,
              colour: i.isEven ? colour : other,
              size: ShapeSize.values[i % 3],
              turns: (start + i) % 4,
            ),
        ];
        rule = 'arrow_turns_and_colours';
    }
    final shown = seq.sublist(0, 5);
    final answer = seq[5];

    // Each distractor changes one thing about the right answer.
    final candidates = <ShapeFigure>{
      answer.copyWith(colour: answer.colour == colour ? other : colour),
      answer.copyWith(colour: colours[2]),
      answer.copyWith(size: ShapeSize.values[(answer.size.index + 1) % 3]),
      answer.copyWith(size: ShapeSize.values[(answer.size.index + 2) % 3]),
      if (answer.kind == ShapeKind.arrow) ...[
        answer.copyWith(turns: (answer.turns + 1) % 4),
        answer.copyWith(turns: (answer.turns + 2) % 4),
        answer.copyWith(turns: (answer.turns + 3) % 4),
      ] else ...[
        answer.copyWith(kind: kinds[(kinds.indexOf(answer.kind) + 1) % 3]),
        answer.copyWith(kind: kinds[(kinds.indexOf(answer.kind) + 2) % 3]),
      ],
    }..remove(answer);
    // Prefer near misses on the attribute the rule is about: the last
    // shown picture repeated is the most tempting.
    final distractors = <ShapeFigure>{
      if (shown.last != answer) shown.last,
      ...(candidates.toList()..shuffle(_random)),
    }.take(3).toList();
    final figures = [answer, ...distractors]..shuffle(_random);
    return ChallengeQuestion(
      kind: 'shapes_$rule',
      level: level,
      prompt: 'Which picture comes next?',
      options: [for (final f in figures) _capitalise(f.label)],
      correctIndex: figures.indexOf(answer),
      answerInSentence: answer.label,
      sequence: shown,
      optionFigures: figures,
    );
  }

  static String _capitalise(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

import 'dart:math';

import '../models.dart';
import '../scoring.dart';

/// Which rule applies to a number in the switching challenge.
enum SwitchingRule {
  /// Number in the top box: is it odd or even?
  oddEven,

  /// Number in the bottom box: is it lower or higher than 5?
  lowHigh,
}

/// The two answers, by button position.
enum SwitchingAnswer {
  /// Left button: "Odd" for the top box, "Lower" for the bottom box.
  left,

  /// Right button: "Even" for the top box, "Higher" for the bottom box.
  right,
}

/// One number shown in the switching challenge.
class SwitchingStimulus {
  /// Creates a stimulus. [number] must be from 1 to 9 and not 5.
  const SwitchingStimulus({required this.number, required this.rule})
    : assert(number >= 1 && number <= 9 && number != 5);

  /// From 1 to 9, never 5.
  final int number;

  /// The rule that applies, which also sets the box the number is shown in.
  final SwitchingRule rule;

  /// Whether the number is shown in the top box, under the odd or even
  /// rule.
  bool get inTopBox => rule == SwitchingRule.oddEven;

  /// The button that answers correctly for [number] under [rule].
  SwitchingAnswer get correctAnswer => switch (rule) {
    SwitchingRule.oddEven =>
      number.isOdd ? SwitchingAnswer.left : SwitchingAnswer.right,
    SwitchingRule.lowHigh =>
      number < 5 ? SwitchingAnswer.left : SwitchingAnswer.right,
  };

  /// The right answer in words, such as "odd" or "higher".
  String get correctLabel => switchingAnswerLabel(rule, correctAnswer);
}

/// The button text for [answer] under [rule]: Odd, Even, Lower or Higher.
String switchingAnswerLabel(SwitchingRule rule, SwitchingAnswer answer) =>
    switch ((rule, answer)) {
      (SwitchingRule.oddEven, SwitchingAnswer.left) => 'Odd',
      (SwitchingRule.oddEven, SwitchingAnswer.right) => 'Even',
      (SwitchingRule.lowHigh, SwitchingAnswer.left) => 'Lower',
      (SwitchingRule.lowHigh, SwitchingAnswer.right) => 'Higher',
    };

/// Trial conditions recorded by the switching challenge.
abstract final class SwitchingCondition {
  /// The box changed from the number before.
  static const switchTrial = 'switch';

  /// The box stayed the same as the number before.
  static const repeat = 'repeat';

  /// The first number, or the first after a pause: no number just before.
  static const start = 'start';
}

/// Builds sequences for the switching challenge.
abstract final class SwitchingSequence {
  static const _numbers = [1, 2, 3, 4, 6, 7, 8, 9];

  /// [count] numbers. After the first, each changes box with probability
  /// [switchRate]. The same number never appears twice in a row.
  static List<SwitchingStimulus> generate({
    required int count,
    required Random random,
    double switchRate = 0.5,
  }) {
    final out = <SwitchingStimulus>[];
    for (var i = 0; i < count; i++) {
      final SwitchingRule rule;
      if (i == 0) {
        rule = random.nextBool()
            ? SwitchingRule.oddEven
            : SwitchingRule.lowHigh;
      } else {
        final prev = out.last.rule;
        rule = random.nextDouble() < switchRate
            ? (prev == SwitchingRule.oddEven
                  ? SwitchingRule.lowHigh
                  : SwitchingRule.oddEven)
            : prev;
      }
      int number;
      do {
        number = _numbers[random.nextInt(_numbers.length)];
      } while (out.isNotEmpty && out.last.number == number);
      out.add(SwitchingStimulus(number: number, rule: rule));
    }
    return out;
  }

  /// The condition of item [index]: [SwitchingCondition.start] for the
  /// first, otherwise switch or repeat compared with the one before.
  static String conditionAt(List<SwitchingStimulus> sequence, int index) {
    if (index == 0) return SwitchingCondition.start;
    return sequence[index].rule == sequence[index - 1].rule
        ? SwitchingCondition.repeat
        : SwitchingCondition.switchTrial;
  }
}

/// Switch cost in milliseconds: median reaction time of correct `switch`
/// trials minus that of correct `repeat` trials. Null when either has no
/// correct trials. A smaller number means changing rules took less extra
/// time.
double? switchCostMs(TaskSession session) {
  final switched = medianReactionTimeMs(
    session,
    condition: SwitchingCondition.switchTrial,
  );
  final repeated = medianReactionTimeMs(
    session,
    condition: SwitchingCondition.repeat,
  );
  if (switched == null || repeated == null) return null;
  return switched - repeated;
}

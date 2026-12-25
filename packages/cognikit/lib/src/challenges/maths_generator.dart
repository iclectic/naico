import 'dart:math';

import 'challenge_question.dart';
import 'challenge_util.dart';

/// Writes an amount of money in pence the way it is usually said in the
/// UK: "85p", "£3.40", "£12.05".
String formatMoney(int pence) {
  if (pence < 0) throw ArgumentError.value(pence, 'pence', 'must be >= 0');
  if (pence < 100) return '${pence}p';
  final pounds = pence ~/ 100;
  final p = (pence % 100).toString().padLeft(2, '0');
  return '£$pounds.$p';
}

/// Writes a time of day, given in minutes after midnight, as a 24-hour
/// clock time ("09:05", "14:30") or, with [twelveHour], as "9:05am" or
/// "12:30pm".
String formatClock(int minutesOfDay, {bool twelveHour = false}) {
  final m = minutesOfDay % (24 * 60);
  final hour = m ~/ 60;
  final minute = (m % 60).toString().padLeft(2, '0');
  if (!twelveHour) return '${hour.toString().padLeft(2, '0')}:$minute';
  final suffix = hour < 12 ? 'am' : 'pm';
  final h12 = hour % 12 == 0 ? 12 : hour % 12;
  return '$h12:$minute$suffix';
}

/// Writes a length of time in minutes, such as "35 minutes" or
/// "1 hour 50 minutes".
String formatDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  final hours = h == 0 ? '' : (h == 1 ? '1 hour' : '$h hours');
  final mins = m == 0 ? '' : (m == 1 ? '1 minute' : '$m minutes');
  return [hours, mins].where((s) => s.isNotEmpty).join(' ');
}

const _numberWords = [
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
  'eleven',
  'twelve',
];

/// The word for a number up to twelve, such as "three"; digits above.
String numberWord(int n) =>
    n >= 0 && n < _numberWords.length ? _numberWords[n] : '$n';

/// Practical sums with money and time, as four-option questions.
///
/// Four kinds of question, chosen at random:
///
/// * `change`: the change from paying for something with a note;
/// * `total`: the total of a short shopping list;
/// * `split`: one person's share when a bill is split equally;
/// * `time`: when a journey or a film ends.
///
/// Level 1 uses round amounts and times, level 2 any pence and any five
/// minutes, level 3 more items, more people and longer times in 12-hour
/// form. The wrong options are near misses, such as £1 or 10p out.
class EverydayMathsGenerator implements ChallengeGenerator {
  /// Creates a generator. Pass a seeded [random] for repeatable questions.
  EverydayMathsGenerator({Random? random}) : _random = random ?? Random();

  final Random _random;

  /// The question kinds this generator makes, as stored in
  /// [ChallengeQuestion.kind].
  static const kinds = ['change', 'total', 'split', 'time'];

  @override
  int get maxLevel => 3;

  @override
  ChallengeQuestion next(int level) {
    final l = level.clamp(1, maxLevel);
    return switch (pick(_random, kinds)) {
      'change' => change(l),
      'total' => total(l),
      'split' => split(l),
      _ => time(l),
    };
  }

  // Things to buy, with a sensible price range in whole pounds.
  static const _purchases = [
    ('a coffee and a cake', 3, 6),
    ('a sandwich', 3, 5),
    ('a birthday card', 2, 4),
    ('a bunch of flowers', 5, 9),
    ('a paperback book', 6, 9),
    ('a box of chocolates', 4, 8),
    ('a pot of paint', 6, 9),
    ('a magazine', 3, 6),
  ];

  static const _groceries = [
    'milk',
    'bread',
    'eggs',
    'cheese',
    'apples',
    'tea bags',
    'butter',
    'potatoes',
    'soup',
    'rice',
    'biscuits',
    'yoghurt',
  ];

  int _price(int minPounds, int maxPounds, int level) {
    final pounds = between(_random, minPounds, maxPounds - 1);
    final pence = level == 1
        ? pick(_random, const [0, 50])
        : between(_random, 1, 99);
    return pounds * 100 + pence;
  }

  /// Near misses for an amount of money: out by £1, 50p or 10p and, from
  /// level 2 where amounts are awkward, by 5p or 1p.
  Iterable<String> _moneyMisses(
    int pence,
    int level, {
    List<int> extra = const [],
  }) => [
    for (final d in [
      100,
      -100,
      50,
      -50,
      10,
      -10,
      if (level > 1) ...[5, -5, 1, -1],
      ...extra,
    ])
      if (pence + d > 0) formatMoney(pence + d),
  ];

  /// How much change from paying with a note.
  ChallengeQuestion change(int level) {
    final String prompt;
    final int cost;
    final int note;
    if (level < 3) {
      final (item, lo, hi) = pick(_random, _purchases);
      cost = _price(lo, hi, level);
      note = level == 1 ? 1000 : pick(_random, const [1000, 2000]);
      prompt =
          'You buy $item for ${formatMoney(cost)} and pay with a '
          '${formatMoney(note).replaceAll('.00', '')} note. '
          'How much change do you get?';
    } else {
      final picks = ([..._purchases]..shuffle(_random)).take(2).toList();
      final a = _price(picks[0].$2, picks[0].$3, level);
      final b = _price(picks[1].$2, picks[1].$3, level);
      cost = a + b;
      note = 2000;
      prompt =
          'You buy ${picks[0].$1} for ${formatMoney(a)} and '
          '${picks[1].$1} for ${formatMoney(b)}. You pay with a £20 note. '
          'How much change do you get?';
    }
    final answer = note - cost;
    return buildQuestion(
      random: _random,
      kind: 'change',
      level: level,
      prompt: prompt,
      answer: formatMoney(answer),
      candidates: _moneyMisses(answer, level),
    );
  }

  /// The total of a shopping list.
  ChallengeQuestion total(int level) {
    final count = level == 3 ? 4 : 3;
    final items = ([..._groceries]..shuffle(_random)).take(count).toList();
    final prices = [
      for (var i = 0; i < count; i++)
        level == 1 ? between(_random, 1, 8) * 50 : between(_random, 45, 399),
    ];
    final sum = prices.fold(0, (a, b) => a + b);
    final list = [
      for (var i = 0; i < count; i++) '${items[i]} ${formatMoney(prices[i])}',
    ].join(', ');
    return buildQuestion(
      random: _random,
      kind: 'total',
      level: level,
      prompt: 'Your shopping: $list. What is the total?',
      answer: formatMoney(sum),
      candidates: _moneyMisses(sum, level),
    );
  }

  /// One share of a bill split equally.
  ChallengeQuestion split(int level) {
    final people = switch (level) {
      1 => between(_random, 2, 4),
      2 => between(_random, 2, 4),
      _ => between(_random, 3, 6),
    };
    final share = switch (level) {
      1 => between(_random, 5, 20) * 100,
      2 => between(_random, 100, 500) * 5,
      _ => between(_random, 500, 2500),
    };
    final bill = share * people;
    final who = people == 2 ? 'two of you' : '${numberWord(people)} of you';
    return buildQuestion(
      random: _random,
      kind: 'split',
      level: level,
      prompt:
          'A meal costs ${formatMoney(bill)}. The $who split the bill '
          'equally. How much does each person pay?',
      answer: formatMoney(share),
      candidates: _moneyMisses(
        share,
        level,
        // Dividing by one person too many or too few.
        extra: [bill ~/ (people + 1) - share, bill ~/ (people - 1) - share],
      ),
    );
  }

  /// When a journey or a film ends.
  ChallengeQuestion time(int level) {
    final int start;
    final int length;
    switch (level) {
      case 1:
        start = between(_random, 7, 17) * 60 + pick(_random, [0, 15, 30, 45]);
        length = pick(_random, const [15, 30, 45]);
      case 2:
        start = between(_random, 7, 18) * 60 + between(_random, 0, 11) * 5;
        length = between(_random, 4, 11) * 5;
      default:
        start = between(_random, 9, 19) * 60 + between(_random, 0, 11) * 5;
        length = between(_random, 13, 35) * 5;
    }
    final twelve = level == 3;
    final end = start + length;
    final from = formatClock(start, twelveHour: twelve);
    final prompt = _random.nextBool()
        ? 'A bus leaves at $from and the journey takes '
              '${formatDuration(length)}. What time does it arrive?'
        : 'A film starts at $from and lasts ${formatDuration(length)}. '
              'What time does it finish?';
    return buildQuestion(
      random: _random,
      kind: 'time',
      level: level,
      prompt: prompt,
      answer: formatClock(end, twelveHour: twelve),
      candidates: [
        for (final d in [60, -60, 10, -10, 5, -5, 15, -15, 30, -30])
          formatClock(end + d, twelveHour: twelve),
      ],
    );
  }
}

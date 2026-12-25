import 'dart:math';

import 'challenge_question.dart';
import 'challenge_util.dart';
import 'maths_generator.dart' show numberWord;

/// A small built-in British English word list, in everyday categories.
///
/// No word appears twice, and words that sit naturally in two categories
/// (orange, tomato, squash) are left out.
abstract final class WordList {
  /// Category name (as used in "a kind of …") to its words.
  static const categories = <String, List<String>>{
    'fruit': [
      'apple',
      'banana',
      'pear',
      'grape',
      'peach',
      'mango',
      'strawberry',
      'raspberry',
      'pineapple',
      'melon',
    ],
    'vegetable': [
      'carrot',
      'potato',
      'cabbage',
      'onion',
      'leek',
      'parsnip',
      'turnip',
      'broccoli',
      'cauliflower',
      'celery',
    ],
    'farm animal': ['cow', 'sheep', 'pig', 'goat', 'horse', 'donkey', 'llama'],
    'bird': [
      'robin',
      'sparrow',
      'blackbird',
      'owl',
      'swan',
      'pigeon',
      'magpie',
      'wren',
      'thrush',
    ],
    'piece of furniture': [
      'chair',
      'table',
      'sofa',
      'wardrobe',
      'bed',
      'bookcase',
      'stool',
      'desk',
    ],
    'piece of clothing': [
      'shirt',
      'jumper',
      'coat',
      'scarf',
      'sock',
      'trousers',
      'glove',
      'skirt',
    ],
    'kind of weather': [
      'rain',
      'snow',
      'fog',
      'frost',
      'hail',
      'sleet',
      'drizzle',
      'thunder',
    ],
    'kitchen item': [
      'kettle',
      'saucepan',
      'toaster',
      'ladle',
      'colander',
      'whisk',
      'teapot',
      'spatula',
    ],
    'tool': [
      'hammer',
      'spanner',
      'saw',
      'drill',
      'chisel',
      'screwdriver',
      'pliers',
      'trowel',
    ],
    'way to travel': [
      'bus',
      'train',
      'tram',
      'ferry',
      'car',
      'bicycle',
      'taxi',
      'van',
    ],
    'sport': [
      'tennis',
      'cricket',
      'rugby',
      'golf',
      'football',
      'hockey',
      'netball',
      'snooker',
    ],
    'musical instrument': [
      'piano',
      'violin',
      'guitar',
      'drum',
      'flute',
      'trumpet',
      'cello',
      'harp',
    ],
    'tree': ['oak', 'beech', 'birch', 'willow', 'elm', 'yew', 'pine', 'maple'],
    'flower': [
      'rose',
      'daisy',
      'tulip',
      'daffodil',
      'poppy',
      'lily',
      'pansy',
      'bluebell',
    ],
    'drink': ['tea', 'coffee', 'cocoa', 'lemonade', 'milk', 'water', 'juice'],
  };

  /// Pairs of categories close enough to make a harder odd-one-out.
  static const related = <(String, String)>[
    ('fruit', 'vegetable'),
    ('farm animal', 'bird'),
    ('piece of furniture', 'kitchen item'),
    ('tool', 'kitchen item'),
    ('tree', 'flower'),
    ('sport', 'musical instrument'),
    ('piece of clothing', 'piece of furniture'),
    ('way to travel', 'sport'),
  ];

  /// Pairs never mixed, because some words could fairly be said to fit
  /// both (an apple tree, fruit juice).
  static const unmixable = <(String, String)>[
    ('fruit', 'tree'),
    ('fruit', 'drink'),
    ('fruit', 'flower'),
  ];

  /// Words from other categories that could fairly be said to fit a
  /// category too, such as a horse for sport (horse racing) or a whisk as
  /// a tool. They are never offered as a wrong option for that category.
  static const looseFits = <String, Set<String>>{
    'sport': {'horse', 'hammer', 'bicycle'},
    'way to travel': {'horse', 'donkey', 'llama'},
    'tool': {'whisk', 'ladle', 'spatula'},
  };

  /// Whether [word] could fairly be said to be in [category], either
  /// because it is listed there or because it is a [looseFits] word.
  static bool couldFit(String word, String category) =>
      categories[category]!.contains(word) ||
      (looseFits[category]?.contains(word) ?? false);

  static bool _pairIn(List<(String, String)> list, String a, String b) =>
      list.any((p) => (p.$1 == a && p.$2 == b) || (p.$1 == b && p.$2 == a));

  /// Whether categories [a] and [b] are listed as a [related] pair, in
  /// either order.
  static bool isRelated(String a, String b) => _pairIn(related, a, b);

  /// Whether categories [a] and [b] may appear in the same question: they
  /// differ and are not listed as an [unmixable] pair.
  static bool canMix(String a, String b) => a != b && !_pairIn(unmixable, a, b);

  /// Every word in the list.
  static Iterable<String> get allWords => categories.values.expand((w) => w);

  /// The category [word] is in, or null.
  static String? categoryOf(String word) {
    for (final e in categories.entries) {
      if (e.value.contains(word)) return e.key;
    }
    return null;
  }
}

/// Word questions, as four-option questions.
///
/// * `odd_one_out`: three words from one category and one from another.
///   At level 1 the categories are far apart; from level 2 they are
///   related, such as fruit and vegetables.
/// * `clue`: the word that fits two clues, a category and its first letter
///   (levels 1 and 2) or its number of letters (level 3). The other options
///   each fit one clue only, where the word list allows, and never
///   include a word that could fairly be said to fit the category (see
///   [WordList.looseFits]).
class WordsGenerator implements ChallengeGenerator {
  /// Creates a generator. Pass a seeded [random] for repeatable questions.
  WordsGenerator({Random? random}) : _random = random ?? Random();

  final Random _random;

  @override
  int get maxLevel => 3;

  @override
  ChallengeQuestion next(int level) {
    final l = level.clamp(1, maxLevel);
    return _random.nextBool() ? oddOneOut(l) : clue(l);
  }

  static String _plural(String category) => switch (category) {
    'fruit' => 'fruit',
    'piece of furniture' => 'furniture',
    'piece of clothing' => 'clothes',
    'kind of weather' => 'kinds of weather',
    'way to travel' => 'ways to travel',
    'musical instrument' => 'musical instruments',
    'kitchen item' => 'kitchen items',
    'farm animal' => 'farm animals',
    _ => '${category}s',
  };

  static String _withArticle(String category) =>
      (category == 'fruit' || category == 'kind of weather')
      ? 'a kind of ${category.replaceFirst('kind of ', '')}'
      : 'a${'aeiou'.contains(category[0]) ? 'n' : ''} $category';

  /// An `odd_one_out` question at [level]: three words from one category
  /// and one from another. The explanation names the main category.
  ChallengeQuestion oddOneOut(int level) {
    final names = WordList.categories.keys.toList();
    late String main;
    late String odd;
    if (level == 1) {
      do {
        main = pick(_random, names);
        odd = pick(_random, names);
      } while (!WordList.canMix(main, odd) || WordList.isRelated(main, odd));
    } else {
      final pair = pick(_random, WordList.related);
      (main, odd) = _random.nextBool() ? pair : (pair.$2, pair.$1);
    }
    // Leave out words that could fairly be said to fit the other category.
    final group = ([
      for (final w in WordList.categories[main]!)
        if (!WordList.couldFit(w, odd)) w,
    ]..shuffle(_random)).take(3).toList();
    final answer = pick(_random, [
      for (final w in WordList.categories[odd]!)
        if (!WordList.couldFit(w, main)) w,
    ]);
    final options = [...group, answer]..shuffle(_random);
    return ChallengeQuestion(
      kind: 'odd_one_out',
      level: level,
      prompt: 'Which word does not belong with the others?',
      options: options,
      correctIndex: options.indexOf(answer),
      explanation: 'The others are all ${_plural(main)}.',
    );
  }

  /// A `clue` question at [level]: the word in a category that starts
  /// with a given letter, or at level 3 has a given number of letters.
  ChallengeQuestion clue(int level) {
    final names = WordList.categories.keys.toList();
    while (true) {
      final category = pick(_random, names);
      final words = WordList.categories[category]!;
      final answer = pick(_random, words);
      final byLength = level == 3;
      bool fitsSecond(String w) =>
          byLength ? w.length == answer.length : w[0] == answer[0];
      // Words in the category that fail the second clue.
      final sameCategory = [
        for (final w in words)
          if (!fitsSecond(w)) w,
      ]..shuffle(_random);
      // Words outside the category that fit the second clue.
      final sameClue = [
        for (final w in WordList.allWords)
          if (fitsSecond(w) &&
              !WordList.couldFit(w, category) &&
              WordList.canMix(category, WordList.categoryOf(w)!))
            w,
      ]..shuffle(_random);
      // Another category member must not also fit the second clue.
      if (words.where(fitsSecond).length != 1) continue;
      if (sameCategory.length < 2 || sameClue.isEmpty) continue;
      final distractors = [
        ...sameClue.take(2),
        ...sameCategory.take(3 - min(2, sameClue.length)),
      ];
      final options = [answer, ...distractors]..shuffle(_random);
      final second = byLength
          ? 'has ${numberWord(answer.length)} letters'
          : 'begins with ${answer[0].toUpperCase()}';
      return ChallengeQuestion(
        kind: 'clue',
        level: level,
        prompt: 'Which word is ${_withArticle(category)} and $second?',
        options: options,
        correctIndex: options.indexOf(answer),
      );
    }
  }
}

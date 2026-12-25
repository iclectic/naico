import 'dart:math';
import 'dart:ui' show Color;

/// Builds stimulus sequences for an n-back task.
abstract final class NBackSequence {
  /// Whether position [index] in [sequence] matches the item [n] steps back.
  static bool isTarget(List<int> sequence, int index, int n) =>
      index >= n && sequence[index] == sequence[index - n];

  /// Generates [length] item indices in `0..alphabetSize - 1`.
  ///
  /// After the first [n] items, each item is a target (a repeat of the item
  /// [n] back) with probability [targetRate]; otherwise it is guaranteed
  /// *not* to match, so targets occur only where intended.
  static List<int> generate({
    required int n,
    required int length,
    required Random random,
    double targetRate = 0.3,
    int alphabetSize = 8,
  }) {
    if (n < 1) throw ArgumentError.value(n, 'n', 'must be at least 1');
    if (alphabetSize < 2) {
      throw ArgumentError.value(alphabetSize, 'alphabetSize', 'must be >= 2');
    }
    final sequence = <int>[];
    for (var i = 0; i < length; i++) {
      if (i < n) {
        sequence.add(random.nextInt(alphabetSize));
      } else if (random.nextDouble() < targetRate) {
        sequence.add(sequence[i - n]);
      } else {
        // Pick from the alphabet minus the n-back item.
        final pick = random.nextInt(alphabetSize - 1);
        sequence.add(pick >= sequence[i - n] ? pick + 1 : pick);
      }
    }
    return sequence;
  }
}

/// A named colour used by the Stroop task.
class StroopColor {
  /// Creates a colour called [name], drawn as [color].
  const StroopColor(this.name, this.color);

  /// The colour word as shown, such as `RED`. Two colours with the same
  /// name count as the same colour.
  final String name;

  /// The ink colour used to draw words.
  final Color color;

  /// Red, blue, green and purple: distinct in hue, and each at least 7:1
  /// against [background] so the word is easy to read. Supply your own
  /// palette if your users include people with colour-vision deficiency.
  static const defaults = [
    StroopColor('RED', Color(0xFFA31515)),
    StroopColor('BLUE', Color(0xFF0D47A1)),
    StroopColor('GREEN', Color(0xFF1B5E20)),
    StroopColor('PURPLE', Color(0xFF7B1FA2)),
  ];

  /// The panel colour words are shown on, whatever the app's theme. A fixed
  /// light background keeps the inks readable in dark mode too.
  static const background = Color(0xFFFFFFFF);
}

/// One Stroop stimulus: a colour word drawn in an ink colour.
class StroopStimulus {
  /// Creates a stimulus showing [word] drawn in [ink].
  const StroopStimulus({required this.word, required this.ink});

  /// The colour whose name is written.
  final StroopColor word;

  /// The colour the word is drawn in, which is the right answer.
  final StroopColor ink;

  /// Whether the word names its own ink colour.
  bool get congruent => word.name == ink.name;
}

/// Builds Stroop stimulus lists.
abstract final class StroopSequence {
  /// Generates [count] stimuli with inks chosen at random from [palette].
  ///
  /// Each stimulus is congruent with probability [congruentRate]; otherwise
  /// its word is a different colour from [palette]. Throws an
  /// [ArgumentError] if [palette] has fewer than two colours.
  static List<StroopStimulus> generate({
    required int count,
    required Random random,
    double congruentRate = 0.5,
    List<StroopColor> palette = StroopColor.defaults,
  }) {
    if (palette.length < 2) {
      throw ArgumentError.value(palette, 'palette', 'needs 2+ colours');
    }
    return List.generate(count, (_) {
      final ink = palette[random.nextInt(palette.length)];
      if (random.nextDouble() < congruentRate) {
        return StroopStimulus(word: ink, ink: ink);
      }
      final others = palette.where((c) => c.name != ink.name).toList();
      return StroopStimulus(
        word: others[random.nextInt(others.length)],
        ink: ink,
      );
    });
  }
}

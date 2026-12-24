/// The shapes used in picture patterns.
enum ShapeKind { circle, square, triangle, arrow }

/// The colours used in picture patterns. Each has a plain name, so a
/// pattern never relies on colour alone.
enum ShapeColour { blue, orange, purple, green }

/// The sizes used in picture patterns.
enum ShapeSize { small, medium, large }

/// One picture in a pattern: a shape with a colour, a size and, for arrows,
/// a direction in quarter turns clockwise from pointing up.
class ShapeFigure {
  const ShapeFigure({
    required this.kind,
    required this.colour,
    this.size = ShapeSize.medium,
    this.turns = 0,
  });

  final ShapeKind kind;
  final ShapeColour colour;
  final ShapeSize size;

  /// Quarter turns clockwise from pointing up, 0 to 3. Only arrows show it.
  final int turns;

  static const _directions = ['up', 'right', 'down', 'left'];

  /// A plain description, such as "large blue arrow pointing left".
  String get label {
    final base = '${size.name} ${colour.name} ${kind.name}';
    return kind == ShapeKind.arrow
        ? '$base pointing ${_directions[turns % 4]}'
        : base;
  }

  ShapeFigure copyWith({
    ShapeKind? kind,
    ShapeColour? colour,
    ShapeSize? size,
    int? turns,
  }) => ShapeFigure(
    kind: kind ?? this.kind,
    colour: colour ?? this.colour,
    size: size ?? this.size,
    turns: turns ?? this.turns,
  );

  @override
  bool operator ==(Object other) =>
      other is ShapeFigure &&
      other.kind == kind &&
      other.colour == colour &&
      other.size == size &&
      (kind != ShapeKind.arrow || other.turns % 4 == turns % 4);

  @override
  int get hashCode =>
      Object.hash(kind, colour, size, kind == ShapeKind.arrow ? turns % 4 : 0);

  @override
  String toString() => label;
}

/// One multiple-choice question in a challenge.
class ChallengeQuestion {
  ChallengeQuestion({
    required this.kind,
    required this.level,
    required this.prompt,
    required List<String> options,
    required this.correctIndex,
    this.explanation,
    String? answerInSentence,
    List<ShapeFigure>? sequence,
    List<ShapeFigure>? optionFigures,
  }) : options = List.unmodifiable(options),
       // Checked below; an index out of range throws an ArgumentError.
       answerInSentence =
           answerInSentence ??
           (correctIndex >= 0 && correctIndex < options.length
               ? options[correctIndex]
               : ''),
       sequence = sequence == null ? null : List.unmodifiable(sequence),
       optionFigures = optionFigures == null
           ? null
           : List.unmodifiable(optionFigures) {
    if (correctIndex < 0 || correctIndex >= options.length) {
      throw ArgumentError.value(correctIndex, 'correctIndex');
    }
    if (optionFigures != null && optionFigures.length != options.length) {
      throw ArgumentError('optionFigures must match options');
    }
  }

  /// What sort of question this is, such as `change` or `odd_one_out`.
  final String kind;

  /// The difficulty level it was made at, from 1.
  final int level;

  /// The question text.
  final String prompt;

  /// The answers to choose from, as text. Exactly one is right.
  final List<String> options;

  final int correctIndex;

  /// A short, optional note shown with the answer, such as "The others are
  /// all birds."
  final String? explanation;

  /// Pictures shown with the prompt, for picture patterns.
  final List<ShapeFigure>? sequence;

  /// A picture for each option, for picture patterns.
  final List<ShapeFigure>? optionFigures;

  String get answer => options[correctIndex];

  /// The right answer as it reads in the middle of a sentence, such as
  /// "large blue arrow pointing left" for the option "Large blue arrow
  /// pointing left". The same as [answer] unless the question gives one,
  /// so names and amounts are never changed.
  final String answerInSentence;
}

/// Makes questions for a challenge at a given level.
abstract interface class ChallengeGenerator {
  /// The highest level this generator makes.
  int get maxLevel;

  ChallengeQuestion next(int level);
}

/// Simple adaptive difficulty: two right answers in a row move up a level;
/// a wrong answer moves down one.
class ChallengeDifficulty {
  ChallengeDifficulty({int level = 1, this.maxLevel = 3})
    : assert(maxLevel >= 1),
      _level = level.clamp(1, maxLevel);

  final int maxLevel;
  int _level;
  int _streak = 0;

  int get level => _level;

  /// Records an answer and returns the level for the next question.
  int record({required bool correct}) {
    if (correct) {
      _streak++;
      if (_streak >= 2) {
        _streak = 0;
        if (_level < maxLevel) _level++;
      }
    } else {
      _streak = 0;
      if (_level > 1) _level--;
    }
    return _level;
  }
}

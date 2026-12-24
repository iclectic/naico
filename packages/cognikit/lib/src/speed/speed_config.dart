/// What a person sees and answers at one stage of the speed exercise.
///
/// Stages get harder in a fixed order. The picture question is asked at
/// every stage; the location question only when [outerTarget] is true.
class SpeedStage {
  const SpeedStage({
    required this.outerTarget,
    required this.similarPictures,
    required this.distractors,
  });

  /// Whether a dot is also shown at one of eight places around a ring, and
  /// the person is asked where it was.
  final bool outerTarget;

  /// Whether the two picture choices look alike (for example a filled and an
  /// outlined star) rather than clearly different.
  final bool similarPictures;

  /// Whether extra outline shapes are drawn around the ring as well as the
  /// dot. Only meaningful when [outerTarget] is true.
  final bool distractors;
}

/// Tuning for the speed exercise and its adaptive staircase.
///
/// Display time is counted in display frames, not milliseconds: on a 60 Hz
/// screen one frame is about 16.7 ms. Counting frames means the picture is
/// always shown for whole frames, which a timer cannot promise.
///
/// The staircase is "3-down 1-up": after [correctToStepDown] correct answers
/// in a row the display time gets shorter; after one wrong answer it gets
/// longer. With equal step sizes up and down this settles where the person
/// answers about 79% of trials correctly, so the exercise stays challenging
/// without being discouraging.
///
/// Call [validate] (or [problems]) on any non-default configuration.
class SpeedConfig {
  const SpeedConfig({
    this.startFrames = 24,
    this.minFrames = 1,
    this.maxFrames = 30,
    this.initialStepFrames = 3,
    this.stepFrames = 1,
    this.largeStepReversals = 2,
    this.correctToStepDown = 3,
    this.thresholdReversals = 10,
    this.resumeMarginFrames = 2,
    this.advanceAtOrBelowFrames = 3,
    this.reversalsToAdvance = 2,
    this.errorsAtCeilingToStepBack = 3,
    this.maskFrames = 30,
    this.droppedFrameFactor = 1.5,
    this.stages = defaultStages,
  });

  /// Display time, in frames, at the start of a stage with no history.
  final int startFrames;

  /// Shortest display time (the floor).
  final int minFrames;

  /// Longest display time (the ceiling).
  final int maxFrames;

  /// Step size, in frames, until [largeStepReversals] reversals have
  /// happened. Larger early steps get near the person's level quickly.
  final int initialStepFrames;

  /// Step size, in frames, after that. The same size is used for steps up
  /// and down, which is what makes 3-down 1-up settle near 79% correct.
  final int stepFrames;

  /// Number of reversals after which [stepFrames] replaces
  /// [initialStepFrames].
  final int largeStepReversals;

  /// Correct answers in a row needed before the display time gets shorter.
  final int correctToStepDown;

  /// The threshold estimate is the mean display time at the last this many
  /// reversals (or all of them, if there are fewer).
  final int thresholdReversals;

  /// A new session starts this many frames above the last threshold
  /// estimate, so the first few trials are a comfortable warm-up.
  final int resumeMarginFrames;

  /// A reversal at or below this display time counts towards moving on to
  /// the next stage.
  final int advanceAtOrBelowFrames;

  /// Number of reversals at or below [advanceAtOrBelowFrames] after which
  /// the person moves on to the next stage. The new stage starts again at
  /// [startFrames].
  final int reversalsToAdvance;

  /// Wrong answers in a row at [maxFrames] after which the person moves back
  /// one stage (never below the first). That stage starts again at
  /// [startFrames].
  final int errorsAtCeilingToStepBack;

  /// How long, in frames, the mask is shown after the pictures.
  final int maskFrames;

  /// A frame interval longer than this many times the expected interval,
  /// while the pictures are on screen, marks the trial as invalid. It is
  /// shown again without changing the staircase.
  final double droppedFrameFactor;

  /// The stages, easiest first. Stage numbers start at 1.
  final List<SpeedStage> stages;

  static const defaultStages = [
    // 1: centre picture only, two clearly different choices.
    SpeedStage(outerTarget: false, similarPictures: false, distractors: false),
    // 2: centre picture plus a dot at one of eight places on a ring.
    SpeedStage(outerTarget: true, similarPictures: false, distractors: false),
    // 3: as 2, but the two picture choices look alike.
    SpeedStage(outerTarget: true, similarPictures: true, distractors: false),
    // 4: as 3, with outline shapes drawn around the ring too.
    SpeedStage(outerTarget: true, similarPictures: true, distractors: true),
  ];

  int get stageCount => stages.length;

  /// Every reason this configuration cannot work; empty when it is valid.
  List<String> problems() => [
    if (minFrames < 1) 'minFrames must be at least 1',
    if (maxFrames < minFrames) 'maxFrames must not be below minFrames',
    if (startFrames < minFrames || startFrames > maxFrames)
      'startFrames must be between minFrames and maxFrames',
    if (initialStepFrames < 1) 'initialStepFrames must be at least 1',
    if (stepFrames < 1) 'stepFrames must be at least 1',
    if (largeStepReversals < 0) 'largeStepReversals must not be negative',
    if (correctToStepDown < 1) 'correctToStepDown must be at least 1',
    if (thresholdReversals < 1) 'thresholdReversals must be at least 1',
    if (resumeMarginFrames < 0) 'resumeMarginFrames must not be negative',
    if (advanceAtOrBelowFrames < minFrames ||
        advanceAtOrBelowFrames > maxFrames)
      'advanceAtOrBelowFrames must be between minFrames and maxFrames',
    if (reversalsToAdvance < 1) 'reversalsToAdvance must be at least 1',
    if (errorsAtCeilingToStepBack < 1)
      'errorsAtCeilingToStepBack must be at least 1',
    if (maskFrames < 1) 'maskFrames must be at least 1',
    if (!(droppedFrameFactor > 1)) 'droppedFrameFactor must be above 1',
    if (stages.isEmpty) 'stages must not be empty',
  ];

  /// Throws an [ArgumentError] listing every problem, if there are any.
  void validate() {
    final found = problems();
    if (found.isNotEmpty) {
      throw ArgumentError('Invalid SpeedConfig: ${found.join('; ')}');
    }
  }
}

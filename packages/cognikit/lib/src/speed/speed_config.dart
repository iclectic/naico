import 'dart:math';

/// One frame of a 60 Hz screen, in milliseconds. Difficulty saved before
/// display times were kept in milliseconds was counted in frames, and is
/// read back as frames of this length.
const double msPer60HzFrame = 1000 / 60;

/// What a person sees and answers at one stage of the speed exercise.
///
/// Stages get harder in a fixed order. The picture question is asked at
/// every stage; the location question only when [outerTarget] is true.
class SpeedStage {
  /// Creates a stage. [distractors] has no effect unless [outerTarget] is
  /// true.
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
/// Display times are set in milliseconds, so a level means the same on a
/// 60 Hz and a 120 Hz screen. Each trial turns its time into a whole number
/// of the screen's frames, measured on the device (see [framesFor]), so the
/// picture is always shown for whole frames, which a timer cannot promise.
/// The defaults are whole numbers of 60 Hz frames.
///
/// The staircase is "3-down 1-up": after [correctToStepDown] correct answers
/// in a row the display time gets shorter; after one wrong answer it gets
/// longer. With equal step sizes up and down this settles where the person
/// answers about 79% of trials correctly, so the exercise stays challenging
/// without being discouraging.
///
/// Call [validate] (or [problems]) on any non-default configuration.
class SpeedConfig {
  /// Creates a configuration. Every time is in milliseconds, and the
  /// defaults are whole numbers of 60 Hz frames (see [msPer60HzFrame]).
  const SpeedConfig({
    this.startMs = 24 * msPer60HzFrame,
    this.minMs = msPer60HzFrame,
    this.maxMs = 30 * msPer60HzFrame,
    this.initialStepMs = 3 * msPer60HzFrame,
    this.stepMs = msPer60HzFrame,
    this.largeStepReversals = 2,
    this.correctToStepDown = 3,
    this.thresholdReversals = 10,
    this.resumeMarginMs = 2 * msPer60HzFrame,
    this.advanceAtOrBelowMs = 3 * msPer60HzFrame,
    this.reversalsToAdvance = 2,
    this.errorsAtCeilingToStepBack = 3,
    this.maskMs = 30 * msPer60HzFrame,
    this.droppedFrameFactor = 1.5,
    this.lateRasterFactor = 2,
    this.stages = defaultStages,
  });

  /// Display time, in milliseconds, at the start of a stage with no
  /// history.
  final double startMs;

  /// Shortest display time (the floor).
  final double minMs;

  /// Longest display time (the ceiling).
  final double maxMs;

  /// Step size, in milliseconds, until [largeStepReversals] reversals have
  /// happened. Larger early steps get near the person's level quickly.
  final double initialStepMs;

  /// Step size, in milliseconds, after that. The same size is used for steps
  /// up and down, which is what makes 3-down 1-up settle near 79% correct.
  final double stepMs;

  /// Number of reversals after which [stepMs] replaces [initialStepMs].
  final int largeStepReversals;

  /// Correct answers in a row needed before the display time gets shorter.
  final int correctToStepDown;

  /// The threshold estimate is the mean display time at the last this many
  /// reversals (or all of them, if there are fewer).
  final int thresholdReversals;

  /// A new session starts this much above the last threshold estimate, so
  /// the first few trials are a comfortable warm-up.
  final double resumeMarginMs;

  /// A reversal at or below this display time counts towards moving on to
  /// the next stage.
  final double advanceAtOrBelowMs;

  /// Number of reversals at or below [advanceAtOrBelowMs] after which the
  /// person moves on to the next stage. The new stage starts again at
  /// [startMs].
  final int reversalsToAdvance;

  /// Wrong answers in a row at [maxMs] after which the person moves back
  /// one stage (never below the first). That stage starts again at
  /// [startMs].
  final int errorsAtCeilingToStepBack;

  /// How long, in milliseconds, the mask is shown after the pictures.
  final double maskMs;

  /// A gap between frames longer than this many times the measured frame
  /// interval, while the pictures are on screen, marks the trial as
  /// invalid. It is shown again without changing the staircase.
  final double droppedFrameFactor;

  /// A picture frame whose drawing finished more than this many frame
  /// intervals after its vsync started probably reached the screen late,
  /// so the trial is shown again. Only checked where the platform reports
  /// frame timings.
  final double lateRasterFactor;

  /// The stages, easiest first. Stage numbers start at 1.
  final List<SpeedStage> stages;

  /// The four standard stages, from a single centre picture up to a
  /// picture, a dot on a ring and outline shapes around it.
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

  /// How many stages there are; the last stage number.
  int get stageCount => stages.length;

  /// The nearest whole number of frames, at least one, for showing
  /// something for [ms] milliseconds when frames come every [interval].
  static int framesFor(double ms, Duration interval) {
    final frameMs = interval.inMicroseconds / 1000;
    if (!(frameMs > 0)) return max(1, (ms / msPer60HzFrame).round());
    return max(1, (ms / frameMs).round());
  }

  /// Every reason this configuration cannot work; empty when it is valid.
  List<String> problems() => [
    if (!(minMs > 0)) 'minMs must be above 0',
    if (!(maxMs >= minMs)) 'maxMs must not be below minMs',
    if (!(startMs >= minMs && startMs <= maxMs))
      'startMs must be between minMs and maxMs',
    if (!(initialStepMs > 0)) 'initialStepMs must be above 0',
    if (!(stepMs > 0)) 'stepMs must be above 0',
    if (largeStepReversals < 0) 'largeStepReversals must not be negative',
    if (correctToStepDown < 1) 'correctToStepDown must be at least 1',
    if (thresholdReversals < 1) 'thresholdReversals must be at least 1',
    if (!(resumeMarginMs >= 0)) 'resumeMarginMs must not be negative',
    if (!(advanceAtOrBelowMs >= minMs && advanceAtOrBelowMs <= maxMs))
      'advanceAtOrBelowMs must be between minMs and maxMs',
    if (reversalsToAdvance < 1) 'reversalsToAdvance must be at least 1',
    if (errorsAtCeilingToStepBack < 1)
      'errorsAtCeilingToStepBack must be at least 1',
    if (!(maskMs > 0)) 'maskMs must be above 0',
    if (!(droppedFrameFactor > 1)) 'droppedFrameFactor must be above 1',
    if (!(lateRasterFactor > 1)) 'lateRasterFactor must be above 1',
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

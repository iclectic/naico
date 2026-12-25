import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import 'speed_config.dart';

/// A picture that can appear in the middle of the speed exercise.
///
/// Every picture has a plain text [label], shown on its answer button so
/// nobody has to recognise an icon on its own.
class SpeedPicture {
  /// Creates a picture with a stable [id], a text [label] and an [icon].
  const SpeedPicture(this.id, this.label, this.icon);

  /// A stable name for the picture, used when trials are saved, such as
  /// `star_filled`.
  final String id;

  /// The plain text name shown on the answer button, such as "Filled star".
  final String label;

  /// The icon drawn for the picture.
  final IconData icon;

  /// Clearly different everyday pictures, for the easier stages.
  static const distinct = [
    SpeedPicture('flower', 'Flower', Icons.local_florist),
    SpeedPicture('cup', 'Cup', Icons.local_cafe),
    SpeedPicture('key', 'Key', Icons.vpn_key),
    SpeedPicture('umbrella', 'Umbrella', Icons.umbrella),
    SpeedPicture('bell', 'Bell', Icons.notifications),
    SpeedPicture('leaf', 'Leaf', Icons.eco),
    SpeedPicture('house', 'House', Icons.home),
  ];

  /// Pairs that look alike, for the harder stages. Each pair differs only
  /// in whether the shape is filled.
  static const similarPairs = [
    [
      SpeedPicture('star_filled', 'Filled star', Icons.star),
      SpeedPicture('star_outline', 'Outline star', Icons.star_border),
    ],
    [
      SpeedPicture('heart_filled', 'Filled heart', Icons.favorite),
      SpeedPicture('heart_outline', 'Outline heart', Icons.favorite_border),
    ],
    [
      SpeedPicture('circle_filled', 'Filled circle', Icons.circle),
      SpeedPicture('circle_outline', 'Outline circle', Icons.circle_outlined),
    ],
    [
      SpeedPicture('square_filled', 'Filled square', Icons.square),
      SpeedPicture('square_outline', 'Outline square', Icons.crop_square),
    ],
  ];

  /// Every picture in [distinct] and [similarPairs], keyed by [id].
  static final Map<String, SpeedPicture> byId = {
    for (final p in distinct) p.id: p,
    for (final pair in similarPairs)
      for (final p in pair) p.id: p,
  };
}

/// Names of the eight places around the ring, clockwise from the top.
const speedPositionNames = [
  'Top',
  'Top right',
  'Right',
  'Bottom right',
  'Bottom',
  'Bottom left',
  'Left',
  'Top left',
];

/// One presentation of the speed exercise and the person's answers.
class SpeedTrial {
  /// Creates a trial. Usually made with [SpeedTrial.generate], or rebuilt
  /// with [fromJson]. [options] is copied and cannot be changed afterwards.
  SpeedTrial({
    required this.stage,
    required this.centre,
    required List<SpeedPicture> options,
    required this.outerPosition,
    required this.distractors,
    required this.displayMs,
    this.displayFrames,
    this.frameInterval,
    this.measuredFrames,
    this.measuredDuration,
    this.droppedFrames = false,
    this.lateRaster = false,
    this.centreAnswer,
    this.positionAnswer,
  }) : options = List.unmodifiable(options);

  /// Builds a new random trial for [stage] at [displayMs].
  factory SpeedTrial.generate({
    required int stage,
    required SpeedStage stageConfig,
    required double displayMs,
    required Random random,
  }) {
    final List<SpeedPicture> options;
    if (stageConfig.similarPictures) {
      final pair = SpeedPicture
          .similarPairs[random.nextInt(SpeedPicture.similarPairs.length)];
      options = [...pair]..shuffle(random);
    } else {
      final pool = [...SpeedPicture.distinct]..shuffle(random);
      options = pool.take(2).toList();
    }
    return SpeedTrial(
      stage: stage,
      centre: options[random.nextInt(options.length)],
      options: options,
      outerPosition: stageConfig.outerTarget ? random.nextInt(8) : null,
      distractors: stageConfig.outerTarget && stageConfig.distractors,
      displayMs: displayMs,
    );
  }

  /// Stage number, from 1.
  final int stage;

  /// The picture shown in the middle.
  final SpeedPicture centre;

  /// The choices offered afterwards, in the order shown. Includes [centre].
  final List<SpeedPicture> options;

  /// Where the dot was, 0 to 7 clockwise from the top (see
  /// [speedPositionNames]); null at stages without a dot.
  final int? outerPosition;

  /// Whether outline shapes were drawn around the ring as well.
  final bool distractors;

  /// How long, in milliseconds, the pictures were meant to be shown for.
  final double displayMs;

  /// Whole frames the pictures were shown for: [displayMs] at the measured
  /// [frameInterval], at least one. Set when the trial is presented.
  int? displayFrames;

  /// Time between frames, measured on the device just before the trial.
  Duration? frameInterval;

  /// Frames they were actually shown for, estimated from frame timestamps.
  int? measuredFrames;

  /// Time from the first frame with the pictures to the first frame with
  /// the mask.
  Duration? measuredDuration;

  /// Whether any frame took noticeably longer than expected while the
  /// pictures were showing, or one of their frames was drawn late (see
  /// [lateRaster]). Such a trial is shown again and not scored.
  bool droppedFrames;

  /// Whether the platform reported that a picture frame finished drawing
  /// late, so it probably reached the screen late.
  bool lateRaster;

  /// The picture the person chose.
  SpeedPicture? centreAnswer;

  /// The place the person chose, or null at stages without a dot.
  int? positionAnswer;

  /// Whether the chosen picture is the one shown in the middle.
  bool get centreCorrect => centreAnswer?.id == centre.id;

  /// Whether the chosen place matches the dot. Always true at stages
  /// without a dot.
  bool get positionCorrect =>
      outerPosition == null || positionAnswer == outerPosition;

  /// Both questions answered correctly.
  bool get correct => centreCorrect && positionCorrect;

  /// A copy with no measurements or answers, for showing the same
  /// pictures again.
  SpeedTrial fresh() => SpeedTrial(
    stage: stage,
    centre: centre,
    options: options,
    outerPosition: outerPosition,
    distractors: distractors,
    displayMs: displayMs,
  );

  /// As a generic [Trial]: condition `stage_<n>`, no reaction time (the
  /// questions are untimed) and the details in [Trial.data].
  Trial toTrial() =>
      Trial(correct: correct, condition: 'stage_$stage', data: toJson());

  /// The trial as a JSON-encodable map, with durations in milliseconds and
  /// pictures by [SpeedPicture.id].
  Map<String, Object?> toJson() => {
    'stage': stage,
    'centre': centre.id,
    'options': [for (final o in options) o.id],
    'outerPosition': outerPosition,
    'distractors': distractors,
    'displayMs': displayMs,
    'displayFrames': displayFrames,
    'frameIntervalMs': _ms(frameInterval),
    'measuredFrames': measuredFrames,
    'measuredMs': _ms(measuredDuration),
    'droppedFrames': droppedFrames,
    'lateRaster': lateRaster,
    'centreAnswer': centreAnswer?.id,
    'positionAnswer': positionAnswer,
    'correct': correct,
  };

  static double? _ms(Duration? d) => switch (d) {
    final d? => d.inMicroseconds / 1000,
    null => null,
  };

  static Duration? _duration(Object? ms) => switch (ms) {
    final num ms => Duration(microseconds: (ms * 1000).round()),
    _ => null,
  };

  /// Rebuilds a trial saved with [toJson]. Returns null if it names a
  /// picture this version does not know.
  ///
  /// Trials saved before display times were kept in milliseconds have only
  /// `displayFrames`, counted at 60 Hz; their [displayMs] is worked out
  /// from that.
  static SpeedTrial? fromJson(Map<String, Object?> json) {
    SpeedPicture? pic(Object? id) => SpeedPicture.byId[id];
    final centre = pic(json['centre']);
    final options = [for (final o in json['options']! as List<Object?>) pic(o)];
    if (centre == null || options.contains(null)) return null;
    final frames = json['displayFrames'] as int?;
    final displayMs =
        (json['displayMs'] as num?)?.toDouble() ?? frames! * msPer60HzFrame;
    return SpeedTrial(
      stage: json['stage']! as int,
      centre: centre,
      options: options.cast<SpeedPicture>(),
      outerPosition: json['outerPosition'] as int?,
      distractors: json['distractors'] as bool? ?? false,
      displayMs: displayMs,
      displayFrames: frames,
      frameInterval: _duration(json['frameIntervalMs']),
      measuredFrames: json['measuredFrames'] as int?,
      measuredDuration: _duration(json['measuredMs']),
      droppedFrames: json['droppedFrames'] as bool? ?? false,
      lateRaster: json['lateRaster'] as bool? ?? false,
      centreAnswer: pic(json['centreAnswer']),
      positionAnswer: json['positionAnswer'] as int?,
    );
  }
}

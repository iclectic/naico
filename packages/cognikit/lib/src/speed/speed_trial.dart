import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import 'speed_config.dart';

/// A picture that can appear in the middle of the speed exercise.
///
/// Every picture has a plain text [label], shown on its answer button so
/// nobody has to recognise an icon on its own.
class SpeedPicture {
  const SpeedPicture(this.id, this.label, this.icon);

  final String id;
  final String label;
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
  SpeedTrial({
    required this.stage,
    required this.centre,
    required List<SpeedPicture> options,
    required this.outerPosition,
    required this.distractors,
    required this.displayFrames,
    this.measuredFrames,
    this.measuredDuration,
    this.droppedFrames = false,
    this.centreAnswer,
    this.positionAnswer,
  }) : options = List.unmodifiable(options);

  /// Builds a new random trial for [stage] at [displayFrames].
  factory SpeedTrial.generate({
    required int stage,
    required SpeedStage stageConfig,
    required int displayFrames,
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
      displayFrames: displayFrames,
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

  /// Frames the pictures were meant to be shown for.
  final int displayFrames;

  /// Frames they were actually shown for, estimated from frame timestamps.
  int? measuredFrames;

  /// Time from the first frame with the pictures to the first frame with
  /// the mask.
  Duration? measuredDuration;

  /// Whether any frame took noticeably longer than expected while the
  /// pictures were showing. Such a trial is shown again and not scored.
  bool droppedFrames;

  /// The picture the person chose.
  SpeedPicture? centreAnswer;

  /// The place the person chose, or null at stages without a dot.
  int? positionAnswer;

  bool get centreCorrect => centreAnswer?.id == centre.id;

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
    displayFrames: displayFrames,
  );

  /// As a generic [Trial]: condition `stage_<n>`, no reaction time (the
  /// questions are untimed) and the details in [Trial.data].
  Trial toTrial() =>
      Trial(correct: correct, condition: 'stage_$stage', data: toJson());

  Map<String, Object?> toJson() => {
    'stage': stage,
    'centre': centre.id,
    'options': [for (final o in options) o.id],
    'outerPosition': outerPosition,
    'distractors': distractors,
    'displayFrames': displayFrames,
    'measuredFrames': measuredFrames,
    'measuredMs': switch (measuredDuration) {
      final d? => d.inMicroseconds / 1000,
      null => null,
    },
    'droppedFrames': droppedFrames,
    'centreAnswer': centreAnswer?.id,
    'positionAnswer': positionAnswer,
    'correct': correct,
  };

  /// Rebuilds a trial saved with [toJson]. Returns null if it names a
  /// picture this version does not know.
  static SpeedTrial? fromJson(Map<String, Object?> json) {
    SpeedPicture? pic(Object? id) => SpeedPicture.byId[id];
    final centre = pic(json['centre']);
    final options = [for (final o in json['options']! as List<Object?>) pic(o)];
    if (centre == null || options.contains(null)) return null;
    final ms = json['measuredMs'] as num?;
    return SpeedTrial(
      stage: json['stage']! as int,
      centre: centre,
      options: options.cast<SpeedPicture>(),
      outerPosition: json['outerPosition'] as int?,
      distractors: json['distractors'] as bool? ?? false,
      displayFrames: json['displayFrames']! as int,
      measuredFrames: json['measuredFrames'] as int?,
      measuredDuration: ms == null
          ? null
          : Duration(microseconds: (ms * 1000).round()),
      droppedFrames: json['droppedFrames'] as bool? ?? false,
      centreAnswer: pic(json['centreAnswer']),
      positionAnswer: json['positionAnswer'] as int?,
    );
  }
}

import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../memory_lane/memory_lane_game.dart';
import '../recall_cards/recall_cards_screen.dart';
import '../../data/progress_store.dart';
import '../challenges/todays_challenge.dart';
import '../speed/quick_look_game.dart';
import '../stories/story_recall_game.dart';

/// How a game's sessions turn into one number for the Trends screen.
class GameMetric {
  const GameMetric({
    required this.label,
    required this.score,
    required this.higherIsBetter,
    required this.format,
  });

  final String label;
  final double? Function(TaskSession) score;
  final bool higherIsBetter;
  final String Function(double) format;

  /// [score] of [session], worked out once per session and metric: the
  /// Progress tab asks for every session's score on each rebuild, and some
  /// scores (Quick Look's level) read every trial's details.
  ///
  /// Sessions never change once saved, so a score never goes stale.
  double? scoreOf(TaskSession session) {
    final scores = _scores[this] ??= Expando();
    final known = scores[session];
    if (known != null) return known == _noScore ? null : known as double;
    final score = this.score(session);
    scores[session] = score ?? _noScore;
    return score;
  }
}

/// Scores already worked out, by metric and then by session.
final _scores = <GameMetric, Expando<Object>>{};

/// Stands for "no score" in [_scores], which cannot hold null.
const _noScore = Object();

/// Everything the app knows about one game.
class GameInfo {
  const GameInfo({
    required this.taskId,
    required this.title,
    required this.description,
    required this.icon,
    required this.skill,
    required this.metric,
    this.inExercises = true,
    this.inProgress = true,
  });

  final String taskId;
  final String title;
  final String description;
  final IconData icon;
  final String skill;
  final GameMetric metric;

  /// Listed on the Exercises tab. The four challenges are reached through
  /// Today's challenge instead.
  final bool inExercises;

  /// Shown on the Progress tab. Today's challenge has no results of its
  /// own: each challenge's sessions are shown under its own name.
  final bool inProgress;

  /// Can only be followed by sight, so it is hidden while a screen reader
  /// is on (see docs/decisions/colour-words-screen-readers.md).
  bool get visualOnly => visualOnlyTaskIds.contains(taskId);
}

/// Exercises that cannot be done by ear. Colour Words is spoken as "the
/// word red in blue ink", which gives the answer away; Quick Look shows a
/// picture for a fraction of a second; Quick Reactions waits for a circle
/// to appear.
const visualOnlyTaskIds = {
  QuickLookGame.taskId,
  ReactionTimeTask.taskId,
  StroopTask.taskId,
};

/// Shown on Exercises while a screen reader is on, in place of the
/// exercises it hides.
const visualOnlyNote =
    'Quick Look, Quick Reactions and Colour Words are hidden while a screen '
    'reader is on, because they are about what you see.';

/// Whether [game] was done today. Today's challenge counts any of the
/// rotating challenges, since each saves under its own name.
bool playedToday(ProgressStore progress, GameInfo game) =>
    game.taskId == TodaysChallenge.taskId
    ? ChallengeKind.values.any((k) => progress.playedToday(k.taskId))
    : progress.playedToday(game.taskId);

GameInfo? gameById(String taskId) {
  for (final g in gameCatalog) {
    if (g.taskId == taskId) return g;
  }
  return null;
}

/// How Progress names one of Today's challenges, so it reads as part of
/// the challenge on Exercises: "Today's challenge: everyday maths".
String challengeTitle(ChallengeKind kind) =>
    'Today\'s challenge: ${kind.title.toLowerCase()}';

String _percent(double v) => '${(v * 100).round()}%';

/// A time kept in milliseconds, shown in seconds in plain words.
String _seconds(double ms) => plainSeconds(ms);

/// A switch cost. It can come out below zero by chance (the changed box
/// answered a little faster), which means no extra time.
String _switchCost(double v) => v.round() <= 0 ? 'No extra time' : _seconds(v);
String _level(double v) => '${v.round()}';

final gameCatalog = <GameInfo>[
  GameInfo(
    taskId: MemoryLaneGame.taskId,
    title: 'Memory Lane',
    description: 'Who, where and when: questions about your family photos.',
    icon: Icons.photo_album_rounded,
    skill: 'Memory',
    metric: GameMetric(
      label: 'Answers remembered',
      score: (s) => s.accuracy,
      higherIsBetter: true,
      format: _percent,
    ),
  ),
  GameInfo(
    taskId: StoryRecallGame.taskId,
    title: 'Story Recall',
    description: 'Remember details from stories you told on earlier days.',
    icon: Icons.auto_stories_rounded,
    skill: 'Memory over time',
    metric: GameMetric(
      label: 'Details remembered',
      score: (s) => s.accuracy,
      higherIsBetter: true,
      format: _percent,
    ),
  ),
  GameInfo(
    taskId: QuickLookGame.taskId,
    title: 'Quick Look',
    description:
        'See a picture for a moment, then say what it was and where the dot '
        'appeared.',
    icon: Icons.visibility_rounded,
    skill: 'Speed and attention',
    metric: GameMetric(
      label: 'Level reached',
      score: quickLookLevel,
      higherIsBetter: true,
      format: _level,
    ),
  ),
  GameInfo(
    taskId: ReactionTimeTask.taskId,
    title: 'Quick Reactions',
    description: 'Tap as soon as the circle appears.',
    icon: Icons.touch_app_rounded,
    skill: 'Speed',
    metric: GameMetric(
      label: 'Typical reaction time',
      score: medianReactionTimeMs,
      higherIsBetter: false,
      format: _seconds,
    ),
  ),
  GameInfo(
    taskId: StroopTask.taskId,
    title: 'Colour Words',
    description: 'Name the ink colour, not the word.',
    icon: Icons.palette_rounded,
    skill: 'Focus',
    metric: GameMetric(
      label: 'Time per right answer',
      score: inverseEfficiencyMs,
      higherIsBetter: false,
      format: _seconds,
    ),
  ),
  GameInfo(
    taskId: NBackTask.taskId,
    title: 'Remember the Letter',
    description: 'Spot when a letter repeats.',
    icon: Icons.abc_rounded,
    skill: 'Working memory',
    metric: GameMetric(
      label: 'Correct judgements',
      score: (s) => s.accuracy,
      higherIsBetter: true,
      format: _percent,
    ),
  ),
  GameInfo(
    taskId: RecallCardsScreen.taskId,
    title: 'Recall cards',
    description:
        'Try to remember a face, a place or a story, then see the answer.',
    icon: Icons.style_rounded,
    skill: 'Memory over time',
    metric: GameMetric(
      label: 'Cards you got',
      score: (s) => s.accuracy,
      higherIsBetter: true,
      format: _percent,
    ),
  ),
  GameInfo(
    taskId: TodaysChallenge.taskId,
    title: 'Today\'s challenge',
    description:
        'A different short puzzle each day: everyday maths, patterns, '
        'words or switching.',
    icon: Icons.casino_rounded,
    skill: 'Thinking',
    inProgress: false,
    metric: GameMetric(
      label: 'Answers right',
      score: (s) => s.accuracy,
      higherIsBetter: true,
      format: _percent,
    ),
  ),
  for (final kind in [
    ChallengeKind.maths,
    ChallengeKind.patterns,
    ChallengeKind.words,
  ])
    GameInfo(
      taskId: kind.taskId,
      title: challengeTitle(kind),
      description: 'Part of Today\'s challenge.',
      icon: Icons.casino_rounded,
      skill: 'Thinking',
      inExercises: false,
      metric: GameMetric(
        label: 'Answers right',
        score: (s) => s.accuracy,
        higherIsBetter: true,
        format: _percent,
      ),
    ),
  GameInfo(
    taskId: ChallengeKind.switching.taskId,
    title: challengeTitle(ChallengeKind.switching),
    description: 'Part of Today\'s challenge.',
    icon: Icons.casino_rounded,
    skill: 'Thinking',
    inExercises: false,
    metric: GameMetric(
      label: 'Extra time when the box changes',
      score: switchCostMs,
      higherIsBetter: false,
      format: _switchCost,
    ),
  ),
];

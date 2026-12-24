import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../challenges/todays_challenge.dart';
import '../memory_lane/memory_lane_game.dart';
import '../recall_cards/recall_cards_screen.dart';
import '../speed/quick_look_game.dart';
import '../stories/story_recall_game.dart';
import 'game_catalog.dart';

/// Builds the widget for one exercise.
///
/// [onComplete] receives the finished session; the caller saves it. Recall
/// cards save their own session, and Quick Look may end with nothing to
/// save; both call [onSelfSavedDone] when the person is ready to move on
/// (by default they close their page).
Widget buildExercise(
  BuildContext context,
  GameInfo game, {
  required ValueChanged<TaskSession> onComplete,
  VoidCallback? onSelfSavedDone,
}) {
  final scope = AppScope.of(context);
  // Set from the Settings screen or the phone's own setting.
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return switch (game.taskId) {
    MemoryLaneGame.taskId => MemoryLaneGame(
      memories: scope.memories.active,
      onComplete: onComplete,
      onSkip: onSelfSavedDone,
    ),
    StoryRecallGame.taskId => StoryRecallGame(
      stories: scope.stories.stories,
      memories: scope.memories.active,
      onComplete: onComplete,
      onSkip: onSelfSavedDone,
    ),
    QuickLookGame.taskId => QuickLookGame(
      store: scope.store,
      onComplete: onComplete,
      onSkip: onSelfSavedDone,
    ),
    ReactionTimeTask.taskId => ReactionTimeTask(
      onComplete: onComplete,
      reduceMotion: reduceMotion,
    ),
    StroopTask.taskId => StroopTask(
      onComplete: onComplete,
      reduceMotion: reduceMotion,
    ),
    NBackTask.taskId => NBackTask(
      onComplete: onComplete,
      reduceMotion: reduceMotion,
    ),
    // Shows its own end screen and saves its own session.
    RecallCardsScreen.taskId => RecallCardsScreen(onDone: onSelfSavedDone),
    TodaysChallenge.taskId => TodaysChallenge(
      store: scope.store,
      onComplete: onComplete,
    ),
    final id when ChallengeKind.fromTaskId(id) != null => TodaysChallenge(
      store: scope.store,
      onComplete: onComplete,
      kind: ChallengeKind.fromTaskId(id),
    ),
    _ => Center(child: Text('Unknown game ${game.taskId}')),
  };
}

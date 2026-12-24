import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/features/games/game_catalog.dart';
import 'package:kinfold/features/speed/quick_look_game.dart';

import 'app_test.dart' show openGame, pumpApp;

TaskSession _session(List<(int stage, int frames)> trials) => TaskSession(
  taskId: QuickLookGame.taskId,
  domain: CognitiveDomain.processingSpeed,
  startedAt: DateTime(2026, 12, 24),
  trials: [
    for (final (stage, frames) in trials)
      Trial(
        correct: true,
        condition: 'stage_$stage',
        data: {
          'stage': stage,
          'centre': SpeedPicture.distinct.first.id,
          'options': [
            SpeedPicture.distinct.first.id,
            SpeedPicture.distinct.last.id,
          ],
          'distractors': false,
          'displayFrames': frames,
        },
      ),
  ],
);

void main() {
  test('level rises with shorter display times and higher stages', () {
    const config = SpeedConfig();
    final slowest = quickLookLevel(_session([(1, config.maxFrames)]))!;
    final faster = quickLookLevel(_session([(1, 10)]))!;
    final nextStage = quickLookLevel(_session([(2, config.maxFrames)]))!;
    expect(slowest, 1);
    expect(faster, greaterThan(slowest));
    expect(nextStage, greaterThan(quickLookLevel(_session([(1, 1)]))!));
    // The last trial of the session decides the level.
    expect(quickLookLevel(_session([(1, 5), (1, 20)])), 11);
  });

  test('sessions without usable trials have no level', () {
    expect(quickLookLevel(_session([])), isNull);
    final odd = TaskSession(
      taskId: QuickLookGame.taskId,
      domain: CognitiveDomain.processingSpeed,
      startedAt: DateTime(2026, 12, 24),
      trials: const [
        Trial(correct: true, data: {'stage': 'one'}),
        Trial(correct: true),
      ],
    );
    expect(quickLookLevel(odd), isNull);
  });

  test('saved difficulty is read back, and bad data is ignored', () {
    final state = SpeedStaircaseState.initial(const SpeedConfig());
    final store = InMemoryStore({
      QuickLookGame.stateKey: jsonEncode(state.toJson()),
    });
    expect(QuickLookGame.savedState(store)?.displayFrames, state.displayFrames);
    expect(QuickLookGame.savedState(InMemoryStore()), isNull);
    expect(
      QuickLookGame.savedState(
        InMemoryStore({QuickLookGame.stateKey: 'not json'}),
      ),
      isNull,
    );
  });

  test('Quick Look is in the catalogue and leads the speed exercises', () {
    final ids = gameCatalog.map((g) => g.taskId).toList();
    expect(ids, contains(QuickLookGame.taskId));
    expect(
      ids.indexOf(QuickLookGame.taskId),
      lessThan(ids.indexOf(ReactionTimeTask.taskId)),
    );
  });

  testWidgets('Quick Look opens from Exercises', (tester) async {
    await pumpApp(tester);
    await openGame(tester, 'Quick Look');
    expect(find.text('Start'), findsOneWidget);
    expect(find.textContaining('KINFOLD'), findsNothing);
  });
}

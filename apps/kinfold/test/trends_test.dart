import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show pumpApp;

void main() {
  testWidgets('a new user sees one Not tried yet card, not empty charts', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Not tried yet'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('Quick Look, '), findsOneWidget);
    expect(find.text('Not played yet.'), findsNothing);
  });

  testWidgets('played exercises get their own card, others are listed', (
    tester,
  ) async {
    final progress = ProgressStore(
      initial: [
        TaskSession(
          taskId: StroopTask.taskId,
          domain: CognitiveDomain.executiveFunction,
          startedAt: DateTime.now(),
          trials: [
            for (final c in ['congruent', 'incongruent'])
              Trial(
                correct: true,
                reactionTime: const Duration(milliseconds: 800),
                condition: c,
              ),
          ],
        ),
      ],
    );
    await pumpApp(tester, progress: progress);
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Not tried yet'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    final untried = tester
        .widget<Text>(find.textContaining('Results appear here'))
        .data!;
    expect(untried, isNot(contains('Colour Words')));
    expect(untried, contains('Quick Look'));
  });
}

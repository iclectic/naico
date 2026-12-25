import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/features/trends/trends_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'app_test.dart' show pumpApp;

void main() {
  group('comparableSessions', () {
    TaskSession session(int day, {bool spoken = false}) => TaskSession(
      taskId: StroopTask.taskId,
      domain: CognitiveDomain.executiveFunction,
      startedAt: DateTime(2026, 12, day),
      trials: [
        Trial(
          correct: true,
          reactionTime: const Duration(milliseconds: 800),
          condition: 'congruent',
          data: spoken ? {screenReaderTrialKey: true} : null,
        ),
      ],
    );

    test('without a screen reader, all sessions are compared', () {
      final all = [session(1), session(2), session(3)];
      expect(comparableSessions(all), all);
    });

    test('only sessions run the same way as the latest are compared', () {
      final a = session(1), b = session(2, spoken: true), c = session(3);
      expect(comparableSessions([a, b, c]), [a, c]);
      final d = session(4, spoken: true);
      expect(comparableSessions([a, b, c, d]), [b, d]);
      expect(comparableSessions(const []), isEmpty);
    });
  });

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

  testWidgets('times on a trend card are in seconds, with the chart '
      'explained in plain words', (tester) async {
    final progress = ProgressStore(
      initial: [
        for (final (day, ms) in [
          (1, 1032),
          (2, 1046),
          (3, 1010),
          (4, 980),
          (5, 950),
          (6, 940),
        ])
          TaskSession(
            taskId: ReactionTimeTask.taskId,
            domain: CognitiveDomain.processingSpeed,
            startedAt: DateTime(2026, 12, day),
            trials: [
              Trial(correct: true, reactionTime: Duration(milliseconds: ms)),
            ],
          ),
      ],
    );
    await pumpApp(tester, progress: progress);
    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    final explained = find.textContaining('Higher on the line means quicker.');
    await tester.scrollUntilVisible(
      explained,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(explained, findsOneWidget);
    expect(
      find.text('When you started: about 1 second. Recently: about 1 second.'),
      findsOneWidget,
    );
    expect(find.textContaining(' ms'), findsNothing);
    expect(find.textContaining('Lower is better'), findsNothing);
  });

  group('results going down get the same calm words, and nothing else', () {
    Future<String> cardFor(WidgetTester tester, List<int> ms) async {
      final progress = ProgressStore(
        initial: [
          for (final (i, time) in ms.indexed)
            TaskSession(
              taskId: ReactionTimeTask.taskId,
              domain: CognitiveDomain.processingSpeed,
              startedAt: DateTime(2026, 12, i + 1),
              trials: [
                Trial(
                  correct: true,
                  reactionTime: Duration(milliseconds: time),
                ),
              ],
            ),
        ],
      );
      await pumpApp(tester, progress: progress);
      await tester.tap(find.text('Progress'));
      await tester.pumpAndSettle();
      final heading = find.text('Quick Reactions');
      await tester.scrollUntilVisible(
        heading,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      return tester
          .widgetList<Text>(
            find.descendant(
              of: find.ancestor(of: heading, matching: find.byType(Card)),
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data ?? '')
          .join(' ');
    }

    const calm =
        'Scores go up and down with sleep, stress, screen size and time of '
        'day.';

    testWidgets('slower than at the start', (tester) async {
      final card = await cardFor(tester, [700, 720, 690, 1100, 1150, 1200]);
      expect(card, contains(calm));
      expect(card, isNot(contains('improving')));
      for (final word in ['worse', 'decline', 'doctor', 'GP', 'memory']) {
        expect(card, isNot(contains(word)), reason: word);
      }
    });

    testWidgets('quicker than at the start', (tester) async {
      final card = await cardFor(tester, [1200, 1150, 1100, 700, 720, 690]);
      expect(card, contains('This shows you are improving at this exercise.'));
      expect(card, isNot(contains(calm)));
    });
  });
}

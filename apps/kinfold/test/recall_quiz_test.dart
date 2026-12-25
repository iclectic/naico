import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/features/recall/recall_quiz.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('time away from the app is not counted as answer time', (
    tester,
  ) async {
    TaskSession? result;
    // Wall time for the whole test. The quiz's own clock starts inside it
    // and must leave out the time away, however slow the machine is.
    final wall = Stopwatch()..start();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecallQuizView<String>(
            taskId: 'test',
            domain: CognitiveDomain.episodicMemory,
            questions: const [
              RecallQuestion(
                source: 'x',
                kind: 'who',
                prompt: 'Who?',
                options: ['Ada', 'Grace'],
                answer: 'Ada',
              ),
            ],
            onComplete: (s) => result = s,
            revealBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      ),
    );

    const away = Duration(milliseconds: 800);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    // The answer clock is a real stopwatch, so wait in real time.
    await tester.runAsync(() => Future<void>.delayed(away));
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }

    await tester.tap(find.text('Ada'));
    await tester.pump();
    await tester.tap(find.text('Finish'));
    await tester.pump();

    wall.stop();
    expect(result!.trials.single.correct, isTrue);
    expect(
      result!.trials.single.reactionTime,
      lessThanOrEqualTo(wall.elapsed - away),
    );
  });

  testWidgets('pressing Finish twice reports the session once', (tester) async {
    final sessions = <TaskSession>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecallQuizView<String>(
            taskId: 'test',
            domain: CognitiveDomain.episodicMemory,
            questions: const [
              RecallQuestion(
                source: 'x',
                kind: 'who',
                prompt: 'Who?',
                options: ['Ada', 'Grace'],
                answer: 'Ada',
              ),
            ],
            onComplete: sessions.add,
            revealBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Grace'));
    await tester.pump();
    await tester.tap(find.text('Finish'));
    await tester.pump();
    await tester.tap(find.text('Finish'));
    await tester.pump();
    expect(sessions, hasLength(1));
  });
}

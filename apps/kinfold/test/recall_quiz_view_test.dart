import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/features/recall/recall_quiz.dart';
import 'package:material_ui/material_ui.dart';

const _questions = [
  RecallQuestion<String>(
    source: 'first',
    kind: 'who',
    prompt: 'Who was there?',
    options: ['Grace', 'Samuel', 'Amara'],
    answer: 'Samuel',
  ),
  RecallQuestion<String>(
    source: 'second',
    kind: 'where',
    prompt: 'Where was it?',
    options: ['Lagos', 'Leeds'],
    answer: 'Leeds',
  ),
];

Future<List<TaskSession>> _pump(
  WidgetTester tester, {
  List<RecallQuestion<String>> questions = _questions,
  double textScale = 1,
}) async {
  final sessions = <TaskSession>[];
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: RecallQuizView<String>(
          taskId: 'recall_test',
          domain: CognitiveDomain.episodicMemory,
          questions: questions,
          onComplete: sessions.add,
          emptyMessage: 'Nothing here',
          headerBuilder: (context, q) => Text('Header ${q.source}'),
          revealBuilder: (context, q, correct) => RevealCard(
            headline: correct ? 'Right: ${q.source}' : 'Wrong: ${q.source}',
            body: 'Body ${q.source}',
            footer: 'Footer ${q.source}',
          ),
        ),
      ),
    ),
  );
  return sessions;
}

Finder _option(String label) => find.widgetWithText(OutlinedButton, label);

void main() {
  testWidgets('shows the empty message when there are no questions', (
    tester,
  ) async {
    final sessions = await _pump(tester, questions: const []);
    expect(find.text('Nothing here'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(sessions, isEmpty);
  });

  testWidgets('a correct answer reveals the story and moves on', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Header first'), findsOneWidget);
    expect(find.text('Who was there?'), findsOneWidget);
    expect(find.text('Next'), findsNothing);

    await tester.tap(_option('Samuel'));
    await tester.pump();
    expect(find.text('Right: first'), findsOneWidget);
    expect(find.text('Footer first'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.info), findsNothing);

    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('Where was it?'), findsOneWidget);
    expect(find.text('Right: first'), findsNothing);
  });

  testWidgets('a wrong answer marks both the choice and the right answer', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(_option('Grace'));
    await tester.pump();
    expect(find.text('Wrong: first'), findsOneWidget);
    expect(
      find.descendant(
        of: _option('Samuel'),
        matching: find.byIcon(Icons.check_circle),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _option('Grace'), matching: find.byIcon(Icons.info)),
      findsOneWidget,
    );
  });

  for (final (scale, size) in [(1.0, 28.0), (2.0, 42.0)]) {
    testWidgets('the marks beside answers grow with the text: $size at '
        '${(scale * 100).round()}%', (tester) async {
      await _pump(tester, textScale: scale);
      await tester.tap(_option('Grace'));
      await tester.pump();
      for (final icon in [Icons.check_circle, Icons.info]) {
        expect(tester.getSize(find.byIcon(icon)).width, size);
      }
    });
  }

  testWidgets('only the first answer to a question counts', (tester) async {
    final sessions = await _pump(tester);
    await tester.tap(_option('Grace'));
    await tester.pump();
    // Changing one's mind after the reveal does nothing.
    await tester.tap(_option('Samuel'));
    await tester.pump();
    expect(find.text('Wrong: first'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.tap(_option('Leeds'));
    await tester.pump();
    expect(find.text('Finish'), findsOneWidget);
    await tester.tap(find.text('Finish'));
    await tester.pump();

    final session = sessions.single;
    expect(session.taskId, 'recall_test');
    expect(session.domain, CognitiveDomain.episodicMemory);
    expect(session.trials.map((t) => t.correct), [false, true]);
    expect(session.trials.map((t) => t.condition), ['who', 'where']);
    expect(session.trials.every((t) => t.reactionTime != null), isTrue);
  });

  testWidgets('tapping Finish twice reports the session once', (tester) async {
    final sessions = await _pump(tester, questions: [_questions.first]);
    await tester.tap(_option('Samuel'));
    await tester.pump();
    await tester.tap(find.text('Finish'));
    await tester.pump();
    await tester.tap(find.text('Finish'));
    await tester.pump();
    expect(sessions, hasLength(1));
  });
}

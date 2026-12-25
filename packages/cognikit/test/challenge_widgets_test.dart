import 'dart:math';

import 'package:cognikit/cognikit.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Always asks the same picture question, whose right answer is a large
/// blue arrow pointing left.
class _ArrowGenerator implements ChallengeGenerator {
  @override
  int get maxLevel => 3;

  @override
  ChallengeQuestion next(int level) {
    const answer = ShapeFigure(
      kind: ShapeKind.arrow,
      colour: ShapeColour.blue,
      size: ShapeSize.large,
      turns: 3,
    );
    final figures = [
      answer,
      answer.copyWith(turns: 0),
      answer.copyWith(colour: ShapeColour.orange),
      answer.copyWith(size: ShapeSize.small),
    ];
    String cap(String s) => s[0].toUpperCase() + s.substring(1);
    return ChallengeQuestion(
      kind: 'shapes_arrow_turns',
      level: level,
      prompt: 'Which picture comes next?',
      options: [for (final f in figures) cap(f.label)],
      correctIndex: 0,
      answerInSentence: answer.label,
      sequence: [
        for (var t = 0; t < 5; t++) answer.copyWith(turns: (t * 3) % 4),
      ],
      optionFigures: figures,
    );
  }
}

/// Hosts [task] on a 390 by 844 phone screen with text at [scale].
Future<void> _pump(WidgetTester tester, Widget task, {double scale = 1}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: SafeArea(child: task)),
    ),
  );
}

Future<void> _tapShown(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _lifecycle(WidgetTester tester, List<AppLifecycleState> s) async {
  for (final state in s) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
}

const _leave = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _return = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

/// Checks the text found by [finder] is laid out in full: its box is tall
/// enough for all its lines, and lies inside [parent] and the screen.
void _expectFullyShown(WidgetTester tester, Finder finder, Finder parent) {
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  expect(
    paragraph.getMinIntrinsicHeight(paragraph.size.width),
    lessThanOrEqualTo(paragraph.size.height + 0.5),
    reason: 'the text needs more height than it was given',
  );
  final rect = tester.getRect(finder);
  final outer = tester.getRect(parent);
  expect(outer.contains(rect.topLeft), isTrue, reason: '$rect in $outer');
  expect(
    outer.inflate(0.5).contains(rect.bottomRight),
    isTrue,
    reason: '$rect in $outer',
  );
  final screen = Offset.zero & tester.view.physicalSize / 3;
  expect(screen.inflate(0.5).contains(rect.bottomRight), isTrue);
}

void main() {
  group('choice challenge', () {
    Widget arrows({
      required ValueChanged<TaskSession> onComplete,
      int questionCount = 1,
    }) => ChoiceChallenge(
      taskId: 'test_arrows',
      domain: CognitiveDomain.executiveFunction,
      title: 'Patterns',
      instructions: 'What comes next?',
      generatorBuilder: (_) => _ArrowGenerator(),
      onComplete: onComplete,
      questionCount: questionCount,
    );

    testWidgets('feedback names a picture in lower case mid-sentence', (
      tester,
    ) async {
      await _pump(tester, arrows(onComplete: (_) {}));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await _tapShown(tester, find.text('Large blue arrow pointing up'));
      expect(
        find.text('Not this time. It was large blue arrow pointing left.'),
        findsOneWidget,
      );
    });

    testWidgets('a double tap on Finish completes once', (tester) async {
      var completed = 0;
      await _pump(tester, arrows(onComplete: (_) => completed++));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await _tapShown(tester, find.text('Large blue arrow pointing left'));
      await tester.ensureVisible(find.text('Finish'));
      await tester.pump();
      await tester.tap(find.text('Finish'));
      await tester.tap(find.text('Finish'));
      await tester.pump();
      await tester.tap(find.text('Finish'));
      await tester.pump();
      expect(completed, 1);
    });

    testWidgets('a double tap on Next asks one new question', (tester) async {
      TaskSession? result;
      await _pump(
        tester,
        arrows(questionCount: 2, onComplete: (s) => result = s),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      await _tapShown(tester, find.text('Large blue arrow pointing left'));
      await tester.ensureVisible(find.text('Next'));
      await tester.pump();
      await tester.tap(find.text('Next'));
      await tester.tap(find.text('Next'), warnIfMissed: false);
      await tester.pump();
      expect(find.text('2 of 2'), findsOneWidget);
      expect(find.text('Finish'), findsNothing);
      expect(result, isNull);
    });

    testWidgets('a brief inactive state leaves the question alone', (
      tester,
    ) async {
      await _pump(tester, arrows(onComplete: (_) {}));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await _lifecycle(tester, [AppLifecycleState.inactive]);
      expect(find.text('Which picture comes next?'), findsOneWidget);
      expect(find.text('Paused'), findsNothing);
      await _lifecycle(tester, [AppLifecycleState.resumed]);
      expect(find.text('Which picture comes next?'), findsOneWidget);
    });

    testWidgets('leaving the app keeps the same question', (tester) async {
      TaskSession? result;
      final mirror = WordsGenerator(random: Random(13));
      await _pump(
        tester,
        WordsChallenge(
          questionCount: 1,
          random: Random(13),
          onComplete: (s) => result = s,
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      final q = mirror.next(1);
      expect(find.text(q.prompt), findsOneWidget);
      await _lifecycle(tester, _leave);
      await tester.pump(const Duration(seconds: 30));
      await _lifecycle(tester, _return);
      await tester.pump();
      // The same question, with the same options, nothing recorded yet.
      expect(find.text(q.prompt), findsOneWidget);
      for (final o in q.options) {
        expect(find.text(o), findsOneWidget);
      }
      expect(result, isNull);
      await _tapShown(tester, find.text(q.answer));
      await _tapShown(tester, find.text('Finish'));
      await tester.pump();
      expect(result!.trials.single.correct, isTrue);
    });

    testWidgets('feedback is fully shown at 200% text', (tester) async {
      await _pump(tester, arrows(onComplete: (_) {}), scale: 2);
      await tester.tap(find.text('Start'));
      await tester.pump();
      final wrong = find.text('Large blue arrow pointing up');
      await tester.ensureVisible(wrong);
      await tester.tap(wrong);
      await tester.pump();
      expect(tester.takeException(), isNull);
      final feedback = find.text(
        'Not this time. It was large blue arrow pointing left.',
      );
      await tester.ensureVisible(feedback);
      await tester.pump();
      _expectFullyShown(
        tester,
        feedback,
        find.ancestor(of: feedback, matching: find.byType(Column)).first,
      );
    });

    testWidgets('triangles are drawn filled, not as an outline icon', (
      tester,
    ) async {
      await _pump(
        tester,
        const Row(
          children: [
            ShapeFigureIcon(
              figure: ShapeFigure(
                kind: ShapeKind.triangle,
                colour: ShapeColour.green,
                size: ShapeSize.small,
              ),
            ),
            ShapeFigureIcon(
              figure: ShapeFigure(
                kind: ShapeKind.circle,
                colour: ShapeColour.green,
                size: ShapeSize.small,
              ),
            ),
          ],
        ),
      );
      expect(find.byIcon(Icons.change_history), findsNothing);
      expect(find.byIcon(Icons.circle), findsOneWidget);
      final triangle = find.descendant(
        of: find.byType(ShapeFigureIcon).first,
        matching: find.byType(CustomPaint),
      );
      expect(triangle, findsOneWidget);
      // The same size as the circle icon beside it.
      expect(tester.getSize(triangle), const Size(28, 28));
      expect(find.bySemanticsLabel('small green triangle'), findsOneWidget);
    });
  });

  group('switching challenge', () {
    Future<List<SwitchingStimulus>> start(
      WidgetTester tester, {
      required int count,
      required int seed,
      required ValueChanged<TaskSession> onComplete,
      double scale = 1,
    }) async {
      await _pump(
        tester,
        SwitchingChallenge(
          trialCount: count,
          random: Random(seed),
          onComplete: onComplete,
        ),
        scale: scale,
      );
      final start = find.text('Start');
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pump();
      return SwitchingSequence.generate(count: count, random: Random(seed));
    }

    testWidgets('with a screen reader: time to speak, and trials marked', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      TaskSession? done;
      final s = await start(
        tester,
        count: 2,
        seed: 11,
        onComplete: (r) => done = r,
      );
      // Twice the usual five seconds before a number counts as missed.
      await tester.pump(const Duration(seconds: 7));
      expect(find.textContaining('Not this time'), findsNothing);
      expect(find.text('${s[0].number}'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      expect(find.textContaining('Not this time'), findsOneWidget);
      // The feedback stays long enough to be spoken before the next number.
      // Still there at 12 s, where the usual 0.8 s would have ended it.
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Not this time'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Not this time'), findsNothing);
      await tester.pump(const Duration(seconds: 11));
      await tester.pump(const Duration(seconds: 3));
      expect(done, isNotNull);
      expect(
        done!.trials.every((t) => t.data?[screenReaderTrialKey] == true),
        isTrue,
      );
    });

    testWidgets('without a screen reader, trials are not marked', (
      tester,
    ) async {
      TaskSession? done;
      await start(tester, count: 1, seed: 11, onComplete: (r) => done = r);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(seconds: 1));
      expect(done, isNotNull);
      expect(done!.trials.single.data, isNot(contains(screenReaderTrialKey)));
    });

    testWidgets('the intro mentions the five seconds calmly', (tester) async {
      await _pump(tester, SwitchingChallenge(onComplete: (_) {}));
      expect(
        find.textContaining('Each number stays for up to five seconds.'),
        findsOneWidget,
      );
    });

    testWidgets('inactive pauses the timed number instead of missing it', (
      tester,
    ) async {
      final s = await start(tester, count: 2, seed: 11, onComplete: (_) {});
      expect(find.text('${s[0].number}'), findsOneWidget);
      await _lifecycle(tester, [AppLifecycleState.inactive]);
      expect(find.text('Paused'), findsOneWidget);
      // Longer than the five seconds allowed: still not marked missed.
      await tester.pump(const Duration(seconds: 8));
      expect(find.textContaining('Not this time'), findsNothing);
      await _lifecycle(tester, [AppLifecycleState.resumed]);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('${s[0].number}'), findsOneWidget);
    });

    testWidgets('completes once, even when left during the last feedback', (
      tester,
    ) async {
      var completed = 0;
      final s = await start(
        tester,
        count: 1,
        seed: 12,
        onComplete: (_) => completed++,
      );
      await tester.tap(find.text(s[0].correctLabel));
      await tester.pump();
      await _lifecycle(tester, _leave);
      await tester.pump(const Duration(seconds: 5));
      await _lifecycle(tester, _return);
      await tester.pump(const Duration(seconds: 5));
      expect(completed, 1);
    });

    testWidgets('feedback is fully shown at 200% text on a phone', (
      tester,
    ) async {
      final s = await start(
        tester,
        count: 30,
        seed: 3,
        onComplete: (_) {},
        scale: 2,
      );
      // Answer wrongly until a "higher" number comes up, the longest
      // feedback.
      var i = 0;
      while (s[i].correctLabel != 'Higher') {
        await tester.tap(find.text(s[i].correctLabel));
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pump();
        i++;
      }
      await tester.tap(find.text('Lower'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final feedback = find.text('Not this time. It was higher.');
      expect(feedback, findsOneWidget);
      _expectFullyShown(
        tester,
        feedback,
        find
            .ancestor(of: feedback, matching: find.byType(ConstrainedBox))
            .first,
      );
      // The buttons are still on screen below it.
      final screen = Offset.zero & const Size(390, 844);
      expect(
        screen
            .inflate(0.5)
            .contains(tester.getBottomRight(find.text('Higher'))),
        isTrue,
      );
    });
  });
}

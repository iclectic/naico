import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:kinfold/features/memory_lane/memory_lane_game.dart';
import 'package:kinfold/features/memory_lane/memory_quiz.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Only who is in a photo is needed when it is added; these check that
/// every place showing a photo's details copes with the rest left blank.

/// A photo with only the person's name filled in.
FamilyMemory _nameOnly(String id, String name, {String? imagePath}) =>
    FamilyMemory(
      id: id,
      personName: name,
      relationship: '',
      place: '',
      year: 0,
      caption: '',
      addedBy: '',
      imagePath: imagePath,
    );

final _today = DateTime(2026, 6, 10, 10);

class _FakePhotos extends PhotoStore {
  @override
  Future<void> delete(String? saved) async {}
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required MemoryRepository memories,
  RecallStore? recall,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      memories: memories,
      progress: ProgressStore(),
      stories: StoryRepository(),
      profile: Profile(name: 'Ada'),
      recall: recall,
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
}

/// Any text on screen that shows a blank field badly: a dangling separator
/// or comma, or "Shared by" with no name.
Finder _strayText() => find.byWidgetPredicate((w) {
  if (w is! Text) return false;
  final t = w.data ?? '';
  return t.contains(' · ') && (t.startsWith(' · ') || t.endsWith(' · ')) ||
      t.trim() == '·' ||
      t.trimRight().endsWith(',') ||
      t.contains(', .') ||
      t.contains(', 0') ||
      t.trim() == 'Shared by' ||
      t.trim() == '0';
});

void main() {
  group('FamilyMemory details', () {
    test('who, where and when show only what was given', () {
      final bare = _nameOnly('a', 'Kemi');
      expect(bare.whoLine, 'Kemi');
      expect(bare.whereAndWhen(), isEmpty);
      expect(bare.sharedBy, isNull);

      const full = FamilyMemory(
        id: 'b',
        personName: 'Kemi',
        relationship: 'your niece',
        place: 'Abuja',
        year: 2010,
        caption: '',
        addedBy: ' Tola ',
      );
      expect(full.whoLine, 'Kemi, your niece');
      expect(full.whereAndWhen(), 'Abuja, 2010');
      expect(full.whereAndWhen(separator: ' · '), 'Abuja · 2010');
      expect(full.sharedBy, 'Shared by Tola');

      const placeOnly = FamilyMemory(
        id: 'c',
        personName: 'Kemi',
        relationship: '',
        place: 'Abuja',
        year: 0,
        caption: '',
        addedBy: '',
      );
      expect(placeOnly.whereAndWhen(), 'Abuja');
      const yearOnly = FamilyMemory(
        id: 'd',
        personName: 'Kemi',
        relationship: '',
        place: ' ',
        year: 2010,
        caption: '',
        addedBy: '',
      );
      expect(yearOnly.whereAndWhen(), '2010');
    });
  });

  group('Memory Lane questions', () {
    test('never ask about a blank place or year', () {
      final memories = [
        _nameOnly('a', 'Kemi'),
        _nameOnly('b', 'Tunde'),
        _nameOnly('c', 'Grace'),
      ];
      for (var seed = 0; seed < 25; seed++) {
        final questions = MemoryQuizGenerator(Random(seed))
            .build(memories, count: 5);
        expect(questions, isNotEmpty);
        for (final q in questions) {
          expect(q.kind, 'who');
          expect(q.prompt, 'Who is in this photo?');
          expect(q.options, isNot(contains('')));
          expect(q.options, isNot(contains('0')));
        }
      }
    });

    test('blank places are never offered as wrong answers', () {
      const withPlace = FamilyMemory(
        id: 'a',
        personName: 'Kemi',
        relationship: '',
        place: 'Abuja',
        year: 0,
        caption: '',
        addedBy: '',
      );
      final memories = [
        withPlace,
        _nameOnly('b', 'Tunde'),
        const FamilyMemory(
          id: 'c',
          personName: 'Grace',
          relationship: '',
          place: 'Leeds',
          year: 0,
          caption: '',
          addedBy: '',
        ),
      ];
      for (var seed = 0; seed < 25; seed++) {
        for (final q in MemoryQuizGenerator(
          Random(seed),
        ).build(memories, count: 5)) {
          expect(q.options.every((o) => o.trim().isNotEmpty), isTrue);
          if (q.kind == 'where') expect(q.source.place, isNotEmpty);
        }
      }
    });

    testWidgets('the answer reads cleanly with nothing but names', (
      tester,
    ) async {
      final memories = [_nameOnly('a', 'Kemi'), _nameOnly('b', 'Tunde')];
      await _pump(
        tester,
        MemoryLaneGame(
          memories: memories,
          onComplete: (_) {},
          questionCount: 1,
          random: Random(1),
        ),
        memories: MemoryRepository(initial: memories),
      );
      expect(find.text('Who is in this photo?'), findsOneWidget);
      // The same seed gives the same question: tap the right option.
      final quiz = MemoryQuizGenerator(Random(1)).build(memories, count: 1);
      await tester.tap(find.widgetWithText(OutlinedButton, quiz.single.answer));
      await tester.pump();
      expect(find.text('Yes! That\'s ${quiz.single.answer}.'), findsOneWidget);
      expect(find.textContaining('Shared by'), findsNothing);
      expect(_strayText(), findsNothing);
    });
  });

  group('Recall cards', () {
    testWidgets('a name-only photo gets a who card that reads cleanly', (
      tester,
    ) async {
      final memories = MemoryRepository(
        initial: [_nameOnly('a', 'Kemi', imagePath: 'photo_a.jpg')],
      );
      final recall = RecallStore();
      await _pump(
        tester,
        RecallCardsScreen(clock: () => _today),
        memories: memories,
        recall: recall,
      );
      // No place, so no "Where was this taken?" card.
      expect(recall.cards.map((c) => c.cardId), ['memory:a:who']);
      expect(find.text('Card 1 of 1'), findsOneWidget);
      await tester.tap(find.text('Show me'));
      await tester.pumpAndSettle();
      expect(find.text('Kemi'), findsOneWidget);
      expect(find.textContaining('Shared by'), findsNothing);
      expect(_strayText(), findsNothing);
    });
  });

  group('Family photos', () {
    testWidgets('a name-only photo shows no empty lines or separators', (
      tester,
    ) async {
      final memories = MemoryRepository(initial: [_nameOnly('a', 'Kemi')]);
      await _pump(
        tester,
        FamilyScreen(photos: _FakePhotos()),
        memories: memories,
      );
      expect(find.text('Kemi'), findsOneWidget);
      expect(find.textContaining('Shared by'), findsNothing);
      expect(_strayText(), findsNothing);
    });
  });
}

import 'dart:convert';

import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/content/new_words.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/recall_cards/recall_cards_screen.dart';
import 'package:kinfold/features/settings/your_plan_screen.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:material_ui/material_ui.dart';

/// The same words as the claims check (test/claims_test.dart), plus memory
/// and the brain, which word cards stay clear of altogether.
final _restricted = RegExp(
  r'dementia|alzheimer|memory loss|prevent|delay|fight|combat|'
  r'protect|treat|detect|screen(s|ing)? for|predict|\brisk|brain age|'
  r'diagnos|declin|intelligen|\bIQ\b|cure|memory|brain',
  caseSensitive: false,
);

final _today = DateTime(2026, 6, 10, 10);
final _tomorrow = DateTime(2026, 6, 11, 9);

class _FakePhotos extends PhotoStore {
  @override
  Future<void> delete(String? saved) async {}

  @override
  Future<void> deleteAll() async {}
}

String _id(int i) => RecallStore.wordCardId(newWords[i].word);

List<String> _wordIds(RecallStore recall) => [
  for (final c in recall.cards)
    if (c.cardId.startsWith('word:')) c.cardId,
];

void main() {
  group('content', () {
    test('has at least 60 words, each unique, one lower-case word', () {
      expect(newWords.length, greaterThanOrEqualTo(60));
      final words = newWords.map((w) => w.word).toList();
      expect(words.toSet(), hasLength(words.length));
      for (final w in words) {
        expect(w, matches(RegExp(r'^[a-z]+$')), reason: w);
      }
    });

    test('meanings are 12 words or fewer', () {
      for (final w in newWords) {
        final count = w.meaning.trim().split(RegExp(r'\s+')).length;
        expect(count, lessThanOrEqualTo(12), reason: w.word);
        expect(w.meaning.trim(), isNotEmpty);
      }
    });

    test('each example uses the word', () {
      for (final w in newWords) {
        expect(w.example.toLowerCase(), contains(w.word), reason: w.word);
      }
    });

    test('no word, meaning or example uses a claims-check word', () {
      final found = [
        for (final w in newWords)
          for (final text in [w.word, w.meaning, w.example])
            if (_restricted.hasMatch(text)) '${w.word}: $text',
      ];
      expect(found, isEmpty);
    });

    test('newWordNamed finds words and nothing else', () {
      expect(newWordNamed('petrichor')!.word, 'petrichor');
      expect(newWordNamed('not-a-word'), isNull);
    });
  });

  group('Preferences', () {
    test('learnWords and rested words round-trip through JSON', () {
      const prefs = Preferences(learnWords: true, restedWords: {'zephyr'});
      final back = Preferences.fromJson(
        jsonDecode(jsonEncode(prefs.toJson())) as Map<String, Object?>,
      );
      expect(back.learnWords, isTrue);
      expect(back.restedWords, {'zephyr'});
    });

    test('older saves read as off, with nothing rested', () {
      final json = const Preferences(hearingAid: true).toJson()
        ..remove('learnWords')
        ..remove('restedWords');
      final prefs = Preferences.fromJson(json);
      expect(prefs.learnWords, isFalse);
      expect(prefs.restedWords, isEmpty);
      expect(prefs.hearingAid, isTrue);
    });

    test('damaged values fall back to off and empty', () {
      final prefs = Preferences.fromJson({
        'learnWords': 'yes',
        'restedWords': 'zephyr',
      });
      expect(prefs.learnWords, isFalse);
      expect(prefs.restedWords, isEmpty);
      expect(
        Preferences.fromJson({
          'restedWords': ['zephyr', 3, null],
        }).restedWords,
        {'zephyr'},
      );
    });

    test('copyWith changes only what is given', () {
      const prefs = Preferences(readingGlasses: true);
      final on = prefs.copyWith(learnWords: true);
      expect(on.learnWords, isTrue);
      expect(on.readingGlasses, isTrue);
      expect(on.copyWith(readingGlasses: false).learnWords, isTrue);
      expect(on.copyWith(restedWords: {'fug'}).restedWords, {'fug'});
      expect(const Preferences().learnWords, isFalse);
    });

    test('saved by Profile and read back', () async {
      final store = InMemoryStore();
      Profile(store: store).preferences = const Preferences(
        learnWords: true,
        restedWords: {'fug'},
      );
      final back = Profile(store: store).preferences;
      expect(back.learnWords, isTrue);
      expect(back.restedWords, {'fug'});
    });
  });

  group('RecallStore word cards', () {
    test('card ids parse back to the word', () {
      final ref = RecallCardRef.parse('word:petrichor:meaning')!;
      expect(ref.source, RecallCardSource.word);
      expect(ref.sourceId, 'petrichor');
      expect(ref.kind, RecallCardKind.meaning);
      expect(RecallStore.wordCardId('petrichor'), 'word:petrichor:meaning');
    });

    test('off, or not given, means no word cards', () {
      final recall = RecallStore();
      recall.sync(const [], const [], learnWords: false, now: _today);
      expect(recall.cards, isEmpty);
      recall.sync(const [], const [], now: _today);
      expect(recall.cards, isEmpty);
    });

    test('on adds at most one new word a day, in order', () {
      final recall = RecallStore();
      recall.sync(const [], const [], learnWords: true, now: _today);
      expect(_wordIds(recall), [_id(0)]);

      // Unseen: no second word, however often it syncs.
      recall.sync(const [], const [], learnWords: true, now: _today);
      recall.sync(const [], const [], learnWords: true, now: _tomorrow);
      expect(_wordIds(recall), [_id(0)]);

      // Seen today: still no second word today.
      recall.rate(_id(0), RecallRating.gotIt, _today);
      recall.sync(const [], const [], learnWords: true, now: _today);
      expect(_wordIds(recall), [_id(0)]);
      expect(recall.today(_today), isEmpty);

      // Tomorrow the next word comes, and yesterday's is due.
      recall.sync(const [], const [], learnWords: true, now: _tomorrow);
      expect(_wordIds(recall), [_id(0), _id(1)]);
      expect(recall.today(_tomorrow).map((c) => c.cardId), [_id(0), _id(1)]);
    });

    test('word cards come after other new cards and keep the daily limit', () {
      final recall = RecallStore();
      final stories = [
        for (var i = 0; i < 5; i++)
          Story(
            id: 's$i',
            toldAt: DateTime(2026, 6, 1),
            title: 'Story $i',
            text: 'Text',
            who: '',
            where: '',
          ),
      ];
      // The word card is added before the stories are.
      recall.sync(const [], const [], learnWords: true, now: _today);
      recall.sync(const [], stories.take(2), learnWords: true, now: _today);
      expect(recall.today(_today).map((c) => c.cardId), [
        'story:s0:what',
        'story:s1:what',
        _id(0),
      ]);

      // Five new cards already: the word waits for another day.
      recall.sync(const [], stories, learnWords: true, now: _today);
      final today = recall.today(_today).map((c) => c.cardId).toList();
      expect(today, hasLength(ReviewSchedule.defaultNewCardsPerDay));
      expect(today, isNot(contains(_id(0))));
    });

    test('turning off stops new words but keeps those started', () {
      final recall = RecallStore();
      recall.sync(const [], const [], learnWords: true, now: _today);
      recall.rate(_id(0), RecallRating.gotIt, _today);
      recall.sync(const [], const [], learnWords: true, now: _tomorrow);
      expect(_wordIds(recall), [_id(0), _id(1)]);

      recall.sync(const [], const [], learnWords: false, now: _tomorrow);
      // The unseen word goes; the started one stays and is due.
      expect(_wordIds(recall), [_id(0)]);
      expect(recall.today(_tomorrow).map((c) => c.cardId), [_id(0)]);

      // Other screens sync without saying: word cards are left alone.
      recall.sync(const [], const [], now: _tomorrow);
      expect(_wordIds(recall), [_id(0)]);
    });

    test('rested words get no card and are skipped', () {
      final recall = RecallStore();
      final rested = {newWords[0].word};
      recall.sync(
        const [],
        const [],
        learnWords: true,
        restedWords: rested,
        now: _today,
      );
      expect(_wordIds(recall), [_id(1)]);
    });

    test('resting today\'s word does not bring another the same day', () {
      final store = InMemoryStore();
      var recall = RecallStore(store: store);
      recall.sync(const [], const [], learnWords: true, now: _today);
      recall.rate(_id(0), RecallRating.gotIt, _today);
      // Rested from its card: the card goes and the word is remembered.
      recall.removeSource(RecallCardSource.word, newWords[0].word);
      final rested = {newWords[0].word};
      for (var i = 0; i < 3; i++) {
        recall.sync(
          const [],
          const [],
          learnWords: true,
          restedWords: rested,
          now: _today,
        );
      }
      expect(_wordIds(recall), isEmpty);
      // Also after the app restarts.
      recall = RecallStore(store: store);
      recall.sync(
        const [],
        const [],
        learnWords: true,
        restedWords: rested,
        now: _today,
      );
      expect(_wordIds(recall), isEmpty);
      // The next day brings the next word.
      recall.sync(
        const [],
        const [],
        learnWords: true,
        restedWords: rested,
        now: _tomorrow,
      );
      expect(_wordIds(recall), [_id(1)]);
    });

    test('cards for words no longer in the list are removed', () {
      final recall = RecallStore(
        initial: [const CardState(cardId: 'word:notaword:meaning', step: 1)],
      );
      recall.sync(const [], const [], learnWords: false, now: _today);
      expect(recall.cards, isEmpty);
    });
  });

  group('RecallCardsScreen with words', () {
    late Profile profile;
    late RecallStore recall;
    late ProgressStore progress;

    setUp(() {
      profile = Profile(
        name: 'Ada',
        preferences: const Preferences(learnWords: true),
      );
      recall = RecallStore();
      progress = ProgressStore();
    });

    Future<void> pump(WidgetTester tester, Widget child) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          memories: MemoryRepository(),
          progress: progress,
          stories: StoryRepository(),
          profile: profile,
          recall: recall,
          child: MaterialApp(home: Scaffold(body: child)),
        ),
      );
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      final finder = find.text(text);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    testWidgets('teaches a new word first, then asks on later days', (
      tester,
    ) async {
      final word = newWords.first;
      await pump(tester, RecallCardsScreen(clock: () => _today));

      // First sight: the word, its meaning and example, and one button.
      expect(find.text('Card 1 of 1'), findsOneWidget);
      expect(find.text('A new word'), findsOneWidget);
      // The heading comes before the word, for heading navigation.
      expect(
        tester.getTopLeft(find.text('A new word')).dy,
        lessThan(tester.getTopLeft(find.text(word.word).first).dy),
      );
      expect(find.text(word.meaning), findsOneWidget);
      expect(find.text(word.example), findsOneWidget);
      expect(find.text("What does '${word.word}' mean?"), findsNothing);
      expect(find.text('Show me'), findsNothing);
      expect(find.text('I remembered'), findsNothing);

      await tapText(tester, 'Got it');
      expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);
      // Only a new word was read, which does not count yet: the end page
      // says so, so "Not tried yet" on Progress is no surprise.
      expect(find.text(RecallCardsScreen.onlyNewWordsText), findsOneWidget);
      // Into the usual schedule: back tomorrow.
      final card = recall.cards.single;
      expect(card.cardId, _id(0));
      expect(card.step, 0);
      expect(card.firstSeen, DateTime(2026, 6, 10));
      expect(card.dueDate, DateTime(2026, 6, 11));
      // Reading a meaning is not a recall attempt, so it is not scored.
      expect(progress.sessions, isEmpty);

      // Same day again: no second new word.
      await pump(tester, const SizedBox());
      await pump(tester, RecallCardsScreen(clock: () => _today));
      expect(find.text('Nothing to review today.'), findsOneWidget);

      // Tomorrow: yesterday's word is asked about, then one new word is
      // taught.
      await pump(tester, const SizedBox());
      await pump(tester, RecallCardsScreen(clock: () => _tomorrow));
      expect(find.text('Card 1 of 2'), findsOneWidget);
      expect(find.text("What does '${word.word}' mean?"), findsOneWidget);
      expect(find.text(word.meaning), findsNothing);
      await tapText(tester, 'Show me');
      expect(find.text(word.meaning), findsOneWidget);
      expect(find.text(word.example), findsOneWidget);
      await tapText(tester, 'I remembered');
      expect(find.text('A new word'), findsOneWidget);
      expect(find.text(newWords[1].meaning), findsOneWidget);
      await tapText(tester, 'Got it');
      final byId = {for (final c in recall.cards) c.cardId: c};
      expect(byId[_id(0)]!.lastRating, RecallRating.gotIt);
      expect(byId[_id(0)]!.step, 1);
      expect(byId[_id(1)]!.step, 0);
      expect(byId[_id(1)]!.dueDate, DateTime(2026, 6, 12));
      // A word was recalled, so the day counts and the note is not shown.
      expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);
      expect(find.text(RecallCardsScreen.onlyNewWordsText), findsNothing);
      // Only the recalled word is scored.
      final trials = progress.sessions.single.trials;
      expect(trials, hasLength(1));
      expect(trials.single.correct, isTrue);
    });

    testWidgets('off means no word cards', (tester) async {
      profile = Profile(name: 'Ada');
      await pump(tester, RecallCardsScreen(clock: () => _today));
      expect(find.text('Nothing to review today.'), findsOneWidget);
      expect(recall.cards, isEmpty);
    });

    testWidgets('Stop asking about this word removes its card for good', (
      tester,
    ) async {
      final word = newWords.first;
      await pump(tester, RecallCardsScreen(clock: () => _today));
      // Nothing turns a word back on, so the card says so, calmly.
      expect(find.text('Kinfold will not show this word again.'), findsWidgets);
      await tapText(tester, 'Stop asking about this word');

      expect(
        find.textContaining('Kinfold will not show this word again'),
        findsOneWidget,
      );
      expect(find.text('Done. That\'s today\'s cards.'), findsOneWidget);
      expect(recall.cards, isEmpty);
      expect(profile.preferences.restedWords, {word.word});
      // Nothing was rated, so no session is saved.
      expect(progress.sessions, isEmpty);

      // The next visit offers the next word, never the rested one.
      await pump(tester, const SizedBox());
      await pump(tester, RecallCardsScreen(clock: () => _tomorrow));
      expect(find.text('A new word'), findsOneWidget);
      expect(find.text(newWords[1].meaning), findsOneWidget);
      expect(recall.cards.map((c) => c.cardId), [_id(1)]);
    });

    testWidgets('Show me announces the meaning and example', (tester) async {
      final word = newWords.first;
      // Taught yesterday, so asked today.
      recall.sync(const [], const [], learnWords: true, now: _today);
      recall.rate(_id(0), RecallRating.gotIt, _today);
      await pump(tester, RecallCardsScreen(clock: () => _tomorrow));
      expect(find.text("What does '${word.word}' mean?"), findsOneWidget);
      tester.takeAnnouncements();
      await tapText(tester, 'Show me');
      expect(
        tester.takeAnnouncements().single.message,
        'The answer: ${word.meaning}. ${word.example}',
      );
    });
  });

  group('Your plan', () {
    testWidgets('asks about reading glasses, not hearing aids', (tester) async {
      final profile = Profile(name: 'Ada');
      await tester.pumpWidget(
        AppScope(
          memories: MemoryRepository(),
          progress: ProgressStore(),
          stories: StoryRepository(),
          profile: profile,
          child: const MaterialApp(home: YourPlanScreen()),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('I use glasses for reading'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Glasses'), findsOneWidget);
      expect(find.textContaining('hearing', skipOffstage: false), findsNothing);
    });

    testWidgets('Learn a new word is off by default and can be turned on', (
      tester,
    ) async {
      final store = InMemoryStore();
      final profile = Profile(store: store, name: 'Ada');
      await tester.pumpWidget(
        AppScope(
          memories: MemoryRepository(),
          progress: ProgressStore(),
          stories: StoryRepository(),
          profile: profile,
          child: const MaterialApp(home: YourPlanScreen()),
        ),
      );
      final toggle = find.widgetWithText(SwitchListTile, 'Learn a new word');
      await tester.scrollUntilVisible(
        find.text('Learn a new word'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // The whole switch, not only its title, must be on screen to tap.
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(profile.preferences.learnWords, isTrue);
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(Profile(store: store).preferences.learnWords, isTrue);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(profile.preferences.learnWords, isFalse);
    });
  });

  group('your data', () {
    AppScope scopeWith(KeyValueStore store, Profile profile, RecallStore r) =>
        AppScope(
          memories: MemoryRepository(store: store),
          progress: ProgressStore(store: store),
          stories: StoryRepository(store: store),
          profile: profile,
          store: store,
          recall: r,
          child: const SizedBox(),
        );

    test('Copy my data includes word cards and the choice', () {
      final store = InMemoryStore();
      final profile = Profile(store: store, name: 'Ada')
        ..preferences = const Preferences(
          learnWords: true,
          restedWords: {'fug'},
        );
      final recall = RecallStore(store: store);
      recall.sync(const [], const [], learnWords: true, now: _today);
      recall.rate(_id(0), RecallRating.gotIt, _today);

      final json = jsonDecode(
        YourDataScreen.exportJson(scopeWith(store, profile, recall)),
      ) as Map<String, Object?>;
      final cards = json['recallCards']! as List<Object?>;
      final card = cards.single! as Map<String, Object?>;
      expect(card['cardId'], _id(0));
      expect(card['lastRating'], 'gotIt');
      expect(card['due'], '2026-06-11');
      final prefs = json['preferences']! as Map<String, Object?>;
      expect(prefs['learnWords'], isTrue);
      expect(prefs['restedWords'], ['fug']);
    });

    test('Delete everything clears word cards and the choice', () async {
      final store = InMemoryStore();
      final profile = Profile(store: store, name: 'Ada')
        ..preferences = const Preferences(learnWords: true);
      final recall = RecallStore(store: store);
      recall.sync(const [], const [], learnWords: true, now: _today);
      await recall.saved;
      expect(store.read('recall.v1'), isNotNull);

      await YourDataScreen.deleteEverything(
        scopeWith(store, profile, recall),
        photos: _FakePhotos(),
      );
      expect(recall.cards, isEmpty);
      expect(store.read('recall.v1'), isNull);
      expect(profile.preferences.learnWords, isFalse);
      expect(Profile(store: store).preferences.learnWords, isFalse);
    });
  });
}

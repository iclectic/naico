import 'dart:async';

import 'package:cognikit/cognikit.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../content/new_words.dart';
import '../../data/daily_photo.dart';
import '../../data/family_memory.dart';
import '../../data/progress_store.dart';
import '../../data/recall_store.dart';
import '../../data/story.dart';
import '../../widgets/memory_photo.dart';
import '../daily_photo/daily_photo_screen.dart';
import '../../widgets/heading.dart';
import '../settings/settings_scope.dart';
import '../../clock.dart';

/// Today's recall cards, one at a time.
///
/// Each card asks the person to try to remember first. Only then does
/// "Show me" reveal the answer, and they say how it went. Reviews are
/// spaced out by [ReviewSchedule].
///
/// A new word is the exception: the first time it appears, the card
/// teaches it, showing the word with its meaning and a single "Got it".
/// Its meaning is asked for on later reviews.
class RecallCardsScreen extends StatefulWidget {
  const RecallCardsScreen({super.key, this.clock, this.onDone});

  static const taskId = 'recall_cards';

  /// The current time. Defaults to [AppClock.now]; tests pass a fixed day.
  final DateTime Function()? clock;

  /// Called by the end message's button. Defaults to closing the page; a
  /// session uses it to move on to the next exercise.
  final VoidCallback? onDone;

  /// Shown at the end when the only cards were new words being taught.
  static const onlyNewWordsText =
      'New words count towards your week once Kinfold asks about them on '
      'another day.';

  @override
  State<RecallCardsScreen> createState() => _RecallCardsScreenState();
}

/// A card ready to show: its id, and the memory, story, photo of the day
/// or word it is about.
class _Card {
  const _Card(
    this.cardId,
    this.kind, {
    this.memory,
    this.story,
    this.daily,
    this.word,
    this.teach = false,
  });

  final String cardId;
  final RecallCardKind kind;
  final FamilyMemory? memory;
  final Story? story;
  final DailyPhoto? daily;
  final NewWord? word;

  /// True for a word seen for the first time: the card shows its meaning
  /// rather than asking for it.
  final bool teach;
}

class _RecallCardsScreenState extends State<RecallCardsScreen> {
  List<_Card>? _queue;
  var _index = 0;
  var _revealed = false;
  final _trials = <Trial>[];
  late DateTime _startedAt;
  var _recorded = false;

  /// New words read on this visit. Reading one is not a recall attempt,
  /// so it adds no trial and does not count as practising today.
  var _wordsRead = 0;

  /// Where the session is saved. Kept so it can still be saved when the
  /// screen closes part-way, when the scope can no longer be looked up.
  late ProgressStore _progress;

  /// The revealed answer, focused after Show me so screen reader focus is
  /// not left on the button that has gone.
  final _answerFocus = FocusNode(debugLabel: 'Recall answer');

  /// Whether there were any cards today when the screen opened.
  var _hadCards = false;

  DateTime _now() => (widget.clock ?? AppClock.now)();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    _progress = scope.progress;
    if (_queue != null) return;
    final memories = scope.memories.memories;
    final stories = scope.stories.stories;
    final dailies = scope.dailyPhotos.photos;
    final prefs = scope.profile.preferences;
    _startedAt = _now();
    scope.recall.sync(
      memories,
      stories,
      dailyPhotos: dailies,
      learnWords: prefs.learnWords,
      restedWords: prefs.restedWords,
      now: _startedAt,
    );
    final byMemory = {for (final m in memories) m.id: m};
    final byStory = {for (final s in stories) s.id: s};
    final byDaily = {for (final p in dailies) p.id: p};
    _queue = [
      for (final card in scope.recall.today(_startedAt))
        ?_resolve(card, byMemory, byStory, byDaily),
    ];
    _hadCards = _queue!.isNotEmpty;
  }

  /// The card with what it is about, or null if that has gone.
  static _Card? _resolve(
    CardState state,
    Map<String, FamilyMemory> memories,
    Map<String, Story> stories,
    Map<String, DailyPhoto> dailies,
  ) {
    final cardId = state.cardId;
    final ref = RecallCardRef.parse(cardId);
    if (ref == null) return null;
    switch (ref.source) {
      case RecallCardSource.story:
        final story = stories[ref.sourceId];
        return story == null ? null : _Card(cardId, ref.kind, story: story);
      case RecallCardSource.daily:
        final daily = dailies[ref.sourceId];
        return daily == null ? null : _Card(cardId, ref.kind, daily: daily);
      case RecallCardSource.memory:
        final memory = memories[ref.sourceId];
        return memory == null ? null : _Card(cardId, ref.kind, memory: memory);
      case RecallCardSource.word:
        final word = newWordNamed(ref.sourceId);
        return word == null
            ? null
            : _Card(cardId, ref.kind, word: word, teach: state.isNew);
    }
  }

  @override
  void dispose() {
    // Leaving part-way still counts towards the weekly goal, with the
    // cards rated so far. Saved after this frame: listeners must not
    // rebuild while the tree is being taken down.
    final session = _takeSession();
    if (session != null) {
      final progress = _progress;
      scheduleMicrotask(() => progress.add(session));
    }
    _answerFocus.dispose();
    super.dispose();
  }

  /// This visit's session, once: null if it has been saved already or no
  /// card was rated.
  TaskSession? _takeSession() {
    if (_recorded || _trials.isEmpty) return null;
    _recorded = true;
    return TaskSession(
      taskId: RecallCardsScreen.taskId,
      domain: CognitiveDomain.episodicMemory,
      startedAt: _startedAt,
      trials: List.of(_trials),
    );
  }

  void _reveal(_Card card) {
    setState(() => _revealed = true);
    final view = View.of(context);
    final direction = Directionality.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _answerFocus.requestFocus();
      SemanticsService.sendAnnouncement(
        view,
        'The answer: ${_answerText(card)}',
        direction,
      );
    });
  }

  void _rate(RecallRating rating) {
    final card = _queue![_index];
    AppScope.of(context).recall.rate(card.cardId, rating, _now());
    _trials.add(
      Trial(correct: rating == RecallRating.gotIt, condition: rating.name),
    );
    _next();
  }

  /// A new word has been read. It goes into the review schedule as any
  /// first try does (back tomorrow), but nothing was recalled, so it adds
  /// no trial to the score.
  void _learnt() {
    final card = _queue![_index];
    AppScope.of(context).recall.rate(card.cardId, RecallRating.gotIt, _now());
    _wordsRead++;
    _next();
  }

  void _rest(FamilyMemory memory) {
    final scope = AppScope.of(context);
    scope.memories.setResting(memory.id, resting: true);
    scope.recall.removeMemory(memory.id);
    // Later cards from the same photo go too, not just this one.
    _dropCurrent((c) => c.memory?.id == memory.id);
    _tell('Kinfold will not ask about this photo again. $_familyUndo');
  }

  void _restDaily(DailyPhoto photo) {
    final scope = AppScope.of(context);
    scope.dailyPhotos.setResting(photo.id, resting: true);
    scope.recall.removeSource(RecallCardSource.daily, photo.id);
    _dropCurrent((c) => c.daily?.id == photo.id);
    _tell('Kinfold will not ask about this photo again. $_dailyUndo');
  }

  /// Removes the word's card for good. Words already started stay
  /// otherwise, even with "Learn a new word" turned off.
  void _restWord(NewWord word) {
    final scope = AppScope.of(context);
    final profile = scope.profile;
    final prefs = profile.preferences;
    profile.preferences = prefs.copyWith(
      restedWords: {...prefs.restedWords, word.word},
    );
    scope.recall.removeSource(RecallCardSource.word, word.word);
    _dropCurrent((c) => c.word?.word == word.word);
    _tell(_wordUndo);
  }

  void _skipStory(Story story) {
    final scope = AppScope.of(context);
    scope.stories.setSkipped(story.id, skipped: true);
    scope.recall.removeSource(RecallCardSource.story, story.id);
    _dropCurrent((c) => c.story?.id == story.id);
    _tell(
      'This story will not come up in recall cards again. It is still '
      'saved in Kinfold. $_storyUndo',
    );
  }

  /// Takes the current card, and any later ones matching [same], out of
  /// today's queue.
  void _dropCurrent(bool Function(_Card) same) {
    final queue = _queue!;
    final before = queue.take(_index).toList();
    final after = queue.skip(_index + 1).where((c) => !same(c)).toList();
    setState(() {
      _queue = [...before, ...after];
      _revealed = false;
    });
    _recordIfFinished();
  }

  void _tell(String message) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _next() {
    setState(() {
      _index++;
      _revealed = false;
    });
    _recordIfFinished();
  }

  /// Saves the session once the last card is done, so it counts towards
  /// the weekly goal.
  void _recordIfFinished() {
    if (_index < _queue!.length) return;
    final session = _takeSession();
    if (session != null) _progress.add(session);
  }

  @override
  Widget build(BuildContext context) {
    final queue = _queue!;
    if (!_hadCards) {
      final scope = AppScope.of(context);
      final nothingAdded =
          scope.memories.memories.isEmpty &&
          scope.stories.stories.isEmpty &&
          scope.dailyPhotos.photos.isEmpty;
      return _EndMessage(
        onDone: widget.onDone,
        icon: Icons.event_available_rounded,
        text: 'Nothing to review today.',
        detail: nothingAdded
            ? 'Recall cards are made from your family photos, your '
                  'stories and your photos of the day. Tell a story or take a '
                  'photo of the day on Today, and cards will appear here.'
            : 'Your cards come back when they are due. See you tomorrow.',
      );
    }
    if (_index >= queue.length) {
      return _EndMessage(
        onDone: widget.onDone,
        icon: Icons.check_circle_rounded,
        text: 'Done. That\'s today\'s cards.',
        // Only new words were read, so nothing was saved and today does
        // not count yet: say so, rather than leave Progress to seem wrong.
        detail: _trials.isEmpty && _wordsRead > 0
            ? RecallCardsScreen.onlyNewWordsText
            : null,
      );
    }
    final card = queue[_index];
    final theme = Theme.of(context);
    final memory = card.memory;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Card ${_index + 1} of ${queue.length}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        if (memory != null)
          MemoryPhoto(
            memory: memory,
            height: 260,
            label: _photoLabel(card.kind, memory),
          ),
        if (card.story case final story?)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(story.title, style: theme.textTheme.headlineSmall),
            ),
          ),
        if (card.daily case final daily?)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(Icons.event_rounded, size: scaledIconSize(context, 32)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      dayLabel(daily.takenOn, now: _now()),
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        // A new word's heading comes first, so moving by headings with a
        // screen reader reaches the word itself.
        if (card.teach) ...[
          Heading('A new word', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 16),
        ],
        if (card.word case final word?)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(
                    Icons.menu_book_rounded,
                    size: scaledIconSize(context, 32),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      word.word,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (!card.teach) ...[
          const SizedBox(height: 16),
          Heading(switch (card) {
            _Card(word: final word?) => "What does '${word.word}' mean?",
            _Card(daily: final daily?) =>
              'What did you photograph on ${dayLabel(daily.takenOn, now: _now())}?',
            _Card(kind: RecallCardKind.who) => 'Who is this?',
            _Card(kind: RecallCardKind.where) => 'Where was this taken?',
            _Card(kind: RecallCardKind.what) => 'What happened?',
            // Only word cards ask for a meaning.
            _Card(kind: RecallCardKind.meaning) => 'What does it mean?',
          }, style: theme.textTheme.headlineMedium),
        ],
        const SizedBox(height: 16),
        if (card.teach) ...[
          Semantics(
            container: true,
            child: _Answer(card: card, now: _now()),
          ),
          const SizedBox(height: 20),
          Text(
            'Read the meaning. Kinfold will ask about this word on another '
            'day.',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: _bigButton,
            onPressed: _learnt,
            child: const Text('Got it'),
          ),
        ] else if (!_revealed) ...[
          Text(
            card.word == null
                ? 'Take a moment to remember. Then tap Show me.'
                : 'Take a moment to think about it. Then tap Show me.',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: _bigButton,
            onPressed: () => _reveal(card),
            child: const Text('Show me'),
          ),
        ] else ...[
          Focus(
            focusNode: _answerFocus,
            child: Semantics(
              container: true,
              child: _Answer(card: card, now: _now()),
            ),
          ),
          const SizedBox(height: 20),
          Text('How did you do?', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          FilledButton(
            style: _bigButton,
            onPressed: () => _rate(RecallRating.gotIt),
            child: const Text('I remembered'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            style: _bigButton,
            onPressed: () => _rate(RecallRating.partly),
            child: const Text('I partly remembered'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: _bigButton,
            onPressed: () => _rate(RecallRating.notThisTime),
            child: const Text('I did not remember'),
          ),
        ],
        if (memory != null)
          _StopAsking(
            onPressed: () => _rest(memory),
            icon: Icons.notifications_off_outlined,
            label: 'Stop asking about this photo',
            undo: _familyUndo,
          ),
        if (card.daily case final daily?)
          _StopAsking(
            onPressed: () => _restDaily(daily),
            icon: Icons.notifications_off_outlined,
            label: 'Stop asking about this photo',
            undo: _dailyUndo,
          ),
        if (card.word case final word?)
          _StopAsking(
            onPressed: () => _restWord(word),
            icon: Icons.notifications_off_outlined,
            label: 'Stop asking about this word',
            undo: _wordUndo,
          ),
        if (card.story case final story?)
          _StopAsking(
            onPressed: () => _skipStory(story),
            icon: Icons.skip_next_rounded,
            label: 'Stop asking about this story',
            undo: 'Recall cards will leave it out. $_storyUndo',
          ),
      ],
    );
  }
}

/// Where each "Stop asking" can be undone, if it can. Shown under the
/// button and again once it is tapped.
const _familyUndo =
    'You can undo this in Family photos and stories, under Exercises.';
const _dailyUndo =
    'You can undo this in Photos of the day, in Family photos and stories.';
const _storyUndo =
    'You can undo this in Your stories, in Family photos and stories.';
// Nothing turns a word back on, so say so rather than suggest a way.
const _wordUndo = 'Kinfold will not show this word again.';

/// The button that stops Kinfold asking about a photo, word or story, with
/// a line under it saying how to undo it.
class _StopAsking extends StatelessWidget {
  const _StopAsking({
    required this.onPressed,
    required this.icon,
    required this.label,
    required this.undo,
  });

  final VoidCallback onPressed;
  final IconData icon;
  final String label;
  final String undo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton.icon(
          style: _bigButton,
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(label),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(undo, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    ),
  );
}

/// What a screen reader says for a family photo on a card: everything but
/// the answer, which comes after Show me.
String _photoLabel(RecallCardKind kind, FamilyMemory m) {
  final who = kind != RecallCardKind.who;
  final where = kind != RecallCardKind.where;
  return MemoryPhoto.describe(
    FamilyMemory(
      id: m.id,
      personName: who ? m.personName : '',
      relationship: who ? m.relationship : '',
      place: where ? m.place : '',
      year: where ? m.year : 0,
      caption: '',
      addedBy: '',
    ),
  );
}

/// The answer as one piece of text, for screen reader announcements.
String _answerText(_Card card) {
  final (headline, body, _) = _answerParts(card);
  return [headline, body].where((t) => t.trim().isNotEmpty).join('. ');
}

/// The answer's headline, body and footer.
(String, String, String?) _answerParts(_Card card) {
  final memory = card.memory;
  final story = card.story;
  if (card.daily case final daily?) return (daily.note, '', null);
  if (card.word case final word?) return (word.meaning, word.example, null);
  return switch (card.kind) {
    RecallCardKind.who => (memory!.whoLine, memory.caption, memory.sharedBy),
    RecallCardKind.where => (
      memory!.whereAndWhen(),
      memory.caption,
      memory.sharedBy,
    ),
    RecallCardKind.meaning => ('', '', null),
    RecallCardKind.what => (
      story!.text,
      [
        if (story.who.trim().isNotEmpty) 'With ${story.who}',
        if (story.where.trim().isNotEmpty) 'At ${story.where}',
      ].join(' · '),
      null,
    ),
  };
}

final _bigButton = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
  textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 20)),
);

/// The answer, in the family's own words.
class _Answer extends StatelessWidget {
  const _Answer({required this.card, required this.now});

  final _Card card;

  /// The screen's clock, so dates read the same as in the question.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (headline, body, footer) = _answerParts(card);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (card.daily case final daily?) ...[
              MemoryPhoto.daily(
                imagePath: daily.imagePath,
                height: 260,
                label:
                    'Your photo of the day from ${dayLabel(daily.takenOn, now: now)}',
              ),

              const SizedBox(height: 16),
            ],
            Text(headline, style: theme.textTheme.headlineSmall),
            if (body.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(body, style: theme.textTheme.titleMedium),
            ],
            if (footer != null) ...[
              const SizedBox(height: 12),
              Text(footer, style: theme.textTheme.bodyLarge),
            ],
          ],
        ),
      ),
    );
  }
}

class _EndMessage extends StatelessWidget {
  const _EndMessage({
    required this.icon,
    required this.text,
    this.detail,
    this.onDone,
  });

  final IconData icon;
  final String text;

  /// A calm line under [text] saying what happens next.
  final String? detail;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Scrolls when large text needs more room than the screen has.
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 80, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              text,
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            if (detail != null) ...[
              const SizedBox(height: 12),
              Text(
                detail!,
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 32),
            FilledButton(
              style: _bigButton,
              onPressed: onDone ?? () => Navigator.of(context).maybePop(),
              child: Text(onDone == null ? 'Back' : 'Continue'),
            ),
          ],
        ),
      ),
    );
  }
}

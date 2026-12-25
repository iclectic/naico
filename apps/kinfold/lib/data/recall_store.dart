import 'package:cognikit/cognikit.dart';

import '../content/new_words.dart';
import 'daily_photo.dart';
import 'family_memory.dart';
import 'persistence.dart';
import 'story.dart';
import '../clock.dart';

/// What a recall card asks about.
enum RecallCardKind {
  /// A photo: "Who is this?"
  who,

  /// A photo: "Where was this taken?"
  where,

  /// A story the person told: "What happened?", or a photo of the day:
  /// "What did you photograph on ...?"
  what,

  /// A word to learn: "What does this word mean?"
  meaning,
}

/// What a recall card was made from.
enum RecallCardSource {
  /// A family photo.
  memory,

  /// A story the person told.
  story,

  /// A photo of the day.
  daily,

  /// A word from [newWords], when "Learn a new word" is on.
  word,
}

/// Which memory, story or photo of the day a card is about, read from its
/// card id.
///
/// Ids look like `memory:<memoryId>:who`, `story:<storyId>:what`,
/// `daily:<photoId>:what` or `word:<word>:meaning`, so a card can always be traced back to what it
/// came from.
class RecallCardRef {
  const RecallCardRef({
    required this.source,
    required this.sourceId,
    required this.kind,
  });

  final RecallCardSource source;
  final String sourceId;
  final RecallCardKind kind;

  bool get fromStory => source == RecallCardSource.story;

  String get cardId => '${source.name}:$sourceId:${kind.name}';

  /// Null if [cardId] is not a recall card id this version understands.
  static RecallCardRef? parse(String cardId) {
    final first = cardId.indexOf(':');
    final last = cardId.lastIndexOf(':');
    if (first <= 0 || last <= first) return null;
    final source = RecallCardSource.values
        .asNameMap()[cardId.substring(0, first)];
    final kind = RecallCardKind.values.asNameMap()[cardId.substring(last + 1)];
    if (kind == null || source == null) return null;
    return RecallCardRef(
      source: source,
      sourceId: cardId.substring(first + 1, last),
      kind: kind,
    );
  }
}

/// Recall card progress, saved on the device.
///
/// Cards are made from the family's photos (who and where), from the
/// person's own stories (what happened) and from their photos of the day
/// once a few days have passed. Resting photos and skipped stories have no
/// cards.
///
/// When "Learn a new word" is on, words from [newWords] are added too, at
/// most one new word a day. Turning it off stops new words, but words
/// already started stay and come back when due, so no progress is lost;
/// each can be rested from its card.
class RecallStore extends PersistedList<CardState> {
  RecallStore({
    KeyValueStore? store,
    Iterable<CardState> initial = const [],
    ReviewSchedule schedule = const ReviewSchedule(),
  }) : this._(store ?? InMemoryStore(), initial, schedule);

  RecallStore._(this._kv, Iterable<CardState> initial, this.schedule)
    : super(
        store: _kv,
        initial: initial,
        storageKey: 'recall.v1',
        fromJson: CardState.fromJson,
        toJson: (c) => c.toJson(),
      );

  final KeyValueStore _kv;

  /// The day the last new word was added, so resting it the same day does
  /// not make room for another.
  static const wordAddedKey = 'recall.wordAddedOn';

  /// Intervals and the daily limit for new cards.
  final ReviewSchedule schedule;

  List<CardState> get cards => items;

  /// The card ids [memories], [stories] and [dailyPhotos] should have on
  /// the day of [now], new ones in the order they will first be shown:
  /// faces first, then stories, then photos of the day, then places.
  ///
  /// A photo of the day has a card only from [DailyPhotoStore.recallAfterDays]
  /// days after it was taken.
  static List<String> cardIdsFor(
    Iterable<FamilyMemory> memories,
    Iterable<Story> stories, {
    Iterable<DailyPhoto> dailyPhotos = const [],
    DateTime? now,
  }) {
    // "Who is this?" and "Where was this taken?" need the photo itself.
    final active = [
      for (final m in memories)
        if (!m.resting && (m.imagePath?.isNotEmpty ?? false)) m,
    ];
    String id(RecallCardSource source, String sourceId, RecallCardKind kind) =>
        RecallCardRef(source: source, sourceId: sourceId, kind: kind).cardId;
    const memory = RecallCardSource.memory;
    return [
      for (final m in active)
        if (m.personName.trim().isNotEmpty)
          id(memory, m.id, RecallCardKind.who),
      // From the day after it was told, as in Story Recall: asking about
      // a story written minutes ago tests very little.
      for (final s in stories)
        if (!s.skipped &&
            s.title.trim().isNotEmpty &&
            !_sameDay(s.toldAt, now ?? AppClock.now()))
          id(RecallCardSource.story, s.id, RecallCardKind.what),
      for (final p in DailyPhotoStore.readyForRecall(
        dailyPhotos,
        now ?? AppClock.now(),
      ))
        id(RecallCardSource.daily, p.id, RecallCardKind.what),
      for (final m in active)
        if (m.place.trim().isNotEmpty) id(memory, m.id, RecallCardKind.where),
    ];
  }

  /// Brings the cards in line with [memories], [stories] and, when given,
  /// [dailyPhotos] on the day of [now]: adds new cards for new ones, and
  /// removes cards for anything deleted, resting or skipped. Progress on the
  /// remaining cards is kept.
  ///
  /// When [dailyPhotos] is null, cards for photos of the day are left as
  /// they are.
  ///
  /// When [learnWords] is null, word cards are left as they are. When it is
  /// true, the next word is added if no word card is waiting to be seen and
  /// none was first seen today. When it is false, an unseen word card is
  /// removed, but words already started are kept. Words in [restedWords],
  /// or no longer in [newWords], have no card.
  void sync(
    Iterable<FamilyMemory> memories,
    Iterable<Story> stories, {
    Iterable<DailyPhoto>? dailyPhotos,
    bool? learnWords,
    Set<String> restedWords = const {},
    DateTime? now,
  }) {
    final at = now ?? AppClock.now();
    final wanted = cardIdsFor(
      memories,
      stories,
      dailyPhotos: dailyPhotos ?? const [],
      now: at,
    );
    final wantedSet = wanted.toSet();
    bool keepWord(CardState c, String word) =>
        learnWords == null ||
        (newWordNamed(word) != null &&
            !restedWords.contains(word) &&
            (learnWords || !c.isNew));
    // A story's card is made the day after it is told, but a card that
    // already exists is kept while its story does (for example after the
    // phone's clock is put back), so its progress is not lost.
    final keptStories = {
      for (final st in stories)
        if (!st.skipped && st.title.trim().isNotEmpty) st.id,
    };
    bool keep(CardState c) {
      if (wantedSet.contains(c.cardId)) return true;
      final ref = RecallCardRef.parse(c.cardId);
      return switch (ref?.source) {
        RecallCardSource.daily => dailyPhotos == null,
        RecallCardSource.word => keepWord(c, ref!.sourceId),
        RecallCardSource.story => keptStories.contains(ref!.sourceId),
        _ => false,
      };
    }

    if (items.any((c) => !keep(c))) removeWhere((c) => !keep(c));
    final have = {for (final c in items) c.cardId};
    final addedOn = DateTime.tryParse(_kv.read(wordAddedKey) ?? '');
    final nextWord =
        learnWords == true &&
            (addedOn == null ||
                ReviewSchedule.dayOf(addedOn) != ReviewSchedule.dayOf(at))
        ? nextWordCardId(items, restedWords: restedWords, now: at)
        : null;
    if (nextWord != null) {
      safeWrite(
        _kv,
        wordAddedKey,
        ReviewSchedule.dayOf(at).toIso8601String().substring(0, 10),
      );
    }
    final missing = [
      for (final id in wanted)
        if (!have.contains(id)) CardState.fresh(id),
      if (nextWord != null) CardState.fresh(nextWord),
    ];
    if (missing.isNotEmpty) addAll(missing);
  }

  /// The card id of the next word to learn, or null if none is due to be
  /// added on the day of [now].
  ///
  /// None is added while a word card is still waiting to be seen, or once
  /// one has been seen for the first time today, so there is at most one
  /// new word a day. Words are taken in the order of [newWords], skipping
  /// any with a card already and any in [restedWords].
  static String? nextWordCardId(
    Iterable<CardState> cards, {
    Set<String> restedWords = const {},
    required DateTime now,
  }) {
    final today = ReviewSchedule.dayOf(now);
    final words = [
      for (final c in cards)
        if (RecallCardRef.parse(c.cardId)?.source == RecallCardSource.word) c,
    ];
    if (words.any((c) => c.isNew || c.firstSeen == today)) return null;
    final have = {for (final c in words) c.cardId};
    for (final w in newWords) {
      final id = wordCardId(w.word);
      if (!have.contains(id) && !restedWords.contains(w.word)) return id;
    }
    return null;
  }

  /// The card id for [word]: `word:<word>:meaning`.
  static String wordCardId(String word) => RecallCardRef(
    source: RecallCardSource.word,
    sourceId: word,
    kind: RecallCardKind.meaning,
  ).cardId;

  /// Today's cards: due reviews first, then a few new ones. New word cards
  /// come after every other kind of new card.
  ///
  /// One of the day's new-card places is kept for a photo of the day, so it
  /// comes up soon after the photo-of-the-day screen says it will, even
  /// when many family photos and stories were added first. Once a photo of
  /// the day has been seen for the first time today, the rest wait their
  /// turn (see docs/decisions/daily-photo-order.md).
  List<CardState> today(DateTime now) {
    RecallCardSource? source(CardState c) =>
        RecallCardRef.parse(c.cardId)?.source;
    bool isWord(CardState c) => source(c) == RecallCardSource.word;
    bool isDaily(CardState c) => source(c) == RecallCardSource.daily;
    final day = ReviewSchedule.dayOf(now);
    final dailyFirst = items.any((c) => isDaily(c) && c.firstSeen == day)
        ? null
        : items.where((c) => isDaily(c) && c.isNew).firstOrNull;
    return schedule.pickToday([
      ?dailyFirst,
      ...items.where((c) => !isWord(c) && !identical(c, dailyFirst)),
      ...items.where(isWord),
    ], now);
  }

  /// Records how the person rated [cardId] on the day of [now].
  void rate(String cardId, RecallRating rating, DateTime now) => updateWhere(
    (c) => c.cardId == cardId,
    (c) => schedule.rate(c, rating, now),
  );

  /// Removes every card made from the memory [memoryId].
  void removeMemory(String memoryId) =>
      removeSource(RecallCardSource.memory, memoryId);

  /// Removes every card made from [sourceId] of the given [source].
  void removeSource(RecallCardSource source, String sourceId) =>
      takeSource(source, sourceId);

  /// Removes every card made from [sourceId] of the given [source], and
  /// returns them with their places and progress, for [restore].
  List<(int, CardState)> takeSource(RecallCardSource source, String sourceId) =>
      takeWhere((c) {
        final ref = RecallCardRef.parse(c.cardId);
        return ref != null && ref.source == source && ref.sourceId == sourceId;
      });
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

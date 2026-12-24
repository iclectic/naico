import 'package:cognikit/cognikit.dart';

import 'daily_photo.dart';
import 'family_memory.dart';
import 'persistence.dart';
import 'story.dart';

/// What a recall card asks about.
enum RecallCardKind {
  /// A photo: "Who is this?"
  who,

  /// A photo: "Where was this taken?"
  where,

  /// A story the person told: "What happened?", or a photo of the day:
  /// "What did you photograph on ...?"
  what,
}

/// What a recall card was made from.
enum RecallCardSource {
  /// A family photo.
  memory,

  /// A story the person told.
  story,

  /// A photo of the day.
  daily,
}

/// Which memory, story or photo of the day a card is about, read from its
/// card id.
///
/// Ids look like `memory:<memoryId>:who`, `story:<storyId>:what` or
/// `daily:<photoId>:what`, so a card can always be traced back to what it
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
class RecallStore extends PersistedList<CardState> {
  RecallStore({
    super.store,
    super.initial,
    this.schedule = const ReviewSchedule(),
  }) : super(
         storageKey: 'recall.v1',
         fromJson: CardState.fromJson,
         toJson: (c) => c.toJson(),
       );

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
      for (final s in stories)
        if (!s.skipped && s.title.trim().isNotEmpty)
          id(RecallCardSource.story, s.id, RecallCardKind.what),
      for (final p in DailyPhotoStore.readyForRecall(
        dailyPhotos,
        now ?? DateTime.now(),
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
  void sync(
    Iterable<FamilyMemory> memories,
    Iterable<Story> stories, {
    Iterable<DailyPhoto>? dailyPhotos,
    DateTime? now,
  }) {
    final wanted = cardIdsFor(
      memories,
      stories,
      dailyPhotos: dailyPhotos ?? const [],
      now: now,
    );
    final wantedSet = wanted.toSet();
    bool keep(CardState c) =>
        wantedSet.contains(c.cardId) ||
        (dailyPhotos == null &&
            RecallCardRef.parse(c.cardId)?.source == RecallCardSource.daily);
    if (items.any((c) => !keep(c))) removeWhere((c) => !keep(c));
    final have = {for (final c in items) c.cardId};
    final missing = [
      for (final id in wanted)
        if (!have.contains(id)) CardState.fresh(id),
    ];
    if (missing.isNotEmpty) addAll(missing);
  }

  /// Today's cards: due reviews first, then a few new ones.
  List<CardState> today(DateTime now) => schedule.pickToday(items, now);

  /// Records how the person rated [cardId] on the day of [now].
  void rate(String cardId, RecallRating rating, DateTime now) => updateWhere(
    (c) => c.cardId == cardId,
    (c) => schedule.rate(c, rating, now),
  );

  /// Removes every card made from the memory [memoryId].
  void removeMemory(String memoryId) =>
      removeSource(RecallCardSource.memory, memoryId);

  /// Removes every card made from [sourceId] of the given [source].
  void removeSource(RecallCardSource source, String sourceId) {
    bool matches(CardState c) {
      final ref = RecallCardRef.parse(c.cardId);
      return ref != null && ref.source == source && ref.sourceId == sourceId;
    }

    if (items.any(matches)) removeWhere(matches);
  }
}

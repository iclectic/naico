import 'package:cognikit/cognikit.dart';

import 'family_memory.dart';
import 'persistence.dart';
import 'story.dart';

/// What a recall card asks about.
enum RecallCardKind {
  /// A photo: "Who is this?"
  who,

  /// A photo: "Where was this taken?"
  where,

  /// A story the person told: "What happened?"
  what,
}

/// Which memory or story a card is about, read from its card id.
///
/// Ids look like `memory:<memoryId>:who` or `story:<storyId>:what`, so a
/// card can always be traced back to what it came from.
class RecallCardRef {
  const RecallCardRef({
    required this.fromStory,
    required this.sourceId,
    required this.kind,
  });

  final bool fromStory;
  final String sourceId;
  final RecallCardKind kind;

  String get cardId =>
      '${fromStory ? 'story' : 'memory'}:$sourceId:${kind.name}';

  /// Null if [cardId] is not a recall card id this version understands.
  static RecallCardRef? parse(String cardId) {
    final first = cardId.indexOf(':');
    final last = cardId.lastIndexOf(':');
    if (first <= 0 || last <= first) return null;
    final source = cardId.substring(0, first);
    final kind = RecallCardKind.values.asNameMap()[cardId.substring(last + 1)];
    if (kind == null || (source != 'memory' && source != 'story')) return null;
    return RecallCardRef(
      fromStory: source == 'story',
      sourceId: cardId.substring(first + 1, last),
      kind: kind,
    );
  }
}

/// Recall card progress, saved on the device.
///
/// Cards are made from the family's photos (who and where) and from the
/// person's own stories (what happened). Resting photos have no cards.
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

  /// The card ids [memories] and [stories] should have, new ones in the
  /// order they will first be shown: faces first, then stories, then places.
  static List<String> cardIdsFor(
    Iterable<FamilyMemory> memories,
    Iterable<Story> stories,
  ) {
    // "Who is this?" and "Where was this taken?" need the photo itself.
    final active = [
      for (final m in memories)
        if (!m.resting && (m.imagePath?.isNotEmpty ?? false)) m,
    ];
    String id(bool story, String source, RecallCardKind kind) =>
        RecallCardRef(fromStory: story, sourceId: source, kind: kind).cardId;
    return [
      for (final m in active)
        if (m.personName.trim().isNotEmpty) id(false, m.id, RecallCardKind.who),
      for (final s in stories)
        if (s.title.trim().isNotEmpty) id(true, s.id, RecallCardKind.what),
      for (final m in active)
        if (m.place.trim().isNotEmpty) id(false, m.id, RecallCardKind.where),
    ];
  }

  /// Brings the cards in line with [memories] and [stories]: adds new cards
  /// for new ones, and removes cards for anything deleted or resting.
  /// Progress on the remaining cards is kept.
  void sync(Iterable<FamilyMemory> memories, Iterable<Story> stories) {
    final wanted = cardIdsFor(memories, stories);
    final wantedSet = wanted.toSet();
    if (items.any((c) => !wantedSet.contains(c.cardId))) {
      removeWhere((c) => !wantedSet.contains(c.cardId));
    }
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
  void removeMemory(String memoryId) {
    bool fromMemory(CardState c) {
      final ref = RecallCardRef.parse(c.cardId);
      return ref != null && !ref.fromStory && ref.sourceId == memoryId;
    }

    if (items.any(fromMemory)) removeWhere(fromMemory);
  }
}

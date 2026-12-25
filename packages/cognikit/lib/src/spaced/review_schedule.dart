/// Spaced review for recall cards: when each card should come back.
///
/// Everything here works in local calendar days, never in 24-hour
/// durations, so a card due "in 1 day" is due tomorrow whatever the time,
/// and clock changes cannot move a card to the wrong day.
library;

/// How well the person recalled a card, in their own judgement.
enum RecallRating {
  /// Recalled it.
  gotIt,

  /// Recalled some of it.
  partly,

  /// Did not recall it this time.
  notThisTime,
}

/// The intervals and daily limit, kept in one place.
class ReviewSchedule {
  /// Creates a schedule. [newCardsPerDay] must not be negative and
  /// [reviewsPerDay] must be at least 1.
  const ReviewSchedule({
    this.intervalDays = defaultIntervalDays,
    this.newCardsPerDay = defaultNewCardsPerDay,
    this.reviewsPerDay = defaultReviewsPerDay,
  }) : assert(newCardsPerDay >= 0),
       assert(reviewsPerDay > 0);

  /// Days until the next review, by step: after the first try the card
  /// comes back in 1 day, then 3, 7, 14, 30 and then every 60 days.
  static const defaultIntervalDays = [1, 3, 7, 14, 30, 60];

  /// At most this many cards are seen for the first time each day.
  static const defaultNewCardsPerDay = 5;

  /// At most this many due reviews are shown in one day, oldest first, so a
  /// long break never ends in a pile of cards. The rest wait for later days.
  static const defaultReviewsPerDay = 20;

  /// Days until the next review at each step, from the first step on.
  /// Must not be empty.
  final List<int> intervalDays;

  /// The usual number of cards seen for the first time each day.
  final int newCardsPerDay;

  /// The most due reviews shown in one day.
  final int reviewsPerDay;

  /// The index of the last, longest step in [intervalDays].
  int get lastStep => intervalDays.length - 1;

  /// Midnight local time on the day of [d].
  static DateTime dayOf(DateTime d) {
    final local = d.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// The calendar day [days] after [day] (local midnight). Uses calendar
  /// arithmetic, so a clock change in between does not shift the day.
  static DateTime addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);

  /// The card's state after being rated [rating] on the day of [now].
  ///
  /// - A new card goes to the first step (1 day), whatever the rating.
  /// - Got it moves to the next interval (staying at the longest).
  /// - Partly repeats the same interval.
  /// - Not this time goes back to the first interval.
  CardState rate(CardState card, RecallRating rating, DateTime now) {
    final today = dayOf(now);
    // Clamped, so a step saved by a version with more intervals still works.
    final current = card.step?.clamp(0, lastStep);
    final step = switch ((current, rating)) {
      (null, _) => 0,
      (final s?, RecallRating.gotIt) => s >= lastStep ? lastStep : s + 1,
      (final s?, RecallRating.partly) => s,
      (_, RecallRating.notThisTime) => 0,
    };
    return CardState(
      cardId: card.cardId,
      step: step,
      dueDate: ReviewSchedule.addDays(today, intervalDays[step]),
      lastRating: rating,
      firstSeen: card.firstSeen ?? today,
      lastSeen: today,
    );
  }

  /// Cards whose review is due on or before the day of [now], oldest due
  /// first. New cards are not included.
  List<CardState> due(Iterable<CardState> cards, DateTime now) =>
      [
        for (final c in cards)
          if (c.isDue(now)) c,
      ]..sort((a, b) {
        final byDate = a.dueDate!.compareTo(b.dueDate!);
        return byDate != 0 ? byDate : a.cardId.compareTo(b.cardId);
      });

  /// Today's cards: due reviews first (up to [reviewsPerDay] a day, less
  /// any already done today), then new cards in the order
  /// given, up to [newLimit] (defaults to [newCardsPerDay]) less any new
  /// cards already started today.
  List<CardState> pickToday(
    Iterable<CardState> cards,
    DateTime now, {
    int? newLimit,
  }) {
    final today = dayOf(now);
    final limit = newLimit ?? newCardsPerDay;
    final startedToday = cards.where((c) => c.firstSeen == today).length;
    final room = limit - startedToday;
    // Reviews already done today (not counting cards first seen today)
    // use up today's allowance, so a second visit doesn't bring 20 more.
    final reviewedToday = cards
        .where((c) => c.lastSeen == today && c.firstSeen != today)
        .length;
    final reviewRoom = reviewsPerDay - reviewedToday;
    return [
      if (reviewRoom > 0) ...due(cards, now).take(reviewRoom),
      if (room > 0) ...cards.where((c) => c.isNew).take(room),
    ];
  }
}

/// Where one card is in its review schedule.
class CardState {
  /// Creates a card's state. Use [CardState.fresh] for a card never tried.
  const CardState({
    required this.cardId,
    this.step,
    this.dueDate,
    this.lastRating,
    this.firstSeen,
    this.lastSeen,
  });

  /// A card that has never been tried.
  const CardState.fresh(this.cardId)
    : step = null,
      dueDate = null,
      lastRating = null,
      firstSeen = null,
      lastSeen = null;

  /// The id of the card this state belongs to.
  final String cardId;

  /// Index into [ReviewSchedule.intervalDays]; null until the first try.
  final int? step;

  /// The local calendar day the card is next due (midnight, local time);
  /// null until the first try.
  final DateTime? dueDate;

  /// The rating given at the last try; null until the first try.
  final RecallRating? lastRating;

  /// The day the card was first tried.
  final DateTime? firstSeen;

  /// The day the card was last tried.
  final DateTime? lastSeen;

  /// Whether the card has never been tried.
  bool get isNew => step == null;

  /// True once the card's due day has arrived.
  bool isDue(DateTime now) =>
      dueDate != null && !dueDate!.isAfter(ReviewSchedule.dayOf(now));

  /// The state as a JSON-encodable map, with days written as `YYYY-MM-DD`.
  Map<String, Object?> toJson() => {
    'cardId': cardId,
    'step': step,
    'due': _day(dueDate),
    'lastRating': lastRating?.name,
    'firstSeen': _day(firstSeen),
    'lastSeen': _day(lastSeen),
  };

  /// Reads a state written by [toJson]. Days are read as local midnight,
  /// and an unknown rating name is read as null.
  factory CardState.fromJson(Map<String, Object?> json) => CardState(
    cardId: json['cardId']! as String,
    step: json['step'] as int?,
    dueDate: _parseDay(json['due'] as String?),
    lastRating: RecallRating.values.asNameMap()[json['lastRating']],
    firstSeen: _parseDay(json['firstSeen'] as String?),
    lastSeen: _parseDay(json['lastSeen'] as String?),
  );

  @override
  bool operator ==(Object other) =>
      other is CardState &&
      other.cardId == cardId &&
      other.step == step &&
      other.dueDate == dueDate &&
      other.lastRating == lastRating &&
      other.firstSeen == firstSeen &&
      other.lastSeen == lastSeen;

  @override
  int get hashCode =>
      Object.hash(cardId, step, dueDate, lastRating, firstSeen, lastSeen);

  @override
  String toString() =>
      'CardState($cardId, step: $step, due: ${_day(dueDate)}, '
      'last: ${lastRating?.name})';
}

/// Days are stored as `YYYY-MM-DD`, with no time or zone.
String? _day(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

DateTime? _parseDay(String? s) {
  if (s == null) return null;
  final parts = s.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

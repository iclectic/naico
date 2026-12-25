/// The four rotating challenges.
enum ChallengeKind {
  /// Practical sums with money and time.
  maths('challenge_maths', 'Everyday maths'),

  /// "What comes next?" number and picture sequences.
  patterns('challenge_patterns', 'Patterns'),

  /// Word questions: odd one out and word clues.
  words('challenge_words', 'Words'),

  /// Answering about numbers under a rule that changes with the box.
  switching('challenge_switching', 'Switching');

  const ChallengeKind(this.taskId, this.title);

  /// The task id the challenge's sessions are saved under.
  final String taskId;

  /// A short title for a menu or card.
  final String title;

  /// The challenge saved under [taskId], or null if none matches.
  static ChallengeKind? fromTaskId(String taskId) {
    for (final k in values) {
      if (k.taskId == taskId) return k;
    }
    return null;
  }
}

/// Picks the day's challenge from the date, so everyone sees the same one
/// on the same day and it needs no stored state.
///
/// The challenges take turns day by day, so any four days in a row cover
/// all four, and so does every week.
abstract final class ChallengeRotation {
  /// The challenge for the calendar day of [date]. Only the year, month and
  /// day are used, so the time and time zone of [date] do not matter.
  static ChallengeKind forDate(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    final days = day.difference(DateTime.utc(1970)).inDays;
    return ChallengeKind.values[days % ChallengeKind.values.length];
  }
}

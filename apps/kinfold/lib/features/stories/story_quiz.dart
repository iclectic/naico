import 'dart:math';

import '../../data/story.dart';
import '../recall/recall_quiz.dart';
import '../../clock.dart';

typedef StoryQuestion = RecallQuestion<Story>;

/// Asks about details of stories the player told on earlier days.
///
/// Only stories from before today are used, so every question tests
/// recall after a delay of at least one night's sleep.
class StoryQuizGenerator {
  StoryQuizGenerator(
    this._random, {
    this.optionCount = 3,
    this.recentLimit = 10,
    DateTime? now,
  }) : _now = now ?? AppClock.now();

  final Random _random;
  final int optionCount;

  /// Questions come from this many most recent eligible stories.
  final int recentLimit;
  final DateTime _now;

  /// Stories old enough to ask about.
  List<Story> eligible(List<Story> stories) =>
      stories.where((s) => _daysAgo(s.toldAt) >= 1).toList()
        ..sort((a, b) => b.toldAt.compareTo(a.toldAt));

  List<StoryQuestion> build(
    List<Story> stories, {
    int count = 5,
    Iterable<String> extraNames = const [],
    Iterable<String> extraPlaces = const [],
  }) {
    final pool = eligible(stories).take(recentLimit).toList()..shuffle(_random);
    if (pool.isEmpty) return const [];
    final questions = <StoryQuestion>[];
    for (var i = 0; questions.length < count && i < count * 3; i++) {
      final story = pool[i % pool.length];
      for (final kind in [
        ...['who', 'where', 'which'],
      ]..shuffle(_random)) {
        final q = _question(story, kind, stories, extraNames, extraPlaces);
        if (q != null) {
          questions.add(q);
          break;
        }
      }
    }
    return questions;
  }

  StoryQuestion? _question(
    Story story,
    String kind,
    List<Story> all,
    Iterable<String> extraNames,
    Iterable<String> extraPlaces,
  ) {
    final when = toldPhrase(story.toldAt, _now);
    final others = all.where((s) => s.id != story.id);
    final (
      String prompt,
      String answer,
      Iterable<String> candidates,
    ) = switch (kind) {
      'who' => (
        'In the story you told $when, "${story.title}", who was there?',
        story.who,
        [...others.map((s) => s.who), ...extraNames],
      ),
      'where' => (
        'In the story you told $when, "${story.title}", where were you?',
        story.where,
        [...others.map((s) => s.where), ...extraPlaces],
      ),
      _ => (
        'Which story did you tell $when?',
        story.title,
        // Ambiguous if another story was told the same day.
        others.any((s) => _sameDay(s.toldAt, story.toldAt))
            ? const <String>[]
            : others.map((s) => s.title),
      ),
    };
    // A title like "Video call with Amara" would give away "who was there?",
    // and "The church harvest" would hint at "St Peter's church".
    if (kind != 'which' && _sharesKeyWord(story.title, answer)) return null;
    // "Who was there?" and "Where was it?" can be left empty.
    if (answer.trim().isEmpty) return null;
    final options = buildOptions(
      answer,
      candidates.where((c) => c.trim().isNotEmpty),
      _random,
      count: optionCount,
    );
    if (options == null) return null;
    return StoryQuestion(
      source: story,
      kind: kind,
      prompt: prompt,
      options: options,
      answer: answer,
    );
  }

  int _daysAgo(DateTime d) => _dayNumber(_now) - _dayNumber(d);
}

/// Whether any word of four or more letters in [answer] appears in [title].
bool _sharesKeyWord(String title, String answer) {
  Set<String> words(String s) => s
      .toLowerCase()
      .split(RegExp(r"[^a-z0-9\u00C0-\u024F']+"))
      .map((w) => w.replaceAll(RegExp(r"'s$"), ''))
      .where((w) => w.length >= 4)
      .toSet();
  return words(answer).intersection(words(title)).isNotEmpty;
}

bool _sameDay(DateTime a, DateTime b) => _dayNumber(a) == _dayNumber(b);

/// Whole days since an epoch, ignoring time of day and daylight saving.
int _dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "today", "yesterday", "on Monday" (within a week) or "on 3 December".
String toldPhrase(DateTime told, DateTime now) {
  final days = _dayNumber(now) - _dayNumber(told);
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 7) return 'on ${_weekdays[told.weekday - 1]}';
  return 'on ${told.day} ${_months[told.month - 1]}';
}

import 'dart:convert';

import '../../data/persistence.dart';
import '../challenges/todays_challenge.dart';
import '../games/game_catalog.dart' show visualOnlyTaskIds;
import '../recall_cards/recall_cards_screen.dart';
import '../speed/quick_look_game.dart';

import 'package:cognikit/cognikit.dart' show StroopTask;

import '../../clock.dart';

/// A short or standard session: a fixed order of exercises.
enum SessionKind {
  short(
    title: 'Short session',
    minutes: 12,
    taskIds: [
      QuickLookGame.taskId,
      RecallCardsScreen.taskId,
      TodaysChallenge.taskId,
    ],
  ),
  standard(
    title: 'Standard session',
    minutes: 30,
    taskIds: [
      QuickLookGame.taskId,
      RecallCardsScreen.taskId,
      TodaysChallenge.taskId,
      QuickLookGame.taskId,
      // Memory Lane and Story Recall stay in Exercises but not in sessions,
      // which follow the try-first recall cards instead
      // (docs/decisions/quizzes-and-cards.md).
      StroopTask.taskId,
    ],
  );

  const SessionKind({
    required this.title,
    required this.minutes,
    required this.taskIds,
  });

  final String title;

  /// Roughly how long it takes, for the button label.
  final int minutes;

  /// Speed first, then recall, then the day's challenge.
  final List<String> taskIds;

  /// The exercises for this session. With a screen reader on, those that
  /// can only be followed by sight are left out.
  List<String> taskIdsFor({required bool screenReader}) => screenReader
      ? [
          for (final id in taskIds)
            if (!visualOnlyTaskIds.contains(id)) id,
        ]
      : taskIds;
}

/// Where today's session got to, so it can be carried on later the same
/// day. Saved after every exercise.
class SessionProgress {
  const SessionProgress({
    required this.kind,
    required this.day,
    required this.nextIndex,
    this.screenReader = false,
  });

  static const storageKey = 'session.current.v1';

  final SessionKind kind;
  final DateTime day;

  /// The exercise to do next.
  final int nextIndex;

  /// The session was planned for someone using a screen reader, so it
  /// leaves out the exercises that can only be followed by sight.
  final bool screenReader;

  /// The exercises in this session, in order.
  List<String> get taskIds => kind.taskIdsFor(screenReader: screenReader);

  bool get finished => nextIndex >= taskIds.length;

  static DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  /// The saved session, or null when none is saved or it cannot be read.
  static (SessionProgress, Map<String, Object?>)? _read(KeyValueStore store) {
    final raw = store.read(storageKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      final progress = SessionProgress(
        kind: SessionKind.values.byName(json['kind']! as String),
        day: DateTime.parse(json['day']! as String),
        nextIndex: json['nextIndex']! as int,
        screenReader: json['screenReader'] == true,
      );
      return (progress, json);
    } on Object {
      return null;
    }
  }

  /// The session finished today, or null when none has been.
  static SessionKind? finishedToday(KeyValueStore store, {DateTime? now}) {
    final (progress, json) = _read(store) ?? (null, null);
    if (progress == null || json == null) return null;
    // Saved with an exercise still to do: not done, even if an update has
    // since made the session shorter.
    if (json['next'] != null) return null;
    final today = dayOf(now ?? AppClock.now());
    return progress.day == today && progress.finished ? progress.kind : null;
  }

  /// Today's unfinished session, or null.
  ///
  /// With [screenReader] on, a session planned without one is not offered,
  /// as what is left of it may need sight: a new session starts instead.
  static SessionProgress? unfinishedToday(
    KeyValueStore store, {
    DateTime? now,
    bool screenReader = false,
  }) {
    final (progress, json) = _read(store) ?? (null, null);
    if (progress == null || json == null) return null;
    final today = dayOf(now ?? AppClock.now());
    if (progress.day != today || progress.finished) return null;
    if (progress.nextIndex <= 0) return null;
    if (screenReader && !progress.screenReader) return null;
    // After an update that changed the session's exercises, the saved
    // place may point somewhere else: start again instead.
    // Places saved before 'next' was recorded are accepted as they are.
    final next = json['next'];
    if (next != null && next != progress.taskIds[progress.nextIndex]) {
      return null;
    }
    return progress;
  }

  void save(KeyValueStore store) => safeWrite(
    store,
    storageKey,
    jsonEncode({
      'kind': kind.name,
      'day':
          '${day.year.toString().padLeft(4, '0')}-'
          '${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}',
      'nextIndex': nextIndex,
      if (screenReader) 'screenReader': true,
      if (!finished) 'next': taskIds[nextIndex],
    }),
  );
}

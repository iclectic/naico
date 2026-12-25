import 'dart:convert';

import '../../data/persistence.dart';
import '../challenges/todays_challenge.dart';
import '../memory_lane/memory_lane_game.dart';
import '../recall_cards/recall_cards_screen.dart';
import '../speed/quick_look_game.dart';

import 'package:cognikit/cognikit.dart' show StroopTask;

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
      MemoryLaneGame.taskId,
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
}

/// Where today's session got to, so it can be carried on later the same
/// day. Saved after every exercise.
class SessionProgress {
  const SessionProgress({
    required this.kind,
    required this.day,
    required this.nextIndex,
  });

  static const storageKey = 'session.current.v1';

  final SessionKind kind;
  final DateTime day;

  /// The exercise to do next.
  final int nextIndex;

  bool get finished => nextIndex >= kind.taskIds.length;

  static DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  /// The session finished today, or null when none has been.
  static SessionKind? finishedToday(KeyValueStore store, {DateTime? now}) {
    final raw = store.read(storageKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      final progress = SessionProgress(
        kind: SessionKind.values.byName(json['kind']! as String),
        day: DateTime.parse(json['day']! as String),
        nextIndex: json['nextIndex']! as int,
      );
      final today = dayOf(now ?? DateTime.now());
      return progress.day == today && progress.finished ? progress.kind : null;
    } on Object {
      return null;
    }
  }

  /// Today's unfinished session, or null.
  static SessionProgress? unfinishedToday(
    KeyValueStore store, {
    DateTime? now,
  }) {
    final raw = store.read(storageKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      final progress = SessionProgress(
        kind: SessionKind.values.byName(json['kind']! as String),
        day: DateTime.parse(json['day']! as String),
        nextIndex: json['nextIndex']! as int,
      );
      final today = dayOf(now ?? DateTime.now());
      if (progress.day != today || progress.finished) return null;
      if (progress.nextIndex <= 0) return null;
      // After an update that changed the session's exercises, the saved
      // place may point somewhere else: start again instead.
      // Places saved before 'next' was recorded are accepted as they are.
      final next = json['next'];
      if (next != null && next != progress.kind.taskIds[progress.nextIndex]) {
        return null;
      }
      return progress;
    } on Object {
      return null;
    }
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
      if (!finished) 'next': kind.taskIds[nextIndex],
    }),
  );
}

/// The broad cognitive ability a task mainly exercises.
enum CognitiveDomain {
  /// How quickly things are noticed and responded to.
  processingSpeed,

  /// Keeping focus on what matters and ignoring distractions.
  attention,

  /// Holding and updating information for a few seconds.
  workingMemory,

  /// Remembering things seen or heard earlier.
  episodicMemory,

  /// Planning, switching between rules and holding back habits.
  executiveFunction,
}

/// One response (or missed response) within a task.
class Trial {
  /// Creates a trial. Leave [reactionTime] null when there was no response.
  const Trial({
    required this.correct,
    this.reactionTime,
    this.condition,
    this.data,
  });

  /// Whether the person responded correctly. A missed response or a false
  /// start counts as incorrect.
  final bool correct;

  /// Time from stimulus to response. Null when there was no response.
  final Duration? reactionTime;

  /// Optional task-specific label, such as `congruent` / `incongruent` for
  /// Stroop or `target` / `nontarget` for n-back.
  final String? condition;

  /// Optional task-specific details, such as the display time of a speed
  /// exercise trial. Must be JSON-encodable. Left out of [toJson] when null,
  /// so sessions without it serialise exactly as before.
  final Map<String, Object?>? data;

  static const _dayMs = 24 * 60 * 60 * 1000;

  /// The trial as a JSON-encodable map, with the reaction time stored in
  /// milliseconds under `rtMs`.
  Map<String, Object?> toJson() => {
    'correct': correct,
    'rtMs': switch (reactionTime) {
      final rt? => rt.inMicroseconds / 1000,
      null => null,
    },
    'condition': condition,
    if (data != null) 'data': data,
  };

  /// Reads a trial written by [toJson].
  ///
  /// A reaction time that cannot be real (negative, not a finite number,
  /// or over a day, as damaged data might hold) is read as no reaction
  /// time, so the rest of the trial is kept.
  factory Trial.fromJson(Map<String, Object?> json) {
    final rtMs = json['rtMs'] as num?;
    final plausible =
        rtMs != null && rtMs.isFinite && rtMs >= 0 && rtMs <= _dayMs;
    return Trial(
      correct: json['correct']! as bool,
      reactionTime: plausible
          ? Duration(microseconds: (rtMs * 1000).round())
          : null,
      condition: json['condition'] as String?,
      data: (json['data'] as Map?)?.cast<String, Object?>(),
    );
  }
}

/// A completed run of one task: the unit that gets stored and trended.
class TaskSession {
  /// Creates a session. [trials] is copied and cannot be changed
  /// afterwards.
  TaskSession({
    required this.taskId,
    required this.domain,
    required this.startedAt,
    required List<Trial> trials,
  }) : trials = List.unmodifiable(trials);

  /// Which task was run, such as `challenge_maths`. Sessions are grouped
  /// by this id.
  final String taskId;

  /// The broad area the task mainly exercises.
  final CognitiveDomain domain;

  /// When the session began.
  final DateTime startedAt;

  /// Every trial in the order it happened.
  final List<Trial> trials;

  /// How many trials were answered correctly.
  int get correctCount => trials.where((t) => t.correct).length;

  /// Proportion of trials answered correctly, from 0 to 1.
  double get accuracy => trials.isEmpty ? 0 : correctCount / trials.length;

  /// The session as a JSON-encodable map, including every trial.
  Map<String, Object?> toJson() => {
    'taskId': taskId,
    'domain': domain.name,
    'startedAt': startedAt.toIso8601String(),
    'trials': [for (final t in trials) t.toJson()],
  };

  /// Reads a session written by [toJson].
  ///
  /// An unknown domain name, such as one saved by a newer version, is read
  /// as [CognitiveDomain.attention] so the session is kept.
  factory TaskSession.fromJson(Map<String, Object?> json) => TaskSession(
    taskId: json['taskId']! as String,
    // A domain this version does not know (say, saved by a newer version)
    // must not lose the whole session: the task id identifies it anyway.
    domain:
        CognitiveDomain.values.asNameMap()[json['domain']] ??
        CognitiveDomain.attention,
    startedAt: DateTime.parse(json['startedAt']! as String),
    trials: [
      for (final t in json['trials']! as List<Object?>)
        Trial.fromJson(t! as Map<String, Object?>),
    ],
  );
}

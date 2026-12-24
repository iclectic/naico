/// The broad cognitive ability a task mainly exercises.
enum CognitiveDomain {
  processingSpeed,
  attention,
  workingMemory,
  episodicMemory,
  executiveFunction,
}

/// One response (or missed response) within a task.
class Trial {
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

  Map<String, Object?> toJson() => {
    'correct': correct,
    'rtMs': switch (reactionTime) {
      final rt? => rt.inMicroseconds / 1000,
      null => null,
    },
    'condition': condition,
    if (data != null) 'data': data,
  };

  factory Trial.fromJson(Map<String, Object?> json) {
    final rtMs = json['rtMs'] as num?;
    return Trial(
      correct: json['correct']! as bool,
      reactionTime: rtMs == null
          ? null
          : Duration(microseconds: (rtMs * 1000).round()),
      condition: json['condition'] as String?,
      data: (json['data'] as Map?)?.cast<String, Object?>(),
    );
  }
}

/// A completed run of one task: the unit that gets stored and trended.
class TaskSession {
  TaskSession({
    required this.taskId,
    required this.domain,
    required this.startedAt,
    required List<Trial> trials,
  }) : trials = List.unmodifiable(trials);

  final String taskId;
  final CognitiveDomain domain;
  final DateTime startedAt;
  final List<Trial> trials;

  int get correctCount => trials.where((t) => t.correct).length;

  /// Proportion of trials answered correctly, from 0 to 1.
  double get accuracy => trials.isEmpty ? 0 : correctCount / trials.length;

  Map<String, Object?> toJson() => {
    'taskId': taskId,
    'domain': domain.name,
    'startedAt': startedAt.toIso8601String(),
    'trials': [for (final t in trials) t.toJson()],
  };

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

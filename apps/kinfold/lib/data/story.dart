import 'persistence.dart';

/// A short memory the player tells about their own day or past.
///
/// Story Recall later asks about these details. Remembering something after a
/// delay (delayed recall) is among the measures most sensitive to early
/// memory change, which makes this the heart of Kinfold's tracking.
class Story {
  const Story({
    required this.id,
    required this.toldAt,
    required this.title,
    required this.text,
    required this.who,
    required this.where,
  });

  final String id;
  final DateTime toldAt;

  /// A short name for the story, e.g. "Lunch with Grace".
  final String title;
  final String text;

  /// Who was there.
  final String who;

  /// Where it happened.
  final String where;

  Map<String, Object?> toJson() => {
    'id': id,
    'toldAt': toldAt.toIso8601String(),
    'title': title,
    'text': text,
    'who': who,
    'where': where,
  };

  factory Story.fromJson(Map<String, Object?> json) => Story(
    id: json['id']! as String,
    toldAt: DateTime.parse(json['toldAt']! as String),
    title: json['title']! as String,
    text: json['text']! as String,
    who: json['who']! as String,
    where: json['where']! as String,
  );
}

class StoryRepository extends PersistedList<Story> {
  StoryRepository({super.store, super.initial})
    : super(
        storageKey: 'stories.v1',
        fromJson: Story.fromJson,
        toJson: (s) => s.toJson(),
      );

  List<Story> get stories => items;

  bool toldToday({DateTime? now}) {
    final n = now ?? DateTime.now();
    return items.any(
      (s) =>
          s.toldAt.year == n.year &&
          s.toldAt.month == n.month &&
          s.toldAt.day == n.day,
    );
  }
}

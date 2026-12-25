import 'persistence.dart';
import '../clock.dart';

/// A short memory the player tells about their own day or past.
///
/// Story Recall later asks about these details, so the person practises
/// recalling something after a delay.
class Story {
  const Story({
    required this.id,
    required this.toldAt,
    required this.title,
    required this.text,
    required this.who,
    required this.where,
    this.skipped = false,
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

  /// True when the person chose to skip this story in recall cards. The
  /// story itself stays in the app.
  final bool skipped;

  /// A copy with [skipped] changed.
  Story withSkipped(bool skipped) => Story(
    id: id,
    toldAt: toldAt,
    title: title,
    text: text,
    who: who,
    where: where,
    skipped: skipped,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'toldAt': toldAt.toIso8601String(),
    'title': title,
    'text': text,
    'who': who,
    'where': where,
    'skipped': skipped,
  };

  factory Story.fromJson(Map<String, Object?> json) => Story(
    id: json['id']! as String,
    toldAt: DateTime.parse(json['toldAt']! as String),
    title: json['title']! as String,
    text: json['text']! as String,
    who: json['who']! as String,
    where: json['where']! as String,
    // Saved before skipping existed: not skipped.
    skipped: json['skipped'] as bool? ?? false,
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

  /// Leaves a story out of recall cards, or brings it back.
  void setSkipped(String id, {required bool skipped}) =>
      updateWhere((s) => s.id == id, (s) => s.withSkipped(skipped));

  /// Puts [story] in place of the saved story with the same id, keeping its
  /// place in the list. Does nothing if no story has that id.
  void replace(Story story) =>
      updateWhere((s) => s.id == story.id, (_) => story);

  void remove(String id) => removeWhere((s) => s.id == id);

  bool toldToday({DateTime? now}) {
    final n = now ?? AppClock.now();
    return items.any(
      (s) =>
          s.toldAt.year == n.year &&
          s.toldAt.month == n.month &&
          s.toldAt.day == n.day,
    );
  }
}

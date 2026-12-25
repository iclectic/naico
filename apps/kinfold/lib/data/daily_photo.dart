import 'package:cognikit/cognikit.dart';

import 'persistence.dart';
import '../clock.dart';

/// A photo the person took of something they noticed on one day, with a
/// short note in their own words.
///
/// A few days later it comes back as a recall card: "What did you
/// photograph on Wednesday 10 June?"
class DailyPhoto {
  const DailyPhoto({
    required this.id,
    required this.takenOn,
    required this.imagePath,
    required this.note,
    this.resting = false,
  });

  final String id;

  /// The local calendar day the photo was taken (midnight).
  final DateTime takenOn;

  /// Where the photo is kept, as saved by [PhotoStore.pick].
  final String imagePath;

  /// One short sentence: what it is, and where.
  final String note;

  /// True when the person has rested it: it is left out of recall cards.
  final bool resting;

  DailyPhoto withResting(bool resting) => DailyPhoto(
    id: id,
    takenOn: takenOn,
    imagePath: imagePath,
    note: note,
    resting: resting,
  );

  DailyPhoto withNote(String note) => DailyPhoto(
    id: id,
    takenOn: takenOn,
    imagePath: imagePath,
    note: note,
    resting: resting,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'takenOn': dayString(takenOn),
    'imagePath': imagePath,
    'note': note,
    'resting': resting,
  };

  factory DailyPhoto.fromJson(Map<String, Object?> json) => DailyPhoto(
    id: json['id']! as String,
    takenOn: parseDay(json['takenOn']! as String),
    imagePath: json['imagePath']! as String,
    note: json['note'] as String? ?? '',
    resting: json['resting'] as bool? ?? false,
  );

  /// `YYYY-MM-DD`, with no time or zone.
  static String dayString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime parseDay(String s) {
    final parts = s.split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }
}

/// Photos of the day, saved on the device. At most one per day.
class DailyPhotoStore extends PersistedList<DailyPhoto> {
  DailyPhotoStore({super.store, super.initial})
    : super(
        storageKey: 'daily_photos.v1',
        fromJson: DailyPhoto.fromJson,
        toJson: (p) => p.toJson(),
        order: (a, b) => a.takenOn.compareTo(b.takenOn),
      );

  /// A photo becomes a recall card this many days after it was taken.
  static const recallAfterDays = 3;

  List<DailyPhoto> get photos => items;

  /// The photo taken on the day of [now], if there is one.
  DailyPhoto? takenOn(DateTime now) {
    final day = ReviewSchedule.dayOf(now);
    for (final p in items) {
      if (p.takenOn == day) return p;
    }
    return null;
  }

  bool takenToday({DateTime? now}) => takenOn(now ?? AppClock.now()) != null;

  /// Saves today's photo. Returns false, saving nothing, if a photo has
  /// already been taken on the day of [now].
  bool addToday({
    required String imagePath,
    required String note,
    required DateTime now,
  }) {
    if (takenOn(now) != null) return false;
    add(
      DailyPhoto(
        id: now.microsecondsSinceEpoch.toString(),
        takenOn: ReviewSchedule.dayOf(now),
        imagePath: imagePath,
        note: note.trim(),
      ),
    );
    return true;
  }

  /// Rests a photo (leaves it out of recall cards) or uses it again.
  void setResting(String id, {required bool resting}) =>
      updateWhere((p) => p.id == id, (p) => p.withResting(resting));

  /// Changes the note on the photo with [id]. An empty note is ignored.
  void setNote(String id, String note) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return;
    updateWhere((p) => p.id == id, (p) => p.withNote(trimmed));
  }

  /// Removes the photo with [id]. Its file and recall card are the
  /// caller's to remove.
  void remove(String id) {
    if (items.any((p) => p.id == id)) removeWhere((p) => p.id == id);
  }

  /// Photos old enough to be recall cards on the day of [now]: taken at
  /// least [recallAfterDays] calendar days before, and not resting.
  static Iterable<DailyPhoto> readyForRecall(
    Iterable<DailyPhoto> photos,
    DateTime now,
  ) {
    final cutoff = ReviewSchedule.addDays(
      ReviewSchedule.dayOf(now),
      -recallAfterDays,
    );
    return photos.where(
      (p) => !p.resting && p.imagePath.isNotEmpty && !p.takenOn.isAfter(cutoff),
    );
  }
}

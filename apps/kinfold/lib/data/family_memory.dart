/// A photo-and-story memory added by a family member.
///
/// Memory Lane turns these into "Who? Where? When?" questions, so the person
/// playing is quizzed on their own life, not on strangers' faces.
class FamilyMemory {
  const FamilyMemory({
    required this.id,
    required this.personName,
    required this.relationship,
    required this.place,
    required this.year,
    required this.caption,
    required this.addedBy,
    this.scene = MemoryScene.home,
    this.imagePath,
  });

  final String id;

  /// Who is in the photo, e.g. "Amara".
  final String personName;

  /// How they relate to the player, e.g. "your granddaughter".
  final String relationship;

  final String place;
  final int year;

  /// The story behind the photo, shown after each answer as a reminiscence
  /// prompt.
  final String caption;

  /// Family member who shared it.
  final String addedBy;

  /// Used for a placeholder illustration until a real photo is attached.
  final MemoryScene scene;

  /// Local path of the photo. Null until photo picking is implemented.
  final String? imagePath;
}

enum MemoryScene { home, beach, party, garden, travel, school }

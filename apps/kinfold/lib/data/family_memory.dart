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
    this.resting = false,
  });

  final String id;

  /// Who is in the photo, e.g. "Amara".
  final String personName;

  /// How they relate to the player, e.g. "your granddaughter". Optional:
  /// may be empty.
  final String relationship;

  /// Where the photo was taken. Optional: empty when not given.
  final String place;

  /// The year the photo was taken. Optional: 0 when not given.
  final int year;

  /// The story behind the photo, shown after each answer as a reminiscence
  /// prompt. Optional: may be empty.
  final String caption;

  /// Family member who shared it. Optional: may be empty.
  final String addedBy;

  /// Used for a placeholder illustration until a real photo is attached.
  final MemoryScene scene;

  /// Where the photo is kept: a file path on phones and tablets, or a
  /// `data:` URL on the web. Null shows an illustrated placeholder.
  final String? imagePath;

  /// True when the family has chosen to rest this photo: it stays in the
  /// Family tab but is left out of Recall cards until used again.
  final bool resting;

  /// Who is in the photo, as shown under it: "Amara, your granddaughter",
  /// or just "Amara" when no relationship was given.
  String get whoLine => [
    personName,
    relationshipShown,
  ].map((s) => s.trim()).where((s) => s.isNotEmpty).join(', ');

  /// [relationship] as it reads after a name, in the same voice as the
  /// form's example "your granddaughter": a leading "My" or "Your" becomes
  /// "your", and "Our", "His", "Her" or "Their" lose their capital, so
  /// "My grandson" reads "Tom, your grandson". Only that first word
  /// changes, so names such as "Uncle Bob" are left as they are.
  String get relationshipShown {
    final text = relationship.trim();
    final match = _leadingPossessive.firstMatch(text);
    if (match == null) return text;
    final word = match.group(1)!.toLowerCase();
    return '${word == 'my' ? 'your' : word}${text.substring(match.end)}';
  }

  static final _leadingPossessive = RegExp(
    r'^(my|your|our|his|her|their)(?=\s)',
    caseSensitive: false,
  );

  /// Where and when the photo was taken: "Brighton beach, 2019", or only
  /// the part that is known, or empty when neither is.
  String whereAndWhen({String separator = ', '}) => [
    place.trim(),
    if (year > 0) '$year',
  ].where((s) => s.isNotEmpty).join(separator);

  /// "Shared by Tola", or null when no one is named.
  String? get sharedBy =>
      addedBy.trim().isEmpty ? null : 'Shared by ${addedBy.trim()}';

  /// A copy with [resting] changed.
  FamilyMemory withResting(bool resting) => FamilyMemory(
    id: id,
    personName: personName,
    relationship: relationship,
    place: place,
    year: year,
    caption: caption,
    addedBy: addedBy,
    scene: scene,
    imagePath: imagePath,
    resting: resting,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'personName': personName,
    'relationship': relationship,
    'place': place,
    'year': year,
    'caption': caption,
    'addedBy': addedBy,
    'scene': scene.name,
    'imagePath': imagePath,
    'resting': resting,
  };

  factory FamilyMemory.fromJson(Map<String, Object?> json) => FamilyMemory(
    id: json['id']! as String,
    personName: json['personName']! as String,
    relationship: json['relationship']! as String,
    place: json['place']! as String,
    year: json['year']! as int,
    caption: json['caption']! as String,
    addedBy: json['addedBy']! as String,
    scene: MemoryScene.values.asNameMap()[json['scene']] ?? MemoryScene.home,
    imagePath: json['imagePath'] as String?,
    // Saved before resting existed: not resting.
    resting: json['resting'] as bool? ?? false,
  );
}

enum MemoryScene { home, beach, party, garden, travel, school }

import 'family_memory.dart';
import 'persistence.dart';

/// The family's shared photo memories, saved on the device.
///
/// Next step: sync between family members' phones.
class MemoryRepository extends PersistedList<FamilyMemory> {
  MemoryRepository({super.store, super.initial})
    : super(
        storageKey: 'memories.v1',
        fromJson: FamilyMemory.fromJson,
        toJson: (m) => m.toJson(),
      );

  List<FamilyMemory> get memories => items;

  /// Memories the exercises may use: everything except resting photos.
  List<FamilyMemory> get active => [
    for (final m in items)
      if (!m.resting) m,
  ];

  void remove(String id) => removeWhere((m) => m.id == id);

  /// Puts [memory] in place of the saved memory with the same id, keeping
  /// its place in the list. Does nothing if no memory has that id.
  void replace(FamilyMemory memory) =>
      updateWhere((m) => m.id == memory.id, (_) => memory);

  /// Rests a memory (leaves it out of Recall cards) or uses it again.
  void setResting(String id, {required bool resting}) =>
      updateWhere((m) => m.id == id, (m) => m.withResting(resting));
}

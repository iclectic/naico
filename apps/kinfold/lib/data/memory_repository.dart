import 'package:flutter/foundation.dart';

import 'family_memory.dart';

/// Holds the family's shared memories.
///
/// In-memory for now. Next step: back this with on-device storage (Drift) and
/// sync between family members' phones.
class MemoryRepository extends ChangeNotifier {
  MemoryRepository([Iterable<FamilyMemory> initial = const []])
    : _memories = [...initial];

  final List<FamilyMemory> _memories;

  List<FamilyMemory> get memories => List.unmodifiable(_memories);

  void add(FamilyMemory memory) {
    _memories.add(memory);
    notifyListeners();
  }

  void remove(String id) {
    _memories.removeWhere((m) => m.id == id);
    notifyListeners();
  }
}

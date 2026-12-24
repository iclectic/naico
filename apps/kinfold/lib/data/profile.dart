import 'package:flutter/foundation.dart';

import 'persistence.dart';

/// The player's own details. Just a name for now.
class Profile extends ChangeNotifier {
  Profile({KeyValueStore? store, this._name})
    : _store = store ?? InMemoryStore() {
    _name ??= _store.read(_key);
  }

  static const _key = 'profile.name';

  final KeyValueStore _store;
  String? _name;

  /// Null until the welcome screen has been completed.
  String? get name => _name;

  void setName(String name) {
    _name = name.trim();
    safeWrite(_store, _key, _name!);
    notifyListeners();
  }
}

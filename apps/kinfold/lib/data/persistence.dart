import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal synchronous-read key-value storage, so repositories can be tested
/// without platform channels.
abstract interface class KeyValueStore {
  String? read(String key);
  Future<void> write(String key, String value);
}

/// Keeps everything in memory. Used in tests and for demo mode, where
/// nothing should be saved.
class InMemoryStore implements KeyValueStore {
  InMemoryStore([Map<String, String>? initial]) : _values = {...?initial};

  final Map<String, String> _values;

  @override
  String? read(String key) => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

/// On-device storage backed by shared_preferences.
///
/// Fine for months of sessions (a few hundred KB). Move to Drift (SQLite) once
/// sync and larger histories arrive.
class PrefsStore implements KeyValueStore {
  PrefsStore._(this._prefs);

  final SharedPreferencesWithCache _prefs;

  static Future<PrefsStore> open() async => PrefsStore._(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
  );

  @override
  String? read(String key) => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) => _prefs.setString(key, value);
}

/// A list that saves itself as JSON whenever it changes.
class PersistedList<T> extends ChangeNotifier {
  PersistedList({
    required this.storageKey,
    required T Function(Map<String, Object?>) fromJson,
    required this._toJson,
    KeyValueStore? store,
    Iterable<T> initial = const [],
  }) : _store = store ?? InMemoryStore() {
    final saved = _store.read(storageKey);
    if (saved == null) {
      _items = [...initial];
      return;
    }
    try {
      _items = [
        for (final item in jsonDecode(saved) as List<Object?>)
          fromJson(item! as Map<String, Object?>),
      ];
    } on Object catch (error) {
      // Never lose someone's history silently: keep the unreadable copy.
      debugPrint('Could not read $storageKey: $error');
      _store.write('$storageKey.unreadable', saved);
      _items = [...initial];
    }
  }

  final String storageKey;
  final KeyValueStore _store;
  final Map<String, Object?> Function(T) _toJson;
  late final List<T> _items;

  List<T> get items => List.unmodifiable(_items);

  void add(T item) {
    _items.add(item);
    _changed();
  }

  void addAll(Iterable<T> items) {
    _items.addAll(items);
    _changed();
  }

  void removeWhere(bool Function(T) test) {
    _items.removeWhere(test);
    _changed();
  }

  void _changed() {
    _store.write(storageKey, jsonEncode([for (final i in _items) _toJson(i)]));
    notifyListeners();
  }
}

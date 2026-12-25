import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logging.dart';

/// Minimal synchronous-read key-value storage, so repositories can be tested
/// without platform channels.
abstract interface class KeyValueStore {
  String? read(String key);
  Future<void> write(String key, String value);

  /// Every key with a saved value.
  Iterable<String> get keys;

  /// Removes every saved value.
  Future<void> clear();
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

  @override
  Iterable<String> get keys => _values.keys.toList();

  @override
  Future<void> clear() async => _values.clear();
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

  @override
  Iterable<String> get keys => _prefs.keys;

  @override
  Future<void> clear() => _prefs.clear();
}

/// A list that saves itself as JSON whenever it changes.
///
/// Items must not change once added (replace them instead, as
/// [updateWhere] does): each item's JSON is worked out once and reused by
/// later saves, so a small change does not encode the whole list again.
///
/// Saves run one after another, newest last, and a failed save is logged
/// rather than lost as an unhandled error. Records that cannot be read are
/// skipped one by one, and the original text is kept aside under
/// `<storageKey>.unreadable` (see [unreadableSuffix]) so nothing is lost
/// silently.
class PersistedList<T> extends ChangeNotifier {
  PersistedList({
    required this.storageKey,
    required T Function(Map<String, Object?>) fromJson,
    required this._toJson,
    KeyValueStore? store,
    Iterable<T> initial = const [],
    Comparator<T>? order,
  }) : _store = store ?? InMemoryStore() {
    final saved = _store.read(storageKey);
    _items = saved == null ? [...initial] : _decode(saved, fromJson);
    if (order != null) _items.sort(order);
  }

  final String storageKey;
  final KeyValueStore _store;
  final Map<String, Object?> Function(T) _toJson;
  late final List<T> _items;
  final _queued = <String, String>{};
  bool _writing = false;
  Future<void> _lastSave = Future.value();

  /// Every item, in order. The same list is returned until the next
  /// change, so reading it often costs nothing; after a change a new list
  /// is returned, and lists handed out earlier keep what they had.
  List<T> get items => _snapshot ??= List.unmodifiable(_items);
  List<T>? _snapshot;

  /// Each item's JSON text, worked out the first time it is saved.
  final _encoded = Expando<String>();

  /// Completes when every change so far has been written (or has failed and
  /// been logged).
  Future<void> get saved => _lastSave;

  List<T> _decode(String saved, T Function(Map<String, Object?>) fromJson) {
    final items = <T>[];
    var skipped = 0;
    try {
      for (final item in jsonDecode(saved) as List<Object?>) {
        try {
          items.add(fromJson(item! as Map<String, Object?>));
        } on Object catch (error) {
          skipped++;
          logProblem('Skipped an unreadable record in $storageKey', error);
        }
      }
    } on Object catch (error) {
      logProblem('Could not read $storageKey', error);
      items.clear();
      skipped = -1;
    }
    if (skipped != 0) _keepAside(saved);
    return items;
  }

  /// Added to a list's key to name copies of data that could not be read:
  /// `<storageKey>.unreadable`, then `<storageKey>.unreadable.<n>` for
  /// later copies that differ from it.
  static const unreadableSuffix = '.unreadable';

  /// Keeps a copy of data that could not be read, never replacing an
  /// earlier copy.
  ///
  /// The same damaged text is read again at every start until the list is
  /// next changed, so a copy is made only if it is not already kept: a
  /// later copy's key is worked out from its text.
  void _keepAside(String saved) {
    final first = '$storageKey$unreadableSuffix';
    final earlier = _store.read(first);
    if (earlier == saved) return;
    var key = earlier == null ? first : '$first.${_fingerprint(saved)}';
    final there = key == first ? null : _store.read(key);
    if (there == saved) return;
    // Another text with the same fingerprint: very unlikely, never lost.
    if (there != null) key = '$first.${DateTime.now().microsecondsSinceEpoch}';
    _save(key, saved);
  }

  /// The length and a 32-bit FNV-1a hash of [text], the same on every
  /// platform and in every run.
  static String _fingerprint(String text) {
    var hash = 0x811c9dc5;
    for (final unit in text.codeUnits) {
      // Times the FNV prime, 2^24 + 0x193, in parts small enough to stay
      // exact on the web.
      final h = hash ^ unit;
      hash = (h * 0x193 + ((h << 24) & 0xffffffff)) & 0xffffffff;
    }
    return '${text.length}-${hash.toRadixString(16)}';
  }

  void add(T item) {
    _items.add(item);
    _changed();
  }

  void addAll(Iterable<T> items) {
    _items.addAll(items);
    _changed();
  }

  /// Removes the items matching [test] and inserts [replacements] where the
  /// first removed item was (or at the end), as one change.
  void replaceWhere(bool Function(T) test, Iterable<T> replacements) {
    final at = _items.indexWhere(test);
    _items.removeWhere(test);
    _items.insertAll(at == -1 ? _items.length : at, replacements);
    _changed();
  }

  /// Removes every item.
  void clear() {
    _items.clear();
    _changed();
  }

  /// Replaces every item matching [test] with [update] of it, keeping its
  /// place in the list. Saves and notifies only if something matched.
  void updateWhere(bool Function(T) test, T Function(T) update) {
    var changed = false;
    for (var i = 0; i < _items.length; i++) {
      if (test(_items[i])) {
        _items[i] = update(_items[i]);
        changed = true;
      }
    }
    if (changed) _changed();
  }

  /// Removes the items matching [test], as [removeWhere] does, and returns
  /// each with the place it had, so [restore] can put them back exactly.
  List<(int, T)> takeWhere(bool Function(T) test) {
    final taken = [
      for (var i = 0; i < _items.length; i++)
        if (test(_items[i])) (i, _items[i]),
    ];
    if (taken.isNotEmpty) removeWhere(test);
    return taken;
  }

  /// Puts back items returned by [takeWhere], each at its old place (or at
  /// the end, if the list has since become shorter), as one change.
  void restore(List<(int, T)> taken) {
    if (taken.isEmpty) return;
    for (final (at, item) in [...taken]..sort((a, b) => a.$1 - b.$1)) {
      _items.insert(at.clamp(0, _items.length), item);
    }
    _changed();
  }

  void removeWhere(bool Function(T) test) {
    final before = _items.length;
    _items.removeWhere(test);
    // Nothing matched: nothing to save or tell listeners.
    if (_items.length != before) _changed();
  }

  void _changed() {
    _snapshot = null;
    _save(storageKey, _encodeAll());
    notifyListeners();
  }

  /// The same text as `jsonEncode` of every item's JSON, reusing each
  /// item's text from earlier saves.
  String _encodeAll() {
    final out = StringBuffer('[');
    for (var i = 0; i < _items.length; i++) {
      if (i > 0) out.write(',');
      out.write(_encodedItem(_items[i]));
    }
    out.write(']');
    return out.toString();
  }

  String _encodedItem(T item) {
    // An Expando cannot hold strings, numbers, booleans, null or records.
    if (item == null ||
        item is String ||
        item is num ||
        item is bool ||
        item is Record) {
      return jsonEncode(_toJson(item));
    }
    return _encoded[item] ??= jsonEncode(_toJson(item));
  }

  /// Queues [value] for [key]. Writes run one at a time, so a slow write
  /// can never land after a newer one; if several changes are made while a
  /// write is in progress, only the newest is written next.
  void _save(String key, String value) {
    _queued[key] = value;
    if (!_writing) _lastSave = _drain();
  }

  Future<void> _drain() async {
    _writing = true;
    try {
      while (_queued.isNotEmpty) {
        final key = _queued.keys.first;
        await safeWrite(_store, key, _queued.remove(key)!);
      }
    } finally {
      _writing = false;
    }
  }
}

/// Writes [value], logging instead of throwing if storage fails (for
/// example when the device is full).
Future<void> safeWrite(KeyValueStore store, String key, String value) async {
  try {
    await store.write(key, value);
  } on Object catch (error) {
    logProblem('Could not save $key', error);
    saveFailures.value++;
  }
}

/// How many saves have failed since the app started, for example because
/// the phone, or the browser's storage, is full. The app tells the person,
/// rather than letting changes be lost without a word.
final saveFailures = ValueNotifier<int>(0);

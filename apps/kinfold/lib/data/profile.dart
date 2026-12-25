import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../logging.dart';
import 'persistence.dart';

/// What someone would like to practise. Shapes suggestions only.
enum PractiseGoal {
  speed('Quick attention and speed'),
  memory('Remembering faces, places and stories'),
  habits('Everyday habits');

  const PractiseGoal(this.label);
  final String label;
}

enum TimeOfDayChoice {
  morning('Morning'),
  afternoon('Afternoon'),
  evening('Evening');

  const TimeOfDayChoice(this.label);
  final String label;
}

/// Choices made during set-up. Every field is optional and can be changed.
class Preferences {
  const Preferences({
    this.goals = const {},
    this.days = defaultDays,
    this.timeOfDay,
    this.readingGlasses,
    this.hearingAid,
    this.learnWords = false,
    this.restedWords = const {},
  });

  /// Monday, Wednesday and Friday ([DateTime.weekday] numbers).
  static const defaultDays = {1, 3, 5};

  final Set<PractiseGoal> goals;

  /// Days of the week that suit, as [DateTime.weekday] numbers (1 = Monday).
  final Set<int> days;
  final TimeOfDayChoice? timeOfDay;
  final bool? readingGlasses;

  /// An answer given in set-up by earlier versions, which asked about
  /// hearing aids. No longer asked (docs/decisions/sight-and-hearing.md),
  /// but kept as saved so older data loads and Copy my data shows it.
  final bool? hearingAid;

  /// Whether "Learn a new word" recall cards are on. Off unless chosen.
  ///
  /// Turning it off stops new word cards. Words already started keep
  /// coming back when due, so progress is not lost, until each is rested.
  final bool learnWords;

  /// Words the person has rested: they never come back as cards.
  final Set<String> restedWords;

  /// Sessions to aim for each week: one per chosen day.
  int get weeklyGoalDays => days.isEmpty ? 3 : days.length;

  Preferences copyWith({
    Set<PractiseGoal>? goals,
    Set<int>? days,
    TimeOfDayChoice? timeOfDay,
    bool? readingGlasses,
    bool? hearingAid,
    bool? learnWords,
    Set<String>? restedWords,
  }) => Preferences(
    goals: goals ?? this.goals,
    days: days ?? this.days,
    timeOfDay: timeOfDay ?? this.timeOfDay,
    readingGlasses: readingGlasses ?? this.readingGlasses,
    hearingAid: hearingAid ?? this.hearingAid,
    learnWords: learnWords ?? this.learnWords,
    restedWords: restedWords ?? this.restedWords,
  );

  Map<String, Object?> toJson() => {
    'goals': [for (final g in goals) g.name],
    'days': days.toList()..sort(),
    'timeOfDay': timeOfDay?.name,
    'readingGlasses': readingGlasses,
    if (hearingAid != null) 'hearingAid': hearingAid,
    'learnWords': learnWords,
    'restedWords': restedWords.toList()..sort(),
  };

  /// Unknown or damaged values fall back to the defaults.
  factory Preferences.fromJson(Map<String, Object?> json) {
    T? byName<T extends Enum>(List<T> values, Object? name) {
      for (final v in values) {
        if (v.name == name) return v;
      }
      return null;
    }

    final days = {
      for (final d in json['days'] as List<Object?>? ?? const [])
        if (d is int && d >= 1 && d <= 7) d,
    };
    return Preferences(
      goals: {
        for (final g in json['goals'] as List<Object?>? ?? const [])
          ?byName(PractiseGoal.values, g),
      },
      days: days.isEmpty ? defaultDays : days,
      timeOfDay: byName(TimeOfDayChoice.values, json['timeOfDay']),
      readingGlasses: json['readingGlasses'] as bool?,
      hearingAid: json['hearingAid'] as bool?,
      // Saves from before new words read as off, with nothing rested.
      learnWords: json['learnWords'] == true,
      restedWords: {
        if (json['restedWords'] case final List<Object?> words)
          for (final w in words)
            if (w is String) w,
      },
    );
  }
}

/// The player's own details: a name and the choices made during set-up.
class Profile extends ChangeNotifier {
  Profile({KeyValueStore? store, this._name, Preferences? preferences})
    : _store = store ?? InMemoryStore() {
    _name ??= _store.read(_key);
    _preferences = preferences ?? _readPreferences();
  }

  static const _key = 'profile.name';
  static const _preferencesKey = 'profile.preferences';

  final KeyValueStore _store;
  String? _name;
  late Preferences _preferences;

  /// Null until set-up has been completed.
  String? get name => _name;

  Preferences get preferences => _preferences;

  Preferences _readPreferences() {
    final raw = _store.read(_preferencesKey);
    if (raw == null) return const Preferences();
    try {
      return Preferences.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on Object catch (error) {
      logProblem('Could not read $_preferencesKey', error);
      return const Preferences();
    }
  }

  /// Forgets everything, so set-up shows again. Used by Delete everything,
  /// which also clears the saved copy.
  void clear() {
    _name = null;
    _preferences = const Preferences();
    notifyListeners();
  }

  set preferences(Preferences value) {
    _preferences = value;
    safeWrite(_store, _preferencesKey, jsonEncode(value.toJson()));
    notifyListeners();
  }

  void setName(String name) {
    _name = name.trim();
    safeWrite(_store, _key, _name!);
    notifyListeners();
  }
}

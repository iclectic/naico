import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../logging.dart';
import 'persistence.dart';
import 'profile.dart';

/// One weekly reminder: a day of the week ([DateTime.weekday], 1 = Monday)
/// and a time of day on the phone's clock.
typedef ReminderSlot = ({int weekday, int hour, int minute});

/// Puts reminders on the phone, or takes them off.
///
/// [Reminders] decides what to schedule; an implementation only carries it
/// out. The app uses local notifications (`LocalNotificationScheduler`);
/// tests use a fake; the web build uses [NoReminderScheduler].
abstract interface class ReminderScheduler {
  /// Whether this device can show reminders at all.
  bool get isSupported;

  /// Asks the person, through the phone, whether Kinfold may show
  /// notifications. True if allowed.
  Future<bool> requestPermission();

  /// Removes every reminder, then schedules one for each slot, repeating
  /// weekly. At most one slot per weekday is ever given.
  Future<void> replaceAll(
    List<ReminderSlot> slots, {
    required String title,
    required String body,
  });

  /// Removes every reminder.
  Future<void> cancelAll();
}

/// For places that cannot show reminders, such as a web browser.
class NoReminderScheduler implements ReminderScheduler {
  const NoReminderScheduler();

  @override
  bool get isSupported => false;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> replaceAll(
    List<ReminderSlot> slots, {
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> cancelAll() async {}
}

/// The time of the reminder for a time of day chosen at set-up. Morning
/// when none was chosen.
({int hour, int minute}) reminderTimeFor(TimeOfDayChoice? choice) =>
    switch (choice ?? TimeOfDayChoice.morning) {
      TimeOfDayChoice.morning => (hour: 10, minute: 0),
      TimeOfDayChoice.afternoon => (hour: 14, minute: 0),
      TimeOfDayChoice.evening => (hour: 18, minute: 0),
    };

/// The reminder time in words, as in "at about 10 in the morning".
String reminderTimeWords(TimeOfDayChoice? choice) =>
    switch (choice ?? TimeOfDayChoice.morning) {
      TimeOfDayChoice.morning => 'about 10 in the morning',
      TimeOfDayChoice.afternoon => 'about 2 in the afternoon',
      TimeOfDayChoice.evening => 'about 6 in the evening',
    };

/// One reminder on each chosen day, at the chosen time: never more than
/// one a day. Monday first.
List<ReminderSlot> reminderSlots(Preferences preferences) {
  final time = reminderTimeFor(preferences.timeOfDay);
  return [
    for (final day in preferences.days.toList()..sort())
      if (day >= 1 && day <= 7)
        (weekday: day, hour: time.hour, minute: time.minute),
  ];
}

/// How many of the most recent reminders, in a row, came on a day with no
/// exercise done, counting back from yesterday. Today is never counted:
/// the day is not over.
///
/// Only reminders at or after [since] count (when reminders were turned
/// on, or the schedule last changed). Stops at [stopAt], which is all
/// that matters.
int ignoredInARow({
  required Set<int> days,
  required ({int hour, int minute}) time,
  required DateTime since,
  required DateTime now,
  required bool Function(DateTime day) practisedOn,
  int stopAt = 3,
}) {
  if (days.isEmpty) return 0;
  var count = 0;
  for (
    var day = DateTime(now.year, now.month, now.day - 1);
    count < stopAt;
    day = DateTime(day.year, day.month, day.day - 1)
  ) {
    final sentAt = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    if (sentAt.isBefore(since)) break;
    if (!days.contains(day.weekday)) continue;
    if (practisedOn(day)) break;
    count++;
  }
  return count;
}

/// A quieter set of days: one fewer, keeping the rest as evenly spread
/// through the week as possible. Null when there is only one day.
Set<int>? quieterDays(Set<int> days) {
  final sorted = days.where((d) => d >= 1 && d <= 7).toList()..sort();
  if (sorted.length <= 1) return null;
  Set<int>? best;
  var bestGap = -1;
  // Later days are tried first, so on a tie the latest day goes.
  for (final drop in sorted.reversed) {
    final rest = [...sorted]..remove(drop);
    final gap = _smallestGap(rest);
    if (gap > bestGap) {
      bestGap = gap;
      best = rest.toSet();
    }
  }
  return best;
}

/// The fewest days between two neighbouring days, round the week.
int _smallestGap(List<int> sortedDays) {
  if (sortedDays.length < 2) return 7;
  var smallest = 7;
  for (var i = 0; i < sortedDays.length; i++) {
    final next = i + 1 < sortedDays.length
        ? sortedDays[i + 1]
        : sortedDays.first + 7;
    final gap = next - sortedDays[i];
    if (gap < smallest) smallest = gap;
  }
  return smallest;
}

/// Day names, Monday first, for [DateTime.weekday] numbers.
const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "Monday", "Monday and Friday", "Monday, Wednesday and Friday".
String dayList(Set<int> days) {
  final names = [
    for (final d in days.toList()..sort())
      if (d >= 1 && d <= 7) weekdayNames[d - 1],
  ];
  if (names.length <= 1) return names.join();
  return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
}

/// The optional daily reminder: whether it is on, and what to put on the
/// phone. Off unless the person turns it on.
///
/// The reminder follows the days and time of day in [Profile.preferences]:
/// when they change, the reminders are scheduled again. After three
/// reminders in a row on days with no exercise, [shouldSuggestQuieter]
/// offers fewer days, then stays quiet for [quietPause].
class Reminders extends ChangeNotifier {
  Reminders({
    required this.profile,
    KeyValueStore? store,
    this.scheduler = const NoReminderScheduler(),
    DateTime Function()? clock,
  }) : _store = store ?? InMemoryStore(),
       _clock = clock ?? DateTime.now {
    _read();
    profile.addListener(_preferencesChanged);
    _scheduledFor = _isOn ? reminderSlots(profile.preferences) : null;
  }

  static const storageKey = 'reminders.v1';

  /// The reminder's words. Reviewed: no health claims, no pressure.
  static const title = 'Kinfold';
  static const body = 'A good day for a short session, if it suits you.';

  /// The whole reminder as it reads on the phone.
  static const wording =
      'Kinfold: a good day for a short session, if it suits you.';

  /// After a quieter schedule is offered, how long before it can be
  /// offered again.
  static const quietPause = Duration(days: 28);

  final Profile profile;
  final ReminderScheduler scheduler;
  final KeyValueStore _store;
  final DateTime Function() _clock;

  bool _isOn = false;
  DateTime? _countFrom;
  DateTime? _suggestionAnsweredAt;

  /// The slots last put on the phone, so an unrelated change to the
  /// preferences (such as glasses) does not schedule everything again.
  List<ReminderSlot>? _scheduledFor;

  Future<void> _work = Future.value();

  /// Whether this device can show reminders.
  bool get isSupported => scheduler.isSupported;

  /// Whether reminders are on.
  bool get isOn => _isOn;

  /// When reminders were turned on, or the schedule last changed. Ignored
  /// reminders are counted from here.
  DateTime? get countFrom => _countFrom;

  /// When a quieter schedule was last offered and answered.
  DateTime? get suggestionAnsweredAt => _suggestionAnsweredAt;

  /// Finishes when every change so far has reached the phone.
  Future<void> get settled => _work;

  void _read() {
    final raw = _store.read(storageKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      _isOn = json['on'] == true;
      _countFrom = DateTime.tryParse(json['countFrom'] as String? ?? '');
      _suggestionAnsweredAt = DateTime.tryParse(
        json['suggestionAnsweredAt'] as String? ?? '',
      );
    } on Object catch (error) {
      logProblem('Could not read $storageKey', error);
      _isOn = false;
    }
  }

  Map<String, Object?> toJson() => {
    'on': _isOn,
    'countFrom': _countFrom?.toIso8601String(),
    'suggestionAnsweredAt': _suggestionAnsweredAt?.toIso8601String(),
  };

  void _save() => safeWrite(_store, storageKey, jsonEncode(toJson()));

  /// Runs [step] after any earlier change has reached the phone, logging
  /// rather than throwing if the phone refuses.
  Future<void> _then(Future<void> Function() step) =>
      _work = _work.then((_) async {
        try {
          await step();
        } on Object catch (error) {
          logProblem('Could not update reminders', error);
        }
      });

  /// Puts the reminders on the phone again if they are on. Called when
  /// Kinfold starts, in case the phone lost them (such as after an
  /// update) or the time zone changed.
  Future<void> start() {
    if (!_isOn || !isSupported) return Future.value();
    final slots = reminderSlots(profile.preferences);
    _scheduledFor = slots;
    return _then(() => scheduler.replaceAll(slots, title: title, body: body));
  }

  /// Asks the phone for permission and, if allowed, turns reminders on.
  /// Returns false, and stays off, if the phone or the person says no.
  Future<bool> turnOn() async {
    if (_isOn) return true;
    if (!isSupported) return false;
    bool allowed;
    try {
      allowed = await scheduler.requestPermission();
    } on Object catch (error) {
      logProblem('Could not ask for notifications', error);
      allowed = false;
    }
    if (!allowed) return false;
    // The time shown with the switch is the time used.
    if (profile.preferences.timeOfDay == null) {
      profile.preferences = profile.preferences.copyWith(
        timeOfDay: TimeOfDayChoice.morning,
      );
    }
    _isOn = true;
    _countFrom = _clock();
    _save();
    final slots = reminderSlots(profile.preferences);
    _scheduledFor = slots;
    notifyListeners();
    await _then(() => scheduler.replaceAll(slots, title: title, body: body));
    return true;
  }

  /// Turns reminders off and removes them from the phone.
  Future<void> turnOff() {
    if (!_isOn) return _work;
    _isOn = false;
    _countFrom = null;
    _scheduledFor = null;
    _save();
    notifyListeners();
    return _then(scheduler.cancelAll);
  }

  void _preferencesChanged() {
    if (!_isOn) return;
    final slots = reminderSlots(profile.preferences);
    if (listEquals(slots, _scheduledFor)) return;
    _scheduledFor = slots;
    // A new schedule starts the count again.
    _countFrom = _clock();
    _save();
    notifyListeners();
    _then(() => scheduler.replaceAll(slots, title: title, body: body));
  }

  /// Whether Today should offer a quieter schedule: reminders are on, the
  /// last three came on days with no exercise, and none was offered in
  /// the last [quietPause].
  bool shouldSuggestQuieter(bool Function(DateTime day) practisedOn) {
    if (!_isOn || !isSupported) return false;
    final now = _clock();
    final answered = _suggestionAnsweredAt;
    if (answered != null && now.isBefore(answered.add(quietPause))) {
      return false;
    }
    var since = _countFrom ?? now;
    if (answered != null && answered.isAfter(since)) since = answered;
    final prefs = profile.preferences;
    return ignoredInARow(
          days: prefs.days,
          time: reminderTimeFor(prefs.timeOfDay),
          since: since,
          now: now,
          practisedOn: practisedOn,
        ) >=
        3;
  }

  /// The days a quieter schedule would use, or null if there is only one
  /// day, when the quieter choice is to turn reminders off.
  Set<int>? get quieterSchedule => quieterDays(profile.preferences.days);

  /// Takes the quieter schedule: one fewer day (the weekly goal follows),
  /// or reminders off if there is only one day.
  Future<void> acceptQuieter() {
    _suggestionAnsweredAt = _clock();
    final days = quieterSchedule;
    if (days == null) {
      _save();
      return turnOff();
    }
    _save();
    profile.preferences = profile.preferences.copyWith(days: days);
    notifyListeners();
    return _work;
  }

  /// Keeps the schedule as it is, and does not ask again for a while.
  void keepSchedule() {
    _suggestionAnsweredAt = _clock();
    _save();
    notifyListeners();
  }

  /// Forgets everything and removes every reminder from the phone. Used by
  /// Delete everything, which also clears the saved copy.
  Future<void> clear() {
    _isOn = false;
    _countFrom = null;
    _suggestionAnsweredAt = null;
    _scheduledFor = null;
    // Saved as off at once, so if Kinfold stops before Delete everything
    // has cleared the saved data, the next start does not put them back.
    _save();
    notifyListeners();
    return _then(scheduler.cancelAll);
  }

  @override
  void dispose() {
    profile.removeListener(_preferencesChanged);
    super.dispose();
  }
}

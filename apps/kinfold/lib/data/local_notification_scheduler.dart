import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../logging.dart';
import 'reminders.dart';

/// Reminders as local notifications: scheduled on the phone itself and
/// shown by the phone. Nothing is sent over the internet, and there is no
/// server.
///
/// Android and iOS only. Android reminders are inexact (no exact-alarm
/// permission), so one may come a little after the chosen time.
class LocalNotificationScheduler implements ReminderScheduler {
  /// [localZone], [currentOffset] and [initialisePlugin] stand in for the
  /// phone in tests: the time zone's name (such as "Europe/London"), the
  /// clock's current difference from UTC, and getting the plugin ready.
  LocalNotificationScheduler({
    @visibleForTesting Future<String> Function()? localZone,
    @visibleForTesting Duration Function()? currentOffset,
    @visibleForTesting Future<void> Function()? initialisePlugin,
  }) : _localZone = localZone ?? _phoneZone,
       _currentOffset = currentOffset ?? _phoneOffset,
       _initialisePlugin = initialisePlugin ?? _initialiseThePlugin;

  final _plugin = FlutterLocalNotificationsPlugin();
  final Future<String> Function() _localZone;
  final Duration Function() _currentOffset;
  final Future<void> Function() _initialisePlugin;

  /// Set once getting ready has worked. Cleared if it fails, so the next
  /// call tries again rather than failing for as long as Kinfold runs.
  Future<void>? _ready;

  static Future<String> _phoneZone() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;

  static Duration _phoneOffset() => DateTime.now().timeZoneOffset;

  static Future<void> _initialiseThePlugin() async {
    await FlutterLocalNotificationsPlugin().initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_kinfold'),
        // Permission is asked only when reminders are turned on.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  /// The Android notification channel, as listed in the phone's settings
  /// for Kinfold.
  static const _channel = AndroidNotificationDetails(
    'kinfold_reminders',
    'Reminders',
    channelDescription: 'At most one a day, on the days you chose.',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    icon: 'ic_stat_kinfold',
  );

  static const _details = NotificationDetails(
    android: _channel,
    iOS: DarwinNotificationDetails(),
  );

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _init() async {
    final ready = _ready ??= () async {
      tz.initializeTimeZones();
      await _readZone();
      await _initialisePlugin();
    }();
    try {
      await ready;
    } on Object {
      if (identical(_ready, ready)) _ready = null;
      rethrow;
    }
  }

  /// Reads the phone's time zone and schedules in it from now on. True if
  /// it differs from the one used until now.
  Future<bool> _readZone() async {
    final before = tz.local.name;
    tz.Location zone;
    try {
      zone = tz.getLocation(await _localZone());
    } on Object catch (error) {
      // The phone's clock still says how far it is from UTC, so reminders
      // come at the right time today; better than no reminder at all.
      logProblem('Could not find the time zone', error);
      zone = fixedOffsetZone(_currentOffset());
    }
    tz.setLocalLocation(zone);
    return zone.name != before;
  }

  /// A time zone that is always [offset] from UTC, with no summer time,
  /// for when the phone's time zone cannot be found.
  @visibleForTesting
  static tz.Location fixedOffsetZone(Duration offset) {
    final minutes = offset.inMinutes.abs();
    String two(int n) => n.toString().padLeft(2, '0');
    final name =
        'UTC${offset.isNegative ? '-' : '+'}'
        '${two(minutes ~/ 60)}:${two(minutes % 60)}';
    return tz.Location(name, [tz.minTime], [0], [
      tz.TimeZone(offset, isDst: false, abbreviation: name),
    ]);
  }

  /// Reads the phone's time zone again, as the person may have travelled
  /// or changed it since Kinfold started. True if it changed, so the
  /// reminders on the phone are at the old zone's clock time.
  @override
  Future<bool> timeZoneChanged() async {
    await _init();
    return _readZone();
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      // Android 12 and older allow notifications without asking.
      final allowed = await android.requestNotificationsPermission() ?? true;
      return allowed && (await android.areNotificationsEnabled() ?? true);
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<bool?> notificationsAllowed() async {
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final enabled = await android.areNotificationsEnabled();
      if (enabled == false) return false;
      // The person can also turn off just Kinfold's "Reminders" category.
      if (await _reminderChannelOff(android)) return false;
      return enabled;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final options = await ios?.checkPermissions();
    if (options == null) return null;
    return options.isEnabled || options.isProvisionalEnabled;
  }

  /// Whether the reminders category (Android 8 and later) is turned off in
  /// the phone's settings. False when the phone cannot say, or before the
  /// first reminder has made the category.
  Future<bool> _reminderChannelOff(
    AndroidFlutterLocalNotificationsPlugin android,
  ) async {
    try {
      final channels = await android.getNotificationChannels() ?? const [];
      return channels.any(
        (c) => c.id == _channel.channelId && c.importance == Importance.none,
      );
    } on Object catch (error) {
      logProblem('Could not read the notification categories', error);
      return false;
    }
  }

  @override
  Future<void> replaceAll(
    List<ReminderSlot> slots, {
    required String title,
    required String body,
  }) async {
    await _init();
    // In case the time zone changed since it was last read.
    await _readZone();
    await _plugin.cancelAll();
    for (final slot in slots) {
      await _plugin.zonedSchedule(
        // One id per weekday, so never more than one a day.
        id: slot.weekday,
        scheduledDate: nextOccurrence(slot, tz.TZDateTime.now(tz.local)),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        title: title,
        body: body,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await _init();
    await _plugin.cancelAll();
  }

  /// The next time [slot] comes round after [now], in [now]'s time zone.
  @visibleForTesting
  static tz.TZDateTime nextOccurrence(ReminderSlot slot, tz.TZDateTime now) {
    var at = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      slot.hour,
      slot.minute,
    );
    while (at.weekday != slot.weekday || !at.isAfter(now)) {
      at = tz.TZDateTime(
        now.location,
        at.year,
        at.month,
        at.day + 1,
        slot.hour,
        slot.minute,
      );
    }
    return at;
  }
}

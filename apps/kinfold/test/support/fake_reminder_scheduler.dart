import 'package:kinfold/data/reminders.dart';

/// Stands in for the phone's notifications in tests: records what would
/// be on the phone, and answers the permission questions as told.
class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({
    this.allow = true,
    this.isSupported = true,
    this.notificationsOn = true,
  });

  /// The answer to the next permission question.
  bool allow;

  /// Whether the phone's own settings let Kinfold show notifications:
  /// false as if the person turned them off there, null when the phone
  /// cannot say. Answering a permission question sets it.
  bool? notificationsOn;

  @override
  final bool isSupported;

  /// What is on the phone now.
  List<ReminderSlot> scheduled = [];
  String? title;
  String? body;

  int permissionRequests = 0;
  int allowedChecks = 0;
  int replaceCalls = 0;
  int cancelCalls = 0;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    notificationsOn = allow;
    return allow;
  }

  @override
  Future<bool?> notificationsAllowed() async {
    allowedChecks++;
    return notificationsOn;
  }

  @override
  Future<void> replaceAll(
    List<ReminderSlot> slots, {
    required String title,
    required String body,
  }) async {
    replaceCalls++;
    scheduled = [...slots];
    this.title = title;
    this.body = body;
  }

  @override
  Future<void> cancelAll() async {
    cancelCalls++;
    scheduled = [];
  }
}

import 'package:kinfold/data/reminders.dart';

/// Stands in for the phone's notifications in tests: records what would
/// be on the phone, and answers the permission question as told.
class FakeReminderScheduler implements ReminderScheduler {
  FakeReminderScheduler({this.allow = true, this.isSupported = true});

  /// The answer to the next permission question.
  bool allow;

  @override
  final bool isSupported;

  /// What is on the phone now.
  List<ReminderSlot> scheduled = [];
  String? title;
  String? body;

  int permissionRequests = 0;
  int replaceCalls = 0;
  int cancelCalls = 0;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allow;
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

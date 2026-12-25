import 'package:cognikit/cognikit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A task that only counts what it is told.
class _Task extends StatefulWidget {
  const _Task({super.key, this.ignoreInactive = false});

  final bool ignoreInactive;

  @override
  State<_Task> createState() => _TaskState();
}

class _TaskState extends State<_Task>
    with WidgetsBindingObserver, TrialInterruption<_Task> {
  bool running = true;
  int interrupts = 0;
  int resumes = 0;

  @override
  bool get trialsRunning => running;

  @override
  bool get ignoresInactive => widget.ignoreInactive;

  @override
  void interruptTrial() => interrupts++;

  @override
  void resumeTrial() => resumes++;

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  final key = GlobalKey<_TaskState>();

  Future<_TaskState> pumpTask(
    WidgetTester tester, {
    bool ignore = false,
  }) async {
    await tester.pumpWidget(_Task(key: key, ignoreInactive: ignore));
    return key.currentState!;
  }

  void lifecycle(WidgetTester tester, AppLifecycleState state) =>
      tester.binding.handleAppLifecycleStateChanged(state);

  testWidgets('leaving and coming back interrupts and resumes once', (
    tester,
  ) async {
    final task = await pumpTask(tester);
    lifecycle(tester, AppLifecycleState.inactive);
    lifecycle(tester, AppLifecycleState.hidden);
    lifecycle(tester, AppLifecycleState.paused);
    expect(task.interrupts, 1);
    lifecycle(tester, AppLifecycleState.hidden);
    lifecycle(tester, AppLifecycleState.inactive);
    lifecycle(tester, AppLifecycleState.resumed);
    expect(task.resumes, 1);
  });

  testWidgets('ignoresInactive leaves a brief inactive alone', (tester) async {
    final task = await pumpTask(tester, ignore: true);
    lifecycle(tester, AppLifecycleState.inactive);
    expect(task.interrupts, 0);
    lifecycle(tester, AppLifecycleState.resumed);
    expect(task.resumes, 0);
  });

  testWidgets('hold and release pause and carry on once', (tester) async {
    final task = await pumpTask(tester);
    task
      ..holdTrials()
      ..holdTrials();
    expect(task.interrupts, 1);
    task
      ..releaseTrials()
      ..releaseTrials();
    expect(task.resumes, 1);
  });

  testWidgets('coming back while held waits for the release', (tester) async {
    final task = await pumpTask(tester);
    task.holdTrials();
    lifecycle(tester, AppLifecycleState.inactive);
    lifecycle(tester, AppLifecycleState.hidden);
    expect(task.interrupts, 1, reason: 'already paused by the hold');
    lifecycle(tester, AppLifecycleState.inactive);
    lifecycle(tester, AppLifecycleState.resumed);
    expect(task.resumes, 0, reason: 'the question is still showing');
    task.releaseTrials();
    expect(task.resumes, 1);
  });

  testWidgets('released while away, it carries on on the return', (
    tester,
  ) async {
    final task = await pumpTask(tester);
    task.holdTrials();
    lifecycle(tester, AppLifecycleState.inactive);
    lifecycle(tester, AppLifecycleState.hidden);
    task.releaseTrials();
    expect(task.resumes, 0);
    lifecycle(tester, AppLifecycleState.inactive);
    lifecycle(tester, AppLifecycleState.resumed);
    expect(task.resumes, 1);
  });

  testWidgets('nothing happens when no trials are running', (tester) async {
    final task = await pumpTask(tester);
    task.running = false;
    task.holdTrials();
    lifecycle(tester, AppLifecycleState.paused);
    lifecycle(tester, AppLifecycleState.resumed);
    task.releaseTrials();
    expect(task.interrupts, 0);
    expect(task.resumes, 0);
  });

  testWidgets('a task that ends while away is not resumed', (tester) async {
    final task = await pumpTask(tester);
    lifecycle(tester, AppLifecycleState.inactive);
    expect(task.interrupts, 1);
    task.running = false;
    lifecycle(tester, AppLifecycleState.resumed);
    expect(task.resumes, 0);
  });
}

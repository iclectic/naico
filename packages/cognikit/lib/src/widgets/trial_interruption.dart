import 'package:material_ui/material_ui.dart';

/// Stops the current trial while the app is in the background.
///
/// Timers and stopwatches keep running while the app is hidden (a phone
/// call, a notification, switching apps). Without this, every remaining
/// trial would be recorded as missed, or a reaction time would include the
/// time away, and the saved session would look like a sudden drop in
/// performance.
///
/// When the app leaves the foreground during a task, [interruptTrial] is
/// called: cancel timers and discard the unfinished trial. When it returns,
/// [resumeTrial] is called: carry on from the same trial.
///
/// By default any state other than `resumed` counts as leaving, including
/// `inactive`. A task can set [ignoresInactive] so that only `hidden`,
/// `paused` and `detached` count: `inactive` alone is brief and leaves the
/// task on screen (a system dialog, the iOS Control Centre).
mixin TrialInterruption<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  bool _interrupted = false;

  /// Whether a task is running, i.e. started and not yet complete.
  bool get trialsRunning;

  /// Called once when the app leaves the foreground while [trialsRunning]
  /// is true. Cancel timers and discard the unfinished trial.
  void interruptTrial();

  /// Called when the app comes back after [interruptTrial], if
  /// [trialsRunning] is still true. Carry on from the same trial.
  void resumeTrial();

  /// Whether `inactive` on its own is ignored. False unless overridden.
  bool get ignoresInactive => false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_interrupted) {
        _interrupted = false;
        if (trialsRunning) resumeTrial();
      }
    } else if (state == AppLifecycleState.inactive && ignoresInactive) {
      return;
    } else if (!_interrupted && trialsRunning) {
      _interrupted = true;
      interruptTrial();
    }
  }
}

/// Starts [stopwatch] from zero once the next frame, the one that shows the
/// stimulus, has been drawn. Starting it when the state changes would add
/// the build and paint time of that frame to every reaction time.
void startWhenShown(Stopwatch stopwatch) {
  stopwatch
    ..stop()
    ..reset();
  WidgetsBinding.instance.addPostFrameCallback((_) => stopwatch.start());
}

/// Whether a screen reader (TalkBack, VoiceOver) is guiding the person.
///
/// Timed tasks then give time for speech: each one is announced, and the
/// time it takes to speak would otherwise eat into the response window and
/// be counted in the reaction time. Their trials are also marked with
/// [screenReaderTrialKey], so those reaction times can be told apart.
bool screenReaderOn(BuildContext context) =>
    MediaQuery.maybeAccessibleNavigationOf(context) ?? false;

/// The key in [Trial.data] set to true for trials run with a screen reader.
const screenReaderTrialKey = 'screenReader';

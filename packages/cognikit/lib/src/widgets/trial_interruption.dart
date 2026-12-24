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
mixin TrialInterruption<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  bool _interrupted = false;

  /// Whether a task is running, i.e. started and not yet complete.
  bool get trialsRunning;

  void interruptTrial();

  void resumeTrial();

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

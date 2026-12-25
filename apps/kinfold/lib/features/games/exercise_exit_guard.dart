import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/confirm_dialog.dart';

/// Implemented by the state of a Kinfold exercise that is not a cognikit
/// task, so [ExerciseExitGuard] can tell whether it is under way.
abstract interface class ExerciseInProgress {
  /// True from the first question until the exercise is finished. False
  /// when there is nothing to ask.
  bool get inProgress;

  /// Stops any answer clock while "Stop this exercise?" is asked.
  void hold();

  /// Starts it again after "Keep going".
  void release();
}

/// Asks before the back arrow, or the phone's back gesture, leaves an
/// exercise part-way through, as its answers are only saved at the end.
///
/// An exercise counts as under way after Start and before it finishes: a
/// cognikit task while its trials run ([TrialInterruption]), or a Kinfold
/// exercise that says so ([ExerciseInProgress]). On an intro, a "nothing to
/// ask" page or anything else, back leaves straight away. Recall cards save
/// each card as it goes, so they never ask.
class ExerciseExitGuard extends StatelessWidget {
  const ExerciseExitGuard({super.key, required this.child, this.onStop});

  final Widget child;

  /// Called instead of leaving the page when the person chooses Stop. A
  /// session uses it to go on to its next exercise.
  final VoidCallback? onStop;

  static const title = 'Stop this exercise?';
  static const message = 'Your answers so far won\'t be kept.';
  static const keepGoing = 'Keep going';
  static const stop = 'Stop';

  /// Whether an exercise below [context] is under way.
  static bool inProgress(BuildContext context) => _running(context).$1;

  /// Whether an exercise below [context] is under way, and the cognikit
  /// task to pause while asking, if it is one.
  static (bool, TrialInterruption?, ExerciseInProgress?) _running(
    BuildContext context,
  ) {
    (bool, TrialInterruption?, ExerciseInProgress?)? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement) {
        final state = element.state;
        if (state is TrialInterruption) {
          found = (state.trialsRunning, state, null);
          return;
        }
        if (state case final ExerciseInProgress exercise) {
          found = (exercise.inProgress, null, exercise);
          return;
        }
      }
      element.visitChildElements(visit);
    }

    context.visitChildElements(visit);
    return found ?? (false, null, null);
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    // Back is always handled here, so the question is asked only when
    // needed. Leaving by the exercise's own buttons is not affected.
    //
    // Trade-off: with canPop false, the iOS edge swipe (and Android's
    // predictive back animation) is off on exercise pages, even on an
    // intro; the back arrow and Android back button still work. Turning
    // it on only when nothing is under way would need each task to say
    // when its trials start and stop.
    canPop: false,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      final navigator = Navigator.of(context);
      final (running, task, exercise) = _running(context);
      if (!running) {
        navigator.pop(result);
        return;
      }
      // Timed trials wait while the question is asked, as when the phone
      // rings, so none is counted as missed.
      task?.holdTrials();
      exercise?.hold();
      final leave = await confirmDialog(
        context,
        title: title,
        content: message,
        keepLabel: keepGoing,
        actionLabel: stop,
      );
      if (!context.mounted) return;
      if (leave) {
        if (onStop case final stop?) {
          stop();
        } else {
          navigator.pop(result);
        }
      } else {
        task?.releaseTrials();
        exercise?.release();
      }
    },
    child: child,
  );
}

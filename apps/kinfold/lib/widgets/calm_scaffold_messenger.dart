import 'package:material_ui/material_ui.dart';

/// Shows snack bars as [ScaffoldMessenger] does, except that with reduced
/// motion (Kinfold's switch or the phone's) they appear and go at once,
/// rather than growing and fading.
///
/// Placed below the app's settings, so every `ScaffoldMessenger.of` and
/// every snack bar in the app goes through it.
class CalmScaffoldMessenger extends ScaffoldMessenger {
  const CalmScaffoldMessenger({super.key, required super.child});

  @override
  ScaffoldMessengerState createState() => _CalmScaffoldMessengerState();
}

class _CalmScaffoldMessengerState extends ScaffoldMessengerState {
  /// Whether the last snack bar was shown without motion.
  bool? _still;

  /// Material's usual timing, given explicitly so that turning reduced
  /// motion off brings it back.
  static const _usual = AnimationStyle(
    duration: Duration(milliseconds: 250),
    reverseDuration: Duration(milliseconds: 250),
  );

  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    final still = MediaQuery.disableAnimationsOf(context);
    if (_still != null && _still != still) {
      // A new timing replaces the animation that shows snack bars, so none
      // may still be using the old one.
      clearSnackBars();
      removeCurrentSnackBar();
    }
    _still = still;
    return super.showSnackBar(
      snackBar,
      snackBarAnimationStyle:
          snackBarAnimationStyle ??
          (still ? AnimationStyle.noAnimation : _usual),
    );
  }
}

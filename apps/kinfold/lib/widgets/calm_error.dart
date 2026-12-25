import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Shown in place of a part of the screen that failed to build, in release
/// builds. Debug builds keep Flutter's detailed red screen for developers.
class CalmError extends StatelessWidget {
  const CalmError({super.key});

  static const message =
      'Something went wrong on this page. Please go back and try again. '
      'This does not delete anything you have saved.';

  /// For a page with nothing to go back to.
  static const firstPageMessage =
      'Something went wrong on this page. Please close Kinfold and open it '
      'again. This does not delete anything you have saved.';

  /// Uses [CalmError] for build failures, except in debug builds.
  static void install() {
    if (kDebugMode) return;
    ErrorWidget.builder = (_) => const CalmError();
  }

  /// Background and text colours for [brightness]: fixed, because this may
  /// be shown where there is no theme yet. Both pairs are above 7:1.
  static (Color, Color) coloursFor(Brightness brightness) =>
      brightness == Brightness.dark
      ? (const Color(0xFF0E1513), const Color(0xFFDDE4E1))
      : (const Color(0xFFF5F7F6), const Color(0xFF1B1F1E));

  @override
  Widget build(BuildContext context) {
    // May be shown where there is no theme or text direction yet, so this
    // follows the phone's light or dark setting directly, as the app does.
    final (background, text) = coloursFor(
      MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light,
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: background,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              (Navigator.maybeOf(context)?.canPop() ?? false)
                  ? message
                  : firstPageMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                height: 1.4,
                color: text,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

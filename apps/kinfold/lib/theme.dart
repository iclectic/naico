import 'package:material_ui/material_ui.dart';

/// Designed for older eyes and hands: larger type, strong contrast and big
/// touch targets (at least 56 dp, above the 48 dp guideline).
ThemeData kinfoldTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2E6B5E), // deep, calm green
    brightness: brightness,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  const bigTarget = Size(64, 56);

  return base.copyWith(
    // The base text theme has colours but no sizes yet; merge in the
    // Material type scale so it can be enlarged.
    textTheme: base.typography.englishLike
        .merge(base.textTheme)
        .apply(
          fontSizeFactor: 1.15,
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        ),
    visualDensity: VisualDensity.comfortable,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: bigTarget,
        textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: bigTarget),
    ),
    cardTheme: const CardThemeData(elevation: 0),
    navigationBarTheme: NavigationBarThemeData(
      height: 76,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

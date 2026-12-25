import 'package:material_ui/material_ui.dart';

/// The smallest text size used anywhere, in logical pixels, before the
/// player's own text size setting is applied.
const kMinFontSize = 18.0;

/// The colours, built for at least 7:1 contrast (WCAG AAA) between every
/// text colour and the background it sits on. See accessibility_test.dart.
///
/// Uses Material's high-contrast tones for text and accents, with the
/// standard (lighter) container tones so cards stay calm rather than heavy.
/// Both still give at least 7:1.
ColorScheme kinfoldColorScheme(Brightness brightness) {
  const seed = Color(0xFF2E6B5E); // deep, calm green
  final high = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
    contrastLevel: 1,
  );
  final standard = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
  );
  return high.copyWith(
    primaryContainer: standard.primaryContainer,
    onPrimaryContainer: standard.onPrimaryContainer,
    secondaryContainer: standard.secondaryContainer,
    onSecondaryContainer: standard.onSecondaryContainer,
    tertiaryContainer: standard.tertiaryContainer,
    onTertiaryContainer: standard.onTertiaryContainer,
  );
}

/// Designed for older eyes and hands: large type (18 pt at the smallest),
/// strong contrast and big touch targets (at least 56 dp, above the 48 dp
/// guideline).
///
/// With [reduceMotion], pages change without sliding and buttons show no
/// ripple.
ThemeData kinfoldTheme(Brightness brightness, {bool reduceMotion = false}) {
  final scheme = kinfoldColorScheme(brightness);
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  const bigTarget = Size(64, 56);

  // Material's type scale, resized so nothing is below 18 pt. The base text
  // theme has colours but no sizes yet, so merge in the sized scale first.
  final t = base.typography.englishLike.merge(base.textTheme);
  TextStyle? size(TextStyle? s, double px) => s?.copyWith(fontSize: px);
  final textTheme = t
      .copyWith(
        displayLarge: size(t.displayLarge, 57),
        displayMedium: size(t.displayMedium, 48),
        displaySmall: size(t.displaySmall, 40),
        headlineLarge: size(t.headlineLarge, 34),
        headlineMedium: size(t.headlineMedium, 30),
        headlineSmall: size(t.headlineSmall, 27),
        titleLarge: size(t.titleLarge, 24),
        titleMedium: size(t.titleMedium, 21),
        titleSmall: size(t.titleSmall, 20),
        bodyLarge: size(t.bodyLarge, 20),
        bodyMedium: size(t.bodyMedium, 19),
        bodySmall: size(t.bodySmall, kMinFontSize),
        labelLarge: size(t.labelLarge, 20),
        labelMedium: size(t.labelMedium, kMinFontSize),
        labelSmall: size(t.labelSmall, kMinFontSize),
      )
      .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

  // Buttons change colour at once. Material otherwise changes a button's
  // fill straight away but fades its label's colour over 200 ms, so a
  // button turning on or off briefly shows dark words on a dark fill.
  //
  // Disabled buttons keep readable labels (the Material default fades them
  // to 38%, far below 7:1); the background shows they cannot be pressed.
  final disabledText = scheme.onSurfaceVariant;
  final disabledFill = scheme.surfaceContainerHighest;

  return base.copyWith(
    textTheme: textTheme,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: reduceMotion ? NoSplash.splashFactory : null,
    pageTransitionsTheme: reduceMotion
        ? PageTransitionsTheme(
            builders: {
              for (final p in TargetPlatform.values)
                p: const _NoTransitionBuilder(),
            },
          )
        : null,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        animationDuration: Duration.zero,
        shape: wrapSafeShape,
        padding: wrapSafePadding,
        minimumSize: bigTarget,
        textStyle: textTheme.labelLarge?.copyWith(
          fontSize: 21,
          fontWeight: FontWeight.w600,
        ),
        disabledForegroundColor: disabledText,
        disabledBackgroundColor: disabledFill,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        animationDuration: Duration.zero,
        shape: wrapSafeShape,
        padding: wrapSafePadding,
        minimumSize: bigTarget,
        textStyle: textTheme.labelLarge,
        disabledForegroundColor: disabledText,
        disabledIconColor: disabledText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        animationDuration: Duration.zero,
        shape: wrapSafeShape,
        // Text buttons sit in tight places, such as the bar at the top.
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        minimumSize: const Size(48, 48),
        textStyle: textTheme.labelLarge,
        disabledForegroundColor: disabledText,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      extendedTextStyle: textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    ),
    chipTheme: ChipThemeData(labelStyle: textTheme.labelLarge),
    listTileTheme: ListTileThemeData(
      titleTextStyle: textTheme.titleMedium,
      subtitleTextStyle: textTheme.bodyLarge?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    // Floating labels are drawn at 75% of this size: 24 keeps them at 18.
    inputDecorationTheme: InputDecorationTheme(
      labelStyle: textTheme.bodyLarge?.copyWith(fontSize: 24),
      hintStyle: textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
      helperStyle: textTheme.bodySmall,
      errorStyle: textTheme.bodySmall?.copyWith(color: scheme.error),
      counterStyle: textTheme.bodySmall,
    ),
    snackBarTheme: SnackBarThemeData(
      contentTextStyle: textTheme.bodyLarge?.copyWith(
        color: scheme.onInverseSurface,
      ),
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: textTheme.bodySmall?.copyWith(color: scheme.onInverseSurface),
    ),
    cardTheme: const CardThemeData(elevation: 0),
    // Narrower margins than Material's 40 at the sides, so dialogs on a
    // small phone have room for large text.
    dialogTheme: const DialogThemeData(
      insetPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 80,
      labelTextStyle: WidgetStateProperty.all(
        textTheme.labelLarge?.copyWith(
          fontSize: kMinFontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

/// Shows the new page straight away, with no slide or fade.
class _NoTransitionBuilder extends PageTransitionsBuilder {
  const _NoTransitionBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

/// The colours of a button that deletes or stops something for good.
///
/// In the light theme this is the theme's deep red: words and edge on the
/// page, or white words on a deep red fill when [filled]. In the dark theme
/// the theme's error colour is a pale pink, which reads as calm rather than
/// as a warning, so the button is always a deep red fill with white words
/// (over 9:1) and a light red edge that stands out from the dark page.
({Color? fill, Color label, Color? edge}) destructiveColours(
  ColorScheme scheme, {
  bool filled = false,
}) {
  if (scheme.brightness == Brightness.dark) {
    return (fill: _darkDestructiveFill, label: Colors.white, edge: _darkEdge);
  }
  return filled
      ? (fill: scheme.error, label: scheme.onError, edge: null)
      : (fill: null, label: scheme.error, edge: scheme.error);
}

/// Material's deep red for dark themes (its error container tone).
const _darkDestructiveFill = Color(0xFF93000A);

/// Material's light red for dark themes (its standard error tone).
const _darkEdge = Color(0xFFFFB4AB);

/// The style for a button that deletes, from [destructiveColours]. Works
/// for outlined and filled buttons alike.
ButtonStyle destructiveButtonStyle(ColorScheme scheme, {bool filled = false}) {
  final c = destructiveColours(scheme, filled: filled);
  return OutlinedButton.styleFrom(
    foregroundColor: c.label,
    iconColor: c.label,
    backgroundColor: c.fill,
    side: c.edge == null
        ? BorderSide.none
        : BorderSide(color: c.edge!, width: 2),
  );
}

/// Buttons look rounded on one line, and keep their words clear of the
/// corners when a label wraps at large text sizes, which a pill's round
/// ends would cut into.
const wrapSafeShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(20)),
);

/// Room above and below a label that wraps onto two or three lines.
const wrapSafePadding = EdgeInsets.symmetric(horizontal: 24, vertical: 10);

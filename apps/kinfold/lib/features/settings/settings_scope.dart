import 'package:material_ui/material_ui.dart';

import '../../data/settings.dart';

/// Makes [AppSettings] available to the Settings screen and rebuilds its
/// dependants when a setting changes.
///
/// Screens that only need to know whether to reduce motion should read
/// `MediaQuery.disableAnimationsOf(context)` instead: the app sets it from
/// this setting and the phone's own setting together.
class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({
    super.key,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  static AppSettings of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'No SettingsScope above this context');
    return scope!.notifier!;
  }

  /// The settings, or null outside the app (as in some tests).
  static AppSettings? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()?.notifier;
}

/// Applies [settings] beneath the [MaterialApp]: the larger of the player's
/// and the phone's text size (at most 200%), and reduced motion if either
/// asks for it.
class ApplySettings extends StatelessWidget {
  const ApplySettings({super.key, required this.settings, required this.child});

  final AppSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The phone's scale, as a single factor (Android may scale non-linearly;
    // 18 pt is a fair reference for body text).
    final platform = media.textScaler.scale(18) / 18;
    final scale = settings.effectiveTextScale(platform);
    final theme = Theme.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: TextScaler.linear(scale),
        disableAnimations: media.disableAnimations || settings.reduceMotion,
      ),
      // The bar at the top of each page grows with the text, so its title
      // and buttons are not cut off at large sizes.
      child: Theme(
        data: theme.copyWith(
          appBarTheme: theme.appBarTheme.copyWith(
            toolbarHeight: toolbarHeightFor(scale),
            iconTheme: (theme.appBarTheme.iconTheme ?? theme.iconTheme)
                .copyWith(size: iconSizeFor(scale)),
            actionsIconTheme:
                (theme.appBarTheme.actionsIconTheme ?? theme.iconTheme)
                    .copyWith(size: iconSizeFor(scale)),
          ),
          // Icons grow with the text, more gently, so the back arrow and
          // the arrows beside list rows stay easy to see.
          iconTheme: theme.iconTheme.copyWith(size: iconSizeFor(scale)),
          // Buttons size their icons from their own style, not from the
          // icon theme, so they grow the same way here.
          filledButtonTheme: FilledButtonThemeData(
            style: _withIconSize(theme.filledButtonTheme.style, scale),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: _withIconSize(theme.outlinedButtonTheme.style, scale),
          ),
          textButtonTheme: TextButtonThemeData(
            style: _withIconSize(theme.textButtonTheme.style, scale),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: _withIconSize(theme.elevatedButtonTheme.style, scale),
          ),
          floatingActionButtonTheme: theme.floatingActionButtonTheme.copyWith(
            iconSize: iconSizeFor(scale),
          ),
        ),
        child: child,
      ),
    );
  }
}

ButtonStyle _withIconSize(ButtonStyle? style, double scale) =>
    (style ?? const ButtonStyle()).copyWith(
      iconSize: WidgetStatePropertyAll(buttonIconSizeFor(scale)),
    );

/// The height of the bar at the top of each page for a text [scale]:
/// the usual 56 at 100%, and 88 at 200%.
double toolbarHeightFor(double scale) => 56 + (scale - 1).clamp(0, 1) * 32;

/// The size of icons for a text [scale]: 24 at 100%, and 36 at 200%.
double iconSizeFor(double scale) => 24 + (scale - 1).clamp(0, 1) * 12;

/// The size of icons beside a button's words for a text [scale]: Material's
/// 18 at 100%, growing in step with [iconSizeFor] to 27 at 200%.
double buttonIconSizeFor(double scale) => iconSizeFor(scale) * 18 / 24;

/// [size], an icon size chosen for 100% text, grown with the text as
/// [iconSizeFor] grows Material's 24: a 28 becomes 42 at 200%. For icons
/// given their own size, such as the tick beside an answer.
double scaledIconSize(BuildContext context, double size) =>
    size * iconSizeFor(MediaQuery.textScalerOf(context).scale(1)) / 24;

/// The size of the tab bar's icons for a text [scale]: as [iconSizeFor] up
/// to 150% (30), and no larger, so they stay inside the 32-high highlight
/// behind the chosen tab. Material holds the tab labels at 130% at most.
double navigationIconSizeFor(double scale) => iconSizeFor(scale.clamp(1, 1.5));

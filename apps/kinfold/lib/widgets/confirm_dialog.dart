import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Asks before something that cannot be undone, such as deleting.
///
/// The safe choice ([keepLabel]) is the big filled button, so a quick tap
/// keeps things as they are. The other ([actionLabel]) is red: outlined in
/// the light theme, filled in the dark one (see [destructiveButtonStyle]). Returns true only when [actionLabel] is pressed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String content,
  required String keepLabel,
  required String actionLabel,
}) async {
  final sure = await showDialog<bool>(
    context: context,
    animationStyle: dialogAnimationStyle(context),
    builder: (context) => ConfirmDialog(
      title: title,
      content: content,
      keepLabel: keepLabel,
      actionLabel: actionLabel,
    ),
  );
  return sure ?? false;
}

/// No fade in or out for dialogs when motion is reduced (Kinfold's switch
/// or the phone's).
AnimationStyle? dialogAnimationStyle(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? AnimationStyle.noAnimation : null;

/// The dialog shown by [confirmDialog]. Pops true for [actionLabel] and
/// false for [keepLabel].
class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    required this.content,
    required this.keepLabel,
    required this.actionLabel,
  });

  final String title;
  final String content;
  final String keepLabel;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Announced when the dialog opens, rather than Android's "Alert".
      semanticLabel: title,
      title: Text(title),
      content: Text(content),
      actions: [
        OutlinedButton(
          style: destructiveButtonStyle(Theme.of(context).colorScheme),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(actionLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(keepLabel),
        ),
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Asks before something that cannot be undone, such as deleting.
///
/// The safe choice ([keepLabel]) is the big filled button, so a quick tap
/// keeps things as they are. The other ([actionLabel]) is red: outlined in
/// the light theme, filled in the dark one (see [destructiveButtonStyle]). Returns true only when [actionLabel] is pressed.
///
/// When nothing is lost either way, [destructive] is false: [actionLabel]
/// is then an ordinary outlined button.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String content,
  required String keepLabel,
  required String actionLabel,
  bool destructive = true,
}) async {
  final sure = await showDialog<bool>(
    context: context,
    animationStyle: dialogAnimationStyle(context),
    builder: (context) => ConfirmDialog(
      title: title,
      content: content,
      keepLabel: keepLabel,
      actionLabel: actionLabel,
      destructive: destructive,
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
    this.destructive = true,
  });

  final String title;
  final String content;
  final String keepLabel;
  final String actionLabel;

  /// Whether [actionLabel] removes something, and so is red.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Announced when the dialog opens, rather than Android's "Alert".
      semanticLabel: title,
      // At large text on a small phone, the words and the buttons scroll
      // together rather than run off the bottom of the screen. The buttons
      // are part of the content, as Material keeps its own actions fixed
      // below the scrolling part, where two wrapped buttons alone can be
      // taller than the screen.
      scrollable: true,
      title: Text(title),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(content),
          const SizedBox(height: 24),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            overflowAlignment: OverflowBarAlignment.end,
            overflowSpacing: 8,
            children: [
              OutlinedButton(
                style: destructive
                    ? destructiveButtonStyle(Theme.of(context).colorScheme)
                    : null,
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(actionLabel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(keepLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

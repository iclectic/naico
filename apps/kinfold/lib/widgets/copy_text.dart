import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../logging.dart';

/// Copies [text] and says whether it worked. Copying can fail, for example
/// in a browser that does not allow it, and the person should know.
Future<void> copyText(
  BuildContext context,
  String text, {
  String done = 'Copied.',
}) async {
  final messenger = ScaffoldMessenger.of(context);
  var copied = true;
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } on Object catch (error) {
    logProblem('Could not copy', error);
    copied = false;
  }
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        copied ? done : 'Could not copy. Please try again in a moment.',
      ),
    ),
  );
}

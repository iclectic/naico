import 'package:flutter/foundation.dart';

/// Whether logs may include an error's message.
///
/// Only in debug builds. An error's message can quote what it was reading,
/// such as a story or a name (a `FormatException` from `jsonDecode` quotes
/// the saved text), and release logs can be read with developer tools on a
/// connected computer. Release logs say what went wrong and the kind of
/// error, never the details.
@visibleForTesting
bool logDetails = kDebugMode;

/// Logs that [what] went wrong, with [error] described by [describeError].
void logProblem(String what, [Object? error]) =>
    debugPrint(error == null ? what : '$what (${describeError(error)})');

/// The whole error in debug builds; only its kind in release builds.
String describeError(Object error) =>
    logDetails ? '$error' : '${error.runtimeType}';

/// In release builds, reports framework and uncaught errors by kind only,
/// for the reason given in [logDetails]. Does nothing in debug builds,
/// which keep Flutter's full reports for developers.
void installReleaseErrorLogging() {
  if (logDetails) return;
  FlutterError.onError = (details) =>
      logProblem('Error in ${details.library ?? 'Kinfold'}', details.exception);
  PlatformDispatcher.instance.onError = (error, _) {
    logProblem('Unhandled error', error);
    return true;
  };
}

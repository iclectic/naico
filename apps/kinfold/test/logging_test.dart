// Release logs can be read with developer tools on a connected computer,
// so they must never quote what the person wrote.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/logging.dart';

/// Runs [body] as a release build would log, and returns what it printed.
List<String> _releaseLogs(void Function() body) {
  final lines = <String>[];
  final print = debugPrint;
  debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
  logDetails = false;
  try {
    body();
  } finally {
    debugPrint = print;
    logDetails = kDebugMode;
  }
  return lines;
}

void main() {
  const secret = 'Lunch with Grace at the old house';

  test('damaged saved data is logged without quoting it', () {
    final lines = _releaseLogs(() {
      // Truncated in the middle of a record, so jsonDecode fails and its
      // FormatException quotes the text.
      StoryRepository(
        store: InMemoryStore({
          'stories.v1': '[{"id": "s1", "title": "$secret", "text": ',
        }),
      );
      // A readable list with a record that is not.
      StoryRepository(
        store: InMemoryStore({
          'stories.v1': '[{"id": "s1", "toldAt": "$secret"}]',
        }),
      );
      Profile(store: InMemoryStore({'profile.preferences': '{"$secret'}));
    });
    expect(lines, hasLength(3));
    for (final line in lines) {
      expect(line, isNot(contains('Grace')));
    }
    expect(lines.first, 'Could not read stories.v1 (FormatException)');
  });

  test('debug builds keep the whole error for developers', () {
    expect(logDetails, isTrue);
    expect(describeError(const FormatException(secret)), contains(secret));
  });

  test('release framework and uncaught errors are logged by kind only', () {
    final flutterOnError = FlutterError.onError;
    final platformOnError = PlatformDispatcher.instance.onError;
    late bool handled;
    final lines = _releaseLogs(() {
      installReleaseErrorLogging();
      FlutterError.onError!(
        FlutterErrorDetails(
          exception: const FormatException(secret),
          library: 'widgets library',
        ),
      );
      handled = PlatformDispatcher.instance.onError!(
        StateError(secret),
        StackTrace.empty,
      );
    });
    FlutterError.onError = flutterOnError;
    PlatformDispatcher.instance.onError = platformOnError;
    expect(handled, isTrue);
    expect(lines, [
      'Error in widgets library (FormatException)',
      'Unhandled error (StateError)',
    ]);
  });
}

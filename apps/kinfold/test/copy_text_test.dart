import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/widgets/copy_text.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpButton(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => copyText(context, 'hello'),
            child: const Text('Copy'),
          ),
        ),
      ),
    ),
  );

  testWidgets('says when the copy worked', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpButton(tester);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, 'hello');
    expect(find.text('Copied.'), findsOneWidget);
  });

  testWidgets('says when the copy failed, instead of "Copied."', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.setData'
          ? throw PlatformException(code: 'denied')
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpButton(tester);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(find.text('Copied.'), findsNothing);
    expect(find.textContaining('Could not copy'), findsOneWidget);
  });
}

// "Share a copy of my data" on the Your data page: the file handed to the
// share sheet, what the person is told, the copies left behind, and the
// accessibility rules for the page.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/your_data/share_data.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:kinfold/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'accessibility_test.dart'
    show expectGuidelines, expectNoSmallText, pumpApp, scrollThrough, tapInList;

/// Points Kinfold's documents and temporary folders at new empty folders
/// for this test.
Future<({Directory docs, Directory temp})> _folders() async {
  final root = await Directory.systemTemp.createTemp('kinfold_share_');
  final docs = Directory('${root.path}/docs')..createSync();
  final temp = Directory('${root.path}/temp')..createSync();
  final (oldDocs, oldTemp) = (
    PhotoStore.documentsPath,
    PhotoStore.temporaryPath,
  );
  PhotoStore.documentsPath = docs.path;
  PhotoStore.temporaryPath = temp.path;
  addTearDown(() {
    PhotoStore.documentsPath = oldDocs;
    PhotoStore.temporaryPath = oldTemp;
    root.deleteSync(recursive: true);
  });
  return (docs: docs, temp: temp);
}

AppScope _scope({
  required KeyValueStore store,
  List<FamilyMemory> memories = const [],
  List<DailyPhoto> daily = const [],
  Widget child = const SizedBox(),
}) => AppScope(
  memories: MemoryRepository(store: store, initial: memories),
  progress: ProgressStore(store: store),
  stories: StoryRepository(store: store),
  profile: Profile(store: store)..setName('Ngozi'),
  habits: HabitStore(store: store),
  store: store,
  recall: RecallStore(store: store),
  dailyPhotos: DailyPhotoStore(store: store, initial: daily),
  child: child,
);

FamilyMemory _memory(String id, String name, String? imagePath) => FamilyMemory(
  id: id,
  personName: name,
  relationship: 'your granddaughter',
  place: 'Lagos',
  year: 2019,
  caption: '',
  addedBy: '',
  imagePath: imagePath,
);

/// A share sheet that records what it was given, reads the file while it
/// is "open", and answers [status], or throws when [status] is null.
class _FakeShareSheet {
  _FakeShareSheet(this.status);

  final ShareResultStatus? status;
  var closed = false;
  ShareParams? params;
  List<int>? bytes;
  String? path;

  Future<ShareResult> call(ShareParams params) async {
    this.params = params;
    final file = params.files!.single;
    path = file.path;
    bytes = await file.readAsBytes();
    closed = true;
    if (status == null) throw PlatformException(code: 'no_share_sheet');
    return ShareResult('', status!);
  }
}

Future<void> _pumpPage(
  WidgetTester tester,
  AppScope Function(Widget child) scope,
  _FakeShareSheet sheet,
) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    scope(
      MaterialApp(
        theme: kinfoldTheme(Brightness.light),
        home: YourDataScreen(shareSheet: sheet.call),
      ),
    ),
  );
}

/// Taps Share and waits, outside the test's fake clock, for the zip to be
/// made (in another isolate) and handed to the share sheet.
Future<void> _share(WidgetTester tester, _FakeShareSheet sheet) async {
  await tester.ensureVisible(find.text(ShareCopySection.shareLabel));
  await tester.pumpAndSettle();
  await tester.tap(find.text(ShareCopySection.shareLabel));
  // Real time passes for the other isolate and the files; the test's
  // clock moves on for the screen.
  for (var i = 0; i < 300 && !sheet.closed; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(sheet.closed, isTrue, reason: 'The share sheet was not opened');
  // Waits for the temporary copy to be deleted: the button says "Making
  // your copy…" until sharing has finished, clean-up included.
  final making = find.text(ShareCopySection.makingLabel);
  for (var i = 0; i < 300 && making.evaluate().isNotEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  expect(making, findsNothing, reason: 'Sharing did not finish');
  await tester.pump();
}

void main() {
  testWidgets('shares one zip with the data, the photos and a README, and '
      'deletes the temporary copy afterwards', (tester) async {
    final folders = (await tester.runAsync(_folders))!;
    final photo = List.generate(300, (i) => i % 256);
    File('${folders.docs.path}/photo_1.jpg').writeAsBytesSync(photo);
    final store = InMemoryStore();
    final sheet = _FakeShareSheet(ShareResultStatus.success);
    late AppScope scope;
    await _pumpPage(
      tester,
      (child) => scope = _scope(
        store: store,
        memories: [
          _memory('m1', 'Amara', 'photo_1.jpg'),
          _memory('m2', 'Tom', 'photo_gone.jpg'),
        ],
        daily: [
          DailyPhoto(
            id: 'd1',
            takenOn: DateTime(2026, 6, 10),
            imagePath: 'data:image/png;base64,${base64Encode([1, 2, 3])}',
            note: 'A red door',
          ),
        ],
        child: child,
      ),
      sheet,
    );
    expect(find.text(ShareCopySection.explanation(web: false)), findsOneWidget);

    await _share(tester, sheet);

    final params = sheet.params!;
    final now = DateTime.now();
    final name =
        'kinfold-my-data-${now.year}-${'${now.month}'.padLeft(2, '0')}-'
        '${'${now.day}'.padLeft(2, '0')}.zip';
    expect(params.fileNameOverrides, [name]);
    expect(params.files!.single.mimeType, 'application/zip');
    expect(params.mailToFallbackEnabled, isFalse);
    // Points from the button, as an iPad needs.
    expect(params.sharePositionOrigin, isNotNull);
    expect(params.sharePositionOrigin!.size, isNot(Size.zero));
    expect(sheet.path, '${folders.temp.path}/kinfold-export/$name');

    final archive = ZipDecoder().decodeBytes(sheet.bytes!);
    final names = {for (final f in archive.files) f.name};
    expect(names, {
      'kinfold-data.json',
      'README.txt',
      'photos/family/1 Amara.jpg',
      'photos/photos-of-the-day/2026-06-10.png',
    });
    expect(
      utf8.decode(archive.findFile('kinfold-data.json')!.readBytes()!),
      YourDataScreen.exportJson(scope),
    );
    expect(archive.findFile('photos/family/1 Amara.jpg')!.readBytes(), photo);
    expect(
      archive.findFile('photos/photos-of-the-day/2026-06-10.png')!.readBytes(),
      [1, 2, 3],
    );
    expect(
      utf8.decode(archive.findFile('README.txt')!.readBytes()!),
      contains('Family photo 2: Tom'),
    );

    // Nothing is left in the temporary folder.
    expect(
      Directory('${folders.temp.path}/kinfold-export').existsSync(),
      isFalse,
    );
    expect(
      find.text(
        'Done. Your copy has gone where you chose. 1 photo could not be '
        'found, so it is not in the copy. The file README.txt in it says '
        'which.',
      ),
      findsOneWidget,
    );
    // The button is back as it was.
    expect(find.text(ShareCopySection.shareLabel), findsOneWidget);
  });

  testWidgets('says so calmly when nothing was shared', (tester) async {
    await tester.runAsync(_folders);
    final sheet = _FakeShareSheet(ShareResultStatus.dismissed);
    await _pumpPage(
      tester,
      (child) => _scope(store: InMemoryStore(), child: child),
      sheet,
    );
    await _share(tester, sheet);
    expect(
      find.text('Nothing was shared. You can make a copy at any time.'),
      findsOneWidget,
    );
  });

  testWidgets('when the share sheet cannot open, offers Copy as text and '
      'leaves no file behind', (tester) async {
    final folders = (await tester.runAsync(_folders))!;
    final sheet = _FakeShareSheet(null);
    await _pumpPage(
      tester,
      (child) => _scope(store: InMemoryStore(), child: child),
      sheet,
    );
    await _share(tester, sheet);
    expect(
      find.text(
        'Could not make the copy. Please try again, or use Copy as text '
        'below.',
      ),
      findsOneWidget,
    );
    expect(
      Directory('${folders.temp.path}/kinfold-export').existsSync(),
      isFalse,
    );
  });

  test('what the person is told after sharing', () {
    String? say(ShareOutcome outcome, {int missing = 0, bool web = false}) =>
        ShareCopySection.message((
          outcome: outcome,
          photosMissing: missing,
        ), web: web);
    expect(say(ShareOutcome.unknown), isNull);
    expect(
      say(ShareOutcome.unknown, web: true),
      'If your browser saved the file rather than sharing it, you will '
      'find it in your Downloads folder.',
    );
    expect(
      say(ShareOutcome.shared, missing: 2),
      'Done. Your copy has gone where you chose. 2 photos could not be '
      'found, so they are not in the copy. The file README.txt in it says '
      'which.',
    );
    expect(say(ShareOutcome.failed, missing: 2), startsWith('Could not make'));
    for (final web in [true, false]) {
      expect(
        ShareCopySection.explanation(web: web),
        contains('Anyone who has the file can read it'),
      );
      expect(
        ShareCopySection.copyExplanation(web: web),
        contains('can read what you copy'),
      );
    }
  });

  testWidgets('Copy as text still copies the data as text', (tester) async {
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
    late AppScope scope;
    await _pumpPage(
      tester,
      (child) => scope = _scope(store: InMemoryStore(), child: child),
      _FakeShareSheet(ShareResultStatus.success),
    );
    expect(
      find.text(ShareCopySection.copyExplanation(web: false)),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text(ShareCopySection.copyLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ShareCopySection.copyLabel));
    await tester.pumpAndSettle();
    expect(copied, YourDataScreen.exportJson(scope));
    expect(
      find.text('Copied. Open an email or a document, then choose Paste.'),
      findsOneWidget,
    );
  });

  group('copies left on the phone', () {
    test('Delete everything removes every copy of the zip, and nothing '
        'else', () async {
      final folders = await _folders();
      final temp = folders.temp.path;
      final ours = File('$temp/kinfold-export/kinfold-my-data-2026-12-01.zip')
        ..createSync(recursive: true);
      // share_plus's own copy on Android.
      final theirs = File('$temp/share_plus/kinfold-my-data-2026-11-01.zip')
        ..createSync(recursive: true);
      final other = File('$temp/share_plus/something-else.zip')
        ..createSync(recursive: true);
      final outside = File('$temp/kinfold-my-data-2026-10-01.zip')
        ..createSync(recursive: true);
      await YourDataScreen.deleteEverything(
        _scope(store: InMemoryStore()),
        photos: PhotoStore(),
      );
      expect(ours.existsSync(), isFalse);
      expect(Directory('$temp/kinfold-export').existsSync(), isFalse);
      expect(theirs.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      // Only Kinfold's folders are looked in.
      expect(outside.existsSync(), isTrue);
    });

    test('a copy still being made when Delete everything starts is never '
        'shared, and leaves nothing behind', () async {
      final folders = await _folders();
      File('${folders.docs.path}/photo_1.jpg').writeAsBytesSync([1, 2, 3]);
      final scope = _scope(
        store: InMemoryStore(),
        memories: [_memory('m1', 'Amara', 'photo_1.jpg')],
      );
      final sheet = _FakeShareSheet(ShareResultStatus.success);
      // Share is tapped, then Delete everything while the copy is made.
      final sharing = shareMyData(scope, shareSheet: sheet.call);
      final deleting = YourDataScreen.deleteEverything(
        scope,
        photos: PhotoStore(),
      );
      final report = await sharing;
      await deleting;
      expect(sheet.params, isNull, reason: 'The share sheet was opened');
      expect(ShareCopySection.message(report), isNull);
      expect(folders.temp.listSync(recursive: true), isEmpty);
    });

    test('a copy that cannot be written fails calmly and leaves nothing '
        'behind', () async {
      final folders = await _folders();
      File('${folders.docs.path}/photo_1.jpg').writeAsBytesSync([1, 2, 3]);
      final scope = _scope(
        store: InMemoryStore(),
        memories: [_memory('m1', 'Amara', 'photo_1.jpg')],
      );
      final now = DateTime(2026, 12, 25, 9);
      // A folder where the zip should go, so it cannot be written.
      Directory(
        '${folders.temp.path}/${ExportFiles.folderName}/'
        'kinfold-my-data-2026-12-25.zip',
      ).createSync(recursive: true);
      final sheet = _FakeShareSheet(ShareResultStatus.success);
      final report = await shareMyData(scope, shareSheet: sheet.call, now: now);
      expect(report.outcome, ShareOutcome.failed);
      expect(sheet.params, isNull, reason: 'The share sheet was opened');
      expect(folders.temp.listSync(recursive: true), isEmpty);
    });

    test('at start-up, only copies more than an hour old go', () async {
      final folders = await _folders();
      final temp = folders.temp.path;
      final old = File('$temp/share_plus/kinfold-my-data-2026-12-01.zip')
        ..createSync(recursive: true)
        ..setLastModifiedSync(
          DateTime.now().subtract(const Duration(hours: 2)),
        );
      final fresh = File('$temp/share_plus/kinfold-my-data-2026-12-25.zip')
        ..createSync(recursive: true);
      await ExportFiles.deleteLeftovers(
        temp,
        olderThan: const Duration(hours: 1),
      );
      expect(old.existsSync(), isFalse);
      expect(fresh.existsSync(), isTrue);
    });

    test('without the folders (before start-up, or on the web) nothing '
        'happens', () async {
      final saved = PhotoStore.temporaryPath;
      PhotoStore.temporaryPath = null;
      addTearDown(() => PhotoStore.temporaryPath = saved);
      await ExportFiles.deleteAll();
      await ExportFiles.deleteLeftovers('/no/such/folder');
    });
  });

  group('accessibility of the Your data page', () {
    for (final brightness in Brightness.values) {
      testWidgets('meets Flutter\'s guidelines (${brightness.name})', (
        tester,
      ) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await pumpApp(tester);
        await tapInList(tester, find.text('Your data'));
        await tester.pumpAndSettle();
        final handle = tester.ensureSemantics();
        await expectGuidelines(tester);
        await tester.ensureVisible(find.text(ShareCopySection.copyLabel));
        await tester.pumpAndSettle();
        await expectGuidelines(tester);
        // The buttons say what they do, with no icon read out on its own.
        expect(
          tester.getSemantics(
            find.widgetWithText(FilledButton, ShareCopySection.shareLabel),
          ),
          isSemantics(
            label: ShareCopySection.shareLabel,
            isButton: true,
            isEnabled: true,
            hasTapAction: true,
            isFocusable: true,
            hasEnabledState: true,
          ),
        );
        handle.dispose();
      });
    }

    testWidgets('fits a small phone at 200% text', (tester) async {
      await pumpApp(tester, textScale: 2, size: const Size(320, 568));
      await tapInList(tester, find.text('Your data'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectNoSmallText(tester, 'Your data');
      await scrollThrough(tester, where: 'Your data');
      final list = find
          .descendant(
            of: find.byType(YourDataScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      tester.state<ScrollableState>(list).position.jumpTo(0);
      await tester.pumpAndSettle();
      for (final label in [
        ShareCopySection.shareLabel,
        ShareCopySection.copyLabel,
        'Delete everything',
      ]) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        await tester.scrollUntilVisible(button, 100, scrollable: list);
        await tester.pumpAndSettle();
        final size = tester.getSize(button);
        expect(size.width, lessThanOrEqualTo(320 - 32), reason: label);
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
        // The words wrap rather than being cut off.
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(of: button, matching: find.text(label)),
        );
        expect(text.didExceedMaxLines, isFalse, reason: label);
      }
    });
  });
}

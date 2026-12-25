import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/widgets/memory_photo.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('PhotoStore.resolve', () {
    test('joins a saved file name to the documents folder', () {
      expect(
        PhotoStore.resolve('photo_1.jpg', documents: '/new/Documents'),
        '/new/Documents/photo_1.jpg',
      );
    });

    test('repairs absolute paths saved before an app update', () {
      // iOS moves the app container, so the old folder no longer exists.
      expect(
        PhotoStore.resolve(
          '/var/mobile/Containers/Data/Application/OLD/Documents/photo_1.jpg',
          documents: '/var/mobile/Containers/Data/Application/NEW/Documents',
        ),
        '/var/mobile/Containers/Data/Application/NEW/Documents/photo_1.jpg',
      );
    });

    test('leaves data URLs alone and ignores empty values', () {
      expect(
        PhotoStore.resolve('data:image/png;base64,AA=='),
        startsWith('data:'),
      );
      expect(PhotoStore.resolve(null), isNull);
      expect(PhotoStore.resolve(''), isNull);
    });
  });

  test('delete removes the app copy and never throws', () async {
    final dir = Directory.systemTemp.createTempSync('kinfold_photos');
    addTearDown(() => dir.deleteSync(recursive: true));
    PhotoStore.documentsPath = dir.path;
    addTearDown(() => PhotoStore.documentsPath = null);
    final file = File('${dir.path}/photo_1.jpg')..writeAsBytesSync([1, 2]);

    await PhotoStore().delete('photo_1.jpg');
    expect(file.existsSync(), isFalse);
    // Already gone, a data URL, or nothing at all: quietly does nothing.
    await PhotoStore().delete('photo_1.jpg');
    await PhotoStore().delete('data:image/png;base64,AA==');
    await PhotoStore().delete(null);
  });

  test('a damaged saved value never resolves to the folder itself', () {
    for (final odd in ['/', '..', '.', 'a/..', 'photos/']) {
      expect(PhotoStore.resolve(odd, documents: '/docs'), isNull, reason: odd);
    }
  });

  test('delete only removes Kinfold\'s own photo copies', () async {
    final dir = Directory.systemTemp.createTempSync('kinfold_photos');
    addTearDown(() => dir.deleteSync(recursive: true));
    PhotoStore.documentsPath = dir.path;
    addTearDown(() => PhotoStore.documentsPath = null);
    final other = File('${dir.path}/notes.txt')..writeAsStringSync('x');
    // A damaged or edited saved value naming another file.
    await PhotoStore().delete('notes.txt');
    await PhotoStore().delete('../notes.txt');
    expect(other.existsSync(), isTrue);
  });

  group('pick', () {
    late Directory docs;
    setUp(() {
      docs = Directory.systemTemp.createTempSync('kinfold_pick');
      PhotoStore.documentsPath = docs.path;
    });
    tearDown(() {
      PhotoStore.documentsPath = null;
      docs.deleteSync(recursive: true);
    });

    test('saves a copy in the documents folder and returns its name', () async {
      final store = PhotoStore(
        picker: _FakePicker(
          XFile.fromData(
            Uint8List.fromList([1, 2, 3]),
            path: '/picker/IMG_1.HEIC',
          ),
        ),
      );
      final saved = await store.pick(ImageSource.gallery);
      expect(saved, matches(RegExp(r'^photo_\d+\.HEIC$')));
      expect(File('${docs.path}/$saved').readAsBytesSync(), [1, 2, 3]);
      expect(PhotoStore.resolve(saved), '${docs.path}/$saved');
    });

    test('a name with no extension is saved as .jpg', () async {
      final store = PhotoStore(
        picker: _FakePicker(
          XFile.fromData(Uint8List.fromList([9]), path: '/picker/camera'),
        ),
      );
      expect(await store.pick(ImageSource.camera), endsWith('.jpg'));
    });

    test('a picked name cannot reach outside the documents folder', () async {
      final store = PhotoStore(
        picker: _FakePicker(
          XFile.fromData(
            Uint8List.fromList([4]),
            name: 'IMG.jpg/../../escaped',
            path: '/picker/x',
          ),
        ),
      );
      final saved = await store.pick(ImageSource.gallery);
      expect(saved, matches(RegExp(r'^photo_\d+\.jpg$')));
      expect(docs.listSync().single.path, '${docs.path}/$saved');
    });

    test('odd extensions are saved as .jpg', () {
      expect(PhotoStore.fileNameFor('IMG_1.HEIC', 5), 'photo_5.HEIC');
      expect(PhotoStore.fileNameFor('a.png', 5), 'photo_5.png');
      for (final odd in ['a.', 'a.j pg', 'a.toolongext', 'a.jpg\u0000', '.']) {
        expect(PhotoStore.fileNameFor(odd, 5), 'photo_5.jpg', reason: odd);
      }
    });

    test('cancelling saves nothing', () async {
      final store = PhotoStore(picker: _FakePicker(null));
      expect(await store.pick(ImageSource.gallery), isNull);
      expect(docs.listSync(), isEmpty);
    });
  });

  test('deleteAll removes app copies and picker copies only', () async {
    final docs = Directory.systemTemp.createTempSync('kinfold_docs');
    final temp = Directory.systemTemp.createTempSync('kinfold_temp');
    addTearDown(() {
      docs.deleteSync(recursive: true);
      temp.deleteSync(recursive: true);
    });
    PhotoStore.documentsPath = docs.path;
    PhotoStore.temporaryPath = temp.path;
    final cleans = PhotoStore.cleansTemporaryFolder;
    PhotoStore.cleansTemporaryFolder = () => true;
    addTearDown(() {
      PhotoStore.documentsPath = null;
      PhotoStore.temporaryPath = null;
      PhotoStore.cleansTemporaryFolder = cleans;
    });
    File make(String path) => File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync([1]);
    final ours = make('${docs.path}/photo_1.jpg');
    final otherDoc = make('${docs.path}/notes.jpg');
    final picker = make('${temp.path}/image_picker_123.jpg');
    // Newer Android photo picker: original name in a subfolder.
    final nested = make('${temp.path}/0b7c/IMG_2041.HEIC');
    final notImage = make('${temp.path}/cache.bin');

    await PhotoStore().deleteAll();

    expect(ours.existsSync(), isFalse);
    expect(picker.existsSync(), isFalse);
    expect(nested.existsSync(), isFalse);
    // Only Kinfold's own photo_ files in documents; non-images stay.
    expect(otherDoc.existsSync(), isTrue);
    expect(notImage.existsSync(), isTrue);
  });

  test('deleteAll never follows links out of the app folders', () async {
    final docs = Directory.systemTemp.createTempSync('kinfold_docs');
    final temp = Directory.systemTemp.createTempSync('kinfold_temp');
    final outside = Directory.systemTemp.createTempSync('kinfold_outside');
    addTearDown(() {
      for (final d in [docs, temp, outside]) {
        d.deleteSync(recursive: true);
      }
    });
    PhotoStore.documentsPath = docs.path;
    PhotoStore.temporaryPath = temp.path;
    final cleans = PhotoStore.cleansTemporaryFolder;
    PhotoStore.cleansTemporaryFolder = () => true;
    addTearDown(() {
      PhotoStore.documentsPath = null;
      PhotoStore.temporaryPath = null;
      PhotoStore.cleansTemporaryFolder = cleans;
    });
    final precious = File('${outside.path}/precious.jpg')
      ..writeAsBytesSync([1]);
    final alsoPrecious = File('${outside.path}/photo_9.jpg')
      ..writeAsBytesSync([1]);
    Link('${temp.path}/linked').createSync(outside.path);
    Link('${temp.path}/one.jpg').createSync(precious.path);
    Link('${docs.path}/photo_9.jpg').createSync(alsoPrecious.path);

    await PhotoStore().deleteAll();

    expect(precious.existsSync(), isTrue);
    expect(alsoPrecious.existsSync(), isTrue);
  });

  test('on a computer, the shared temporary folder is left alone', () async {
    final docs = Directory.systemTemp.createTempSync('kinfold_docs');
    final temp = Directory.systemTemp.createTempSync('kinfold_temp');
    addTearDown(() {
      docs.deleteSync(recursive: true);
      temp.deleteSync(recursive: true);
    });
    PhotoStore.documentsPath = docs.path;
    PhotoStore.temporaryPath = temp.path;
    final cleans = PhotoStore.cleansTemporaryFolder;
    PhotoStore.cleansTemporaryFolder = () => false;
    addTearDown(() {
      PhotoStore.documentsPath = null;
      PhotoStore.temporaryPath = null;
      PhotoStore.cleansTemporaryFolder = cleans;
    });
    final someoneElses = File('${temp.path}/holiday.jpg')
      ..writeAsBytesSync([1]);
    await PhotoStore().deleteAll();
    expect(someoneElses.existsSync(), isTrue);
  });

  group('MemoryPhoto', () {
    FamilyMemory withImage(String? path) => FamilyMemory(
      id: 'm',
      personName: 'Ada',
      relationship: 'your friend',
      place: 'Leeds',
      year: 1970,
      caption: '',
      addedBy: 'Ada',
      imagePath: path,
    );

    testWidgets('a malformed data URL shows the placeholder', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MemoryPhoto(memory: withImage('data:image/png;base64,%%%')),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    });

    test('data URLs are decoded once, not on every rebuild', () {
      final url = 'data:image/png;base64,${base64Encode([1, 2, 3])}';
      final first = MemoryPhoto.decodeDataUrl(url);
      expect(first, [1, 2, 3]);
      // The same bytes object keeps the image cache hit across rebuilds.
      expect(identical(MemoryPhoto.decodeDataUrl(url), first), isTrue);
    });

    testWidgets('a data URL photo keeps the same image across rebuilds', (
      tester,
    ) async {
      final url = 'data:image/png;base64,${base64Encode([1, 2, 3, 4])}';
      Future<ImageProvider> pump() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: MemoryPhoto(memory: withImage(url))),
          ),
        );
        return tester.widget<Image>(find.byType(Image)).image;
      }

      expect(await pump(), await pump());
    });
  });
}

/// Returns [file] for any pick, as if the person had chosen it.
class _FakePicker extends ImagePicker {
  _FakePicker(this.file);
  final XFile? file;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => file;
}

// The zip made by "Share a copy of my data": what is in it, and that it
// reads back exactly. See lib/features/your_data/data_export.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/daily_photo.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/habit_store.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/recall_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/your_data/data_export.dart';
import 'package:kinfold/features/your_data/your_data_screen.dart';
import 'package:material_ui/material_ui.dart';

final _day = DateTime(2026, 12, 25, 14, 30);

/// Bytes that stand in for a photo, different for each [seed].
Uint8List _photo(int seed, [int length = 64]) =>
    Uint8List.fromList(List.generate(length, (i) => (i * 7 + seed) % 256));

String _dataUrl(Uint8List bytes, [String type = 'image/png']) =>
    'data:$type;base64,${base64Encode(bytes)}';

FamilyMemory _memory(String id, String name, String? imagePath) => FamilyMemory(
  id: id,
  personName: name,
  relationship: '',
  place: '',
  year: 0,
  caption: '',
  addedBy: '',
  imagePath: imagePath,
);

DailyPhoto _daily(String id, DateTime day, String imagePath) =>
    DailyPhoto(id: id, takenOn: day, imagePath: imagePath, note: 'A note');

Archive _unzip(DataExport export) => ZipDecoder().decodeBytes(export.bytes);

Map<String, Uint8List> _files(Archive archive) => {
  for (final f in archive.files)
    if (f.isFile) f.name: f.readBytes()!,
};

String _readme(Archive archive) =>
    utf8.decode(archive.findFile(exportReadmeName)!.readBytes()!);

void main() {
  test('the file is named after the day it was made', () {
    expect(exportFileName(_day), 'kinfold-my-data-2026-12-25.zip');
    expect(
      exportFileName(DateTime(2027, 3, 4)),
      'kinfold-my-data-2027-03-04.zip',
    );
  });

  test('holds the JSON, every photo and the README, and reads back '
      'exactly', () {
    final files = {
      '/docs/photo_1.jpg': _photo(1),
      '/docs/photo_2.png': _photo(2),
      '/docs/photo_3.heic': _photo(3),
    };
    final webPhoto = _photo(4);
    final json = jsonEncode({'name': 'Ada', 'stories': []});
    final photos = exportPhotos(
      [
        _memory('m1', 'Amara', 'photo_1.jpg'),
        // Shown with a drawing: no file, and not missing.
        _memory('m2', 'Tom', null),
        _memory('m3', 'Grace', _dataUrl(webPhoto)),
      ],
      [
        _daily('d1', DateTime(2026, 6, 10), 'photo_2.png'),
        _daily('d2', DateTime(2026, 6, 11), 'photo_3.heic'),
      ],
    );
    final export = buildDataExport(
      json: json,
      photos: photos,
      readFile: (saved) => files['/docs/$saved'],
      madeAt: _day,
    );

    expect(export.fileName, 'kinfold-my-data-2026-12-25.zip');
    expect(export.photosIncluded, 4);
    expect(export.photosMissing, isEmpty);

    final archive = _unzip(export);
    final contents = _files(archive);
    expect(contents.keys, {
      'kinfold-data.json',
      'README.txt',
      'photos/family/1 Amara.jpg',
      'photos/family/3 Grace.png',
      'photos/photos-of-the-day/2026-06-10.png',
      'photos/photos-of-the-day/2026-06-11.heic',
    });
    expect(utf8.decode(contents['kinfold-data.json']!), json);
    expect(contents['photos/family/1 Amara.jpg'], files['/docs/photo_1.jpg']);
    expect(contents['photos/family/3 Grace.png'], webPhoto);
    expect(
      contents['photos/photos-of-the-day/2026-06-10.png'],
      files['/docs/photo_2.png'],
    );
    expect(
      contents['photos/photos-of-the-day/2026-06-11.heic'],
      files['/docs/photo_3.heic'],
    );

    final readme = _readme(archive);
    expect(readme, contains('Made on 25 December 2026.'));
    expect(readme, contains('There are 4 photos in this copy.'));
    expect(readme, contains('your-data-format.md'));
    expect(readme, isNot(contains('Photos not included')));
    // Opens with its line breaks in Windows Notepad.
    expect(readme, contains('\r\n'));
    expect(readme.replaceAll('\r\n', ''), isNot(contains('\n')));
  });

  test('photos are stored as they are; the text is compressed', () {
    final export = buildDataExport(
      json: 'x' * 10000,
      photos: [
        ExportPhoto(
          kind: ExportPhotoKind.family,
          position: 1,
          saved: _dataUrl(_photo(1, 5000), 'image/jpeg'),
          label: 'Amara',
        ),
      ],
      readFile: (_) => null,
      madeAt: _day,
    );
    final archive = _unzip(export);
    expect(
      archive.findFile('photos/family/1 Amara.jpg')!.compression,
      CompressionType.none,
    );
    expect(
      archive.findFile(exportJsonName)!.compression,
      CompressionType.deflate,
    );
  });

  test('missing and damaged photos are left out and named in the README', () {
    final export = buildDataExport(
      json: '{}',
      photos: exportPhotos(
        [
          _memory('m1', 'Amara', 'photo_1.jpg'),
          _memory('m2', 'Tom', 'photo_gone.jpg'),
          _memory('m3', 'Grace', 'data:image/png;base64,%%%not base64'),
          _memory('m4', 'Ike', 'photo_throws.jpg'),
        ],
        [_daily('d1', DateTime(2026, 6, 10), 'photo_empty.jpg')],
      ),
      readFile: (saved) => switch (saved) {
        'photo_1.jpg' => _photo(1),
        'photo_throws.jpg' => throw const FileSystemException('locked'),
        'photo_empty.jpg' => Uint8List(0),
        _ => null,
      },
      madeAt: _day,
    );
    expect(export.photosIncluded, 1);
    expect(export.photosMissing.map((p) => p.label), [
      'Tom',
      'Grace',
      'Ike',
      '10 June 2026',
    ]);
    final archive = _unzip(export);
    expect(_files(archive).keys.where((n) => n.startsWith('photos/')), [
      'photos/family/1 Amara.jpg',
    ]);
    final readme = _readme(archive);
    expect(readme, contains('There is 1 photo in this copy.'));
    expect(readme, contains('Photos not included'));
    expect(readme, contains('  - Family photo 2: Tom'));
    expect(readme, contains('  - Family photo 3: Grace'));
    expect(readme, contains('  - Family photo 4: Ike'));
    expect(readme, contains('  - Photo of the day: 10 June 2026'));
  });

  group('file names inside the zip are safe', () {
    String nameFor(String label, {String saved = 'photo_1.jpg'}) {
      final export = buildDataExport(
        json: '{}',
        photos: [
          ExportPhoto(
            kind: ExportPhotoKind.family,
            position: 1,
            saved: saved,
            label: label,
          ),
        ],
        readFile: (_) => _photo(1),
        madeAt: _day,
      );
      return _files(_unzip(export)).keys
          .singleWhere((n) => n.startsWith('photos/'));
    }

    test('nothing can reach outside the photos folder', () {
      expect(nameFor('../../etc/passwd'), 'photos/family/1 etc passwd.jpg');
      expect(
        nameFor(r'C:\Windows\system32'),
        'photos/family/1 C Windows system32.jpg',
      );
      expect(nameFor('/'), 'photos/family/1.jpg');
      expect(nameFor('..'), 'photos/family/1.jpg');
      expect(nameFor(''), 'photos/family/1.jpg');
    });

    test('characters some computers refuse are removed', () {
      expect(nameFor('a<b>c:d"e|f?g*h'), 'photos/family/1 a b c d e f g h.jpg');
      expect(nameFor('Tom\u0000\n\tJones'), 'photos/family/1 Tom Jones.jpg');
      expect(nameFor('Mum & Dad 🎉.'), 'photos/family/1 Mum Dad.jpg');
    });

    test('names in any language are kept', () {
      expect(nameFor('Zoë Ó Briain'), 'photos/family/1 Zoë Ó Briain.jpg');
      expect(nameFor('Ngozi’s aunt'), 'photos/family/1 Ngozi’s aunt.jpg');
      expect(nameFor("Ngozi's aunt"), "photos/family/1 Ngozi's aunt.jpg");
      expect(nameFor('王芳'), 'photos/family/1 王芳.jpg');
    });

    test('long names are shortened', () {
      final name = nameFor('A' * 300);
      expect(name, 'photos/family/1 ${'A' * 40}.jpg');
    });

    test('odd extensions become .jpg', () {
      expect(nameFor('Amara', saved: 'photo_1'), 'photos/family/1 Amara.jpg');
      expect(
        nameFor('Amara', saved: 'photo_1.j/p?g'),
        'photos/family/1 Amara.jpg',
      );
      expect(
        nameFor('Amara', saved: 'photo_1.toolongext'),
        'photos/family/1 Amara.jpg',
      );
      expect(
        nameFor('Amara', saved: 'photo_1.JPEG'),
        'photos/family/1 Amara.jpg',
      );
      expect(
        nameFor('Amara', saved: 'data:image/webp;base64,AAAA'),
        'photos/family/1 Amara.webp',
      );
      expect(
        nameFor('Amara', saved: 'data:text/html;base64,AAAA'),
        'photos/family/1 Amara.jpg',
      );
    });

    test('two photos never share a name', () {
      final export = buildDataExport(
        json: '{}',
        photos: exportPhotos([], [
          // Damaged data could hold two photos for one day.
          _daily('d1', DateTime(2026, 6, 10), 'photo_1.jpg'),
          _daily('d2', DateTime(2026, 6, 10), 'photo_2.jpg'),
          _daily('d3', DateTime(2026, 6, 10), 'photo_3.JPG'),
        ]),
        readFile: (_) => _photo(1),
        madeAt: _day,
      );
      expect(
        _files(_unzip(export)).keys.where((n) => n.startsWith('photos/')),
        [
          'photos/photos-of-the-day/2026-06-10.jpg',
          'photos/photos-of-the-day/2026-06-10 (2).jpg',
          'photos/photos-of-the-day/2026-06-10 (3).jpg',
        ],
      );
    });

    test('every name is relative, in a known folder, with no ..', () {
      final export = buildDataExport(
        json: '{}',
        photos: exportPhotos(
          [
            for (final (i, label) in [
              '..',
              '/etc',
              r'a\..\b',
              '. .',
              'CON',
            ].indexed)
              _memory('m$i', label, 'photo_$i.jpg'),
          ],
          [_daily('d', DateTime(2026, 1, 1), '../../photo_x.png')],
        ),
        readFile: (_) => _photo(1),
        madeAt: _day,
      );
      for (final name in _files(_unzip(export)).keys) {
        expect(name, isNot(startsWith('/')), reason: name);
        expect(name.split('/'), isNot(contains('..')), reason: name);
        expect(name, isNot(contains(r'\')), reason: name);
        expect(
          name == exportJsonName ||
              name == exportReadmeName ||
              RegExp(r'^photos/(family|photos-of-the-day)/[^/]+\.[a-z0-9]+$')
                  .hasMatch(name),
          isTrue,
          reason: name,
        );
      }
    });
  });

  test('a large amount of data reads back exactly', () {
    // Years of use: 300 family photos and 400 photos of the day of 100 KB
    // each (70 MB), and a 5 MB JSON.
    final memories = [
      for (var i = 0; i < 300; i++)
        _memory('m$i', 'Person $i', 'photo_m$i.jpg'),
    ];
    final days = [
      for (var i = 0; i < 400; i++)
        _daily(
          'd$i',
          DateTime(2025, 1, 1).add(Duration(days: i)),
          'photo_d$i.jpg',
        ),
    ];
    final json = jsonEncode({
      'sessions': [for (var i = 0; i < 50000; i++) 'session $i ${'x' * 80}'],
    });
    final watch = Stopwatch()..start();
    final export = buildDataExport(
      json: json,
      photos: exportPhotos(memories, days),
      readFile: (saved) => _photo(saved.hashCode, 100 * 1024),
      madeAt: _day,
    );
    watch.stop();
    // ignore: avoid_print
    print(
      'Large export: ${export.bytes.length ~/ (1024 * 1024)} MB '
      'in ${watch.elapsedMilliseconds} ms',
    );
    expect(export.photosIncluded, 700);
    final contents = _files(_unzip(export));
    expect(contents, hasLength(702));
    expect(utf8.decode(contents[exportJsonName]!), json);
    expect(
      contents['photos/family/300 Person 299.jpg'],
      _photo('photo_m299.jpg'.hashCode, 100 * 1024),
    );
    expect(
      contents['photos/photos-of-the-day/2026-02-04.jpg'],
      _photo('photo_d399.jpg'.hashCode, 100 * 1024),
    );
  });

  test('on phones the zip is streamed to its file, one photo at a time, '
      'and reads back exactly', () {
    final root = Directory.systemTemp.createTempSync('kinfold_export_');
    addTearDown(() => root.deleteSync(recursive: true));
    // Many photo files on disk: 300 of 40 KB (12 MB).
    const count = 300;
    const photoSize = 40 * 1024;
    final memories = [
      for (var i = 0; i < count; i++)
        _memory('m$i', 'Person $i', '${root.path}/photo_$i.jpg'),
    ];
    for (var i = 0; i < count; i++) {
      File('${root.path}/photo_$i.jpg').writeAsBytesSync(_photo(i, photoSize));
    }
    // One family photo is missing; it must still be named in the README.
    File('${root.path}/photo_7.jpg').deleteSync();
    final json = jsonEncode({'name': 'Ada', 'note': 'x' * 5000});
    final photos = exportPhotos(memories, []);
    final zipPath = '${root.path}/kinfold-my-data-2026-12-25.zip';

    // Each read checks how much of what was read before is already in the
    // file: what is not is what the builder is holding.
    var read = 0;
    var mostHeld = 0;
    Uint8List? readFile(String path) {
      final file = File(path);
      if (!file.existsSync()) return null;
      final written = File(zipPath).existsSync()
          ? File(zipPath).lengthSync()
          : 0;
      final held = read - written;
      if (held > mostHeld) mostHeld = held;
      final bytes = file.readAsBytesSync();
      read += bytes.length;
      return bytes;
    }

    final summary = writeDataExportFile(
      json: json,
      photos: photos,
      readFile: readFile,
      madeAt: _day,
      path: zipPath,
    );
    expect(summary.fileName, 'kinfold-my-data-2026-12-25.zip');
    expect(summary.photosIncluded, count - 1);
    expect(summary.photosMissing.map((p) => p.label), ['Person 7']);
    expect(read, (count - 1) * photoSize);
    // Never more than the write buffer (256 KB) and one photo behind:
    // the photos read so far (11.6 MB at the last) are never all held.
    expect(mostHeld, lessThanOrEqualTo(256 * 1024 + photoSize));

    final bytes = File(zipPath).readAsBytesSync();
    // The same zip, byte for byte, as the one made in memory.
    expect(
      bytes,
      buildDataExport(
        json: json,
        photos: photos,
        readFile: (path) {
          final file = File(path);
          return file.existsSync() ? file.readAsBytesSync() : null;
        },
        madeAt: _day,
      ).bytes,
    );
    final archive = ZipDecoder().decodeBytes(bytes);
    final contents = _files(archive);
    expect(contents, hasLength(count + 1));
    expect(utf8.decode(contents[exportJsonName]!), json);
    for (var i = 0; i < count; i++) {
      if (i == 7) continue;
      expect(
        contents['photos/family/${i + 1} Person $i.jpg'],
        _photo(i, photoSize),
        reason: 'photo $i',
      );
      expect(
        archive.findFile('photos/family/${i + 1} Person $i.jpg')!.compression,
        CompressionType.none,
      );
    }
    final readme = _readme(archive);
    expect(readme, contains('There are ${count - 1} photos in this copy.'));
    expect(readme, contains('  - Family photo 8: Person 7'));
  });

  test('a zip that cannot be written throws, for the caller to report', () {
    final root = Directory.systemTemp.createTempSync('kinfold_export_');
    addTearDown(() => root.deleteSync(recursive: true));
    // A file stands where the folder should be.
    File('${root.path}/kinfold-export').writeAsStringSync('');
    expect(
      () => writeDataExportFile(
        json: '{}',
        photos: const [],
        readFile: (_) => null,
        madeAt: _day,
        path: '${root.path}/kinfold-export/kinfold-my-data-2026-12-25.zip',
      ),
      throwsA(isA<FileSystemException>()),
    );
  });

  test('the README describes every part of the JSON', () {
    final store = InMemoryStore();
    final scope = AppScope(
      memories: MemoryRepository(store: store),
      progress: ProgressStore(store: store),
      stories: StoryRepository(store: store),
      profile: Profile(store: store),
      habits: HabitStore(store: store),
      store: store,
      recall: RecallStore(store: store),
      dailyPhotos: DailyPhotoStore(store: store),
      child: const SizedBox(),
    );
    final json =
        jsonDecode(YourDataScreen.exportJson(scope)) as Map<String, Object?>;
    expect(exportJsonParts.map((p) => p.$1).toList(), json.keys.toList());
    final readme = exportReadme(madeAt: _day, photosIncluded: 0);
    for (final key in json.keys) {
      expect(readme, contains('  - $key: '), reason: key);
    }
  });
}

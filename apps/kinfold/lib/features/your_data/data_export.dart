/// Builds the zip file for "Share a copy of my data", in Dart only, so it
/// can be tested without the share sheet, the file system or a phone.
///
/// The zip holds:
///
/// - `kinfold-data.json`: the same text as Copy as text
///   (`YourDataScreen.exportJson`);
/// - `photos/family/…` and `photos/photos-of-the-day/…`: every photo file
///   Kinfold keeps;
/// - `README.txt`: what is inside, in plain English.
///
/// See docs/your-data-format.md.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../../data/daily_photo.dart';
import '../../data/family_memory.dart';

/// Which kind of photo an [ExportPhoto] is.
enum ExportPhotoKind {
  /// A family photo (`memories` in the JSON).
  family,

  /// A photo of the day (`photosOfTheDay` in the JSON).
  ofTheDay,
}

/// A photo to put in the zip, as Kinfold saved it.
class ExportPhoto {
  const ExportPhoto({
    required this.kind,
    required this.position,
    required this.saved,
    required this.label,
    this.day,
  });

  final ExportPhotoKind kind;

  /// Where the item is in its list in `kinfold-data.json`, from 1. Family
  /// photo file names start with it, so each photo can be matched to its
  /// details.
  final int position;

  /// The saved value: a file path or name on phones, or a `data:` URL on
  /// the web.
  final String saved;

  /// Says which photo this is, for the README when it cannot be found,
  /// such as "Amara" or "10 June 2026".
  final String label;

  /// The day a photo of the day was taken; names its file.
  final DateTime? day;
}

/// What went into a zip.
class DataExportSummary {
  const DataExportSummary({
    required this.fileName,
    required this.photosIncluded,
    required this.photosMissing,
  });

  /// `kinfold-my-data-YYYY-MM-DD.zip`.
  final String fileName;

  /// How many photo files are in the zip.
  final int photosIncluded;

  /// Photos that could not be read, and so are not in the zip. Each is
  /// named in the README.
  final List<ExportPhoto> photosMissing;
}

/// The finished zip, in memory, and what went into it.
class DataExport extends DataExportSummary {
  const DataExport({
    required this.bytes,
    required super.fileName,
    required super.photosIncluded,
    required super.photosMissing,
  });

  /// The zip file's contents.
  final Uint8List bytes;
}

/// The photos to put in the zip: every family photo that has a photo
/// file (not those shown with a drawing) and every photo of the day, in
/// the order they are listed in `kinfold-data.json`.
List<ExportPhoto> exportPhotos(
  List<FamilyMemory> memories,
  List<DailyPhoto> photosOfTheDay,
) => [
  for (final (i, m) in memories.indexed)
    if (m.imagePath case final saved? when saved.isNotEmpty)
      ExportPhoto(
        kind: ExportPhotoKind.family,
        position: i + 1,
        saved: saved,
        label: m.personName,
      ),
  for (final (i, p) in photosOfTheDay.indexed)
    if (p.imagePath.isNotEmpty)
      ExportPhoto(
        kind: ExportPhotoKind.ofTheDay,
        position: i + 1,
        saved: p.imagePath,
        label: _longDay(p.takenOn),
        day: p.takenOn,
      ),
];

/// The name of the zip made on [day]: `kinfold-my-data-YYYY-MM-DD.zip`.
String exportFileName(DateTime day) => 'kinfold-my-data-${_isoDay(day)}.zip';

/// The JSON file's name inside the zip.
const exportJsonName = 'kinfold-data.json';

/// The README's name inside the zip.
const exportReadmeName = 'README.txt';

/// Builds the zip in memory, for the web, where the photos are already
/// in memory as `data:` URLs and there is no file to write to.
///
/// [json] is the text of `YourDataScreen.exportJson`. [readFile] reads a
/// photo file from a path (on phones); it returns null, or throws, when the
/// file cannot be read. `data:` URLs (the web) are decoded here, without
/// [readFile]. Photos that cannot be read are left out and named in the
/// README, so nothing goes missing without a word.
///
/// Each photo is decoded only when it is written, so only one photo is
/// held besides the zip itself. Phones use [writeDataExportFile], which
/// does not hold the zip either.
DataExport buildDataExport({
  required String json,
  required List<ExportPhoto> photos,
  required Uint8List? Function(String path) readFile,
  required DateTime madeAt,
}) {
  // Room for the whole zip from the start, so it is not copied as it
  // grows: photos are stored as they are, and the text shrinks.
  var size = 64 * 1024 + json.length ~/ 2;
  for (final photo in photos) {
    final saved = photo.saved;
    if (saved.startsWith('data:')) size += saved.length * 3 ~/ 4 + 256;
  }
  final output = OutputMemoryStream(size: size);
  final summary = writeDataExport(
    json: json,
    photos: photos,
    readFile: readFile,
    madeAt: madeAt,
    output: output,
  );
  return DataExport(
    bytes: output.getBytes(),
    fileName: summary.fileName,
    photosIncluded: summary.photosIncluded,
    photosMissing: summary.photosMissing,
  );
}

/// Writes the zip to a new file at [path], as [buildDataExport] makes it,
/// without holding it in memory: each photo is read, written and let go
/// before the next, so at most one photo and a small buffer are held,
/// however many photos there are. For phones and tablets.
///
/// Throws if the file cannot be written; the caller deletes what was
/// written.
DataExportSummary writeDataExportFile({
  required String json,
  required List<ExportPhoto> photos,
  required Uint8List? Function(String path) readFile,
  required DateTime madeAt,
  required String path,
}) {
  final output = OutputFileStream(path, bufferSize: 256 * 1024);
  try {
    return writeDataExport(
      json: json,
      photos: photos,
      readFile: readFile,
      madeAt: madeAt,
      output: output,
    );
  } finally {
    output.closeSync();
  }
}

/// Writes the zip to [output], one entry at a time: the JSON, each photo
/// that can be read, then the README. Each photo's bytes are let go once
/// written. See [buildDataExport] for [json] and [readFile].
DataExportSummary writeDataExport({
  required String json,
  required List<ExportPhoto> photos,
  required Uint8List? Function(String path) readFile,
  required DateTime madeAt,
  required OutputStream output,
}) {
  final encoder = ZipEncoder()
    ..startEncode(output, level: DeflateLevel.bestSpeed);
  final modified = madeAt.millisecondsSinceEpoch ~/ 1000;

  void add(String name, List<int> bytes, {required bool compress}) {
    final file = ArchiveFile.bytes(name, bytes)..lastModTime = modified;
    // Photos are already compressed; storing them as they are is quicker
    // and makes the zip no bigger.
    if (!compress) file.compression = CompressionType.none;
    encoder.add(file, autoClose: false);
  }

  add(exportJsonName, utf8.encode(json), compress: true);

  final used = <String>{};
  final missing = <ExportPhoto>[];
  var included = 0;
  for (final photo in photos) {
    final bytes = _read(photo.saved, readFile);
    if (bytes == null || bytes.isEmpty) {
      missing.add(photo);
      continue;
    }
    final name = _uniqueName(
      _folder(photo.kind),
      _baseName(photo),
      _extension(photo.saved),
      used,
    );
    add(name, bytes, compress: false);
    included++;
  }

  add(
    exportReadmeName,
    utf8.encode(
      exportReadme(madeAt: madeAt, photosIncluded: included, missing: missing),
    ),
    compress: true,
  );
  // No archive comment, as `ZipEncoder.encodeBytes` writes.
  encoder.endEncode(comment: null);

  return DataExportSummary(
    fileName: exportFileName(madeAt),
    photosIncluded: included,
    photosMissing: missing,
  );
}

/// The README inside the zip, in plain English. Lists [missing] photos, if
/// any.
String exportReadme({
  required DateTime madeAt,
  required int photosIncluded,
  List<ExportPhoto> missing = const [],
}) {
  final b = StringBuffer()
    ..writeln('A copy of your Kinfold data')
    ..writeln('===========================')
    ..writeln()
    ..writeln('Made on ${_longDay(madeAt)}.')
    ..writeln()
    ..writeln(
      'This copy holds everything Kinfold had saved about you on that day. '
      'Kinfold made it only because you asked, and sent it only where you '
      'chose. Anyone who has this file can read it, so keep it somewhere '
      'you trust.',
    )
    ..writeln()
    ..writeln('What is inside')
    ..writeln('--------------')
    ..writeln()
    ..writeln(
      '$exportJsonName: everything you added and did, as text. Any text '
      'editor can open it. The parts are:',
    )
    ..writeln();
  for (final (key, meaning) in exportJsonParts) {
    b.writeln('  - $key: $meaning');
  }
  b
    ..writeln()
    ..writeln(
      'photos/family: your family photos. Each name starts with a number: '
      'the first family photo listed under "memories" in $exportJsonName '
      'is 1, the next is 2, and so on. Family photos shown with a drawing '
      'instead of a photo have no file.',
    )
    ..writeln()
    ..writeln(
      'photos/photos-of-the-day: your photos of the day, each named after '
      'the day it was taken ("takenOn" under "photosOfTheDay").',
    )
    ..writeln()
    ..writeln(
      photosIncluded == 1
          ? 'There is 1 photo in this copy.'
          : 'There are $photosIncluded photos in this copy.',
    );
  if (missing.isNotEmpty) {
    b
      ..writeln()
      ..writeln('Photos not included')
      ..writeln('-------------------')
      ..writeln()
      ..writeln(
        'Kinfold could not find or read these photo files on the device, '
        'so they are not in this copy. Their details are still in '
        '$exportJsonName.',
      )
      ..writeln();
    for (final p in missing) {
      b.writeln(
        p.kind == ExportPhotoKind.family
            ? '  - Family photo ${p.position}: ${p.label}'
            : '  - Photo of the day: ${p.label}',
      );
    }
  }
  b
    ..writeln()
    ..writeln('More about this copy')
    ..writeln('--------------------')
    ..writeln()
    ..writeln(
      'Each part is explained in full in Kinfold\'s guide "What is in Copy '
      'my data" (your-data-format.md, in the docs folder of Kinfold\'s '
      'source code).',
    );
  // Windows Notepad and others expect these line endings in a .txt file.
  return b.toString().replaceAll('\n', '\r\n');
}

/// Every top-level part of `kinfold-data.json`, with a few words on each,
/// for the README. A test checks it matches the JSON.
const exportJsonParts = [
  ('name', 'the name given at set-up'),
  (
    'memories',
    'family photos: who is in each, how they are related, where, the year '
        'and the story',
  ),
  ('stories', 'the stories you told'),
  ('photosOfTheDay', 'photos of the day: the day and your note'),
  ('sessions', 'every exercise you played, with each answer'),
  ('weeklyPlans', 'My week'),
  ('recallCards', 'when each recall card is next due'),
  ('preferences', 'your set-up choices'),
  (
    'reminders',
    'whether the reminder is on, when it last changed, and whether the '
        'phone was blocking it',
  ),
  ('quickLookDifficulty', 'how long Quick Look shows its picture'),
  ('challengeLevels', 'the level reached in each of Today\'s challenges'),
  ('photographyCourseWeeksTried', 'weeks of the photography course tried'),
  ('settings', 'text size and Reduce motion'),
  (
    'unreadable',
    'usually empty: saved data Kinfold could not read, kept exactly as it '
        'was',
  ),
];

Uint8List? _read(String saved, Uint8List? Function(String path) readFile) {
  try {
    if (saved.startsWith('data:')) {
      return UriData.parse(saved).contentAsBytes();
    }
    return readFile(saved);
  } on Object {
    // A damaged data: URL or an unreadable file: named in the README.
    return null;
  }
}

String _folder(ExportPhotoKind kind) => switch (kind) {
  ExportPhotoKind.family => 'photos/family',
  ExportPhotoKind.ofTheDay => 'photos/photos-of-the-day',
};

String _baseName(ExportPhoto photo) => switch (photo.kind) {
  ExportPhotoKind.family => [
    '${photo.position}',
    safeFileName(photo.label),
  ].where((s) => s.isNotEmpty).join(' '),
  ExportPhotoKind.ofTheDay =>
    photo.day == null ? 'photo ${photo.position}' : _isoDay(photo.day!),
};

String _uniqueName(
  String folder,
  String base,
  String extension,
  Set<String> used,
) {
  var name = '$folder/$base.$extension';
  for (var n = 2; !used.add(name.toLowerCase()); n++) {
    name = '$folder/$base ($n).$extension';
  }
  return name;
}

/// [text] made safe to use in a file name on any computer: letters (in
/// any language), digits, spaces, hyphens, underscores and apostrophes
/// only, at most 40 characters, and no leading or trailing dots or spaces.
/// Empty when nothing is left.
String safeFileName(String text) {
  final kept = text
      .replaceAll(RegExp(r"[^\p{L}\p{M}\p{N} _'\u2019-]", unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final short = kept.runes.length > 40
      ? String.fromCharCodes(kept.runes.take(40)).trim()
      : kept;
  return short.replaceAll(RegExp(r'^[ .]+|[ .]+$'), '');
}

/// The file extension for a saved photo: from its file name, or from the
/// type in a `data:` URL; `jpg` when neither says.
String _extension(String saved) {
  String? ext;
  if (saved.startsWith('data:')) {
    final match = RegExp(r'^data:image/([A-Za-z0-9.+-]+)').firstMatch(saved);
    ext = match?.group(1);
  } else {
    final name = saved.split(RegExp(r'[/\\]')).last;
    final dot = name.lastIndexOf('.');
    if (dot > 0) ext = name.substring(dot + 1);
  }
  ext = ext?.toLowerCase();
  if (ext == 'jpeg') return 'jpg';
  if (ext == 'svg+xml') return 'svg';
  return ext != null && RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext) ? ext : 'jpg';
}

String _isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _longDay(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

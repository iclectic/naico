import 'dart:io';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_scope.dart';
import '../../clock.dart';
import '../../data/photo_store.dart';
import '../../logging.dart';
import 'data_export.dart';
import 'your_data_screen.dart';

/// Opens the share sheet for [params]. Tests pass their own.
typedef ShareSheet = Future<ShareResult> Function(ShareParams params);

/// The share sheet used when none is given: the phone's, through
/// share_plus. Tests replace it to share a copy through the whole app, as
/// they replace [PhotoStore.shared].
@visibleForTesting
ShareSheet defaultShareSheet = _sharePlus;

Future<ShareResult> _sharePlus(ShareParams params) =>
    SharePlus.instance.share(params);

/// How sharing a copy ended.
enum ShareOutcome {
  /// The person chose where to send it.
  shared,

  /// The person closed the share sheet without choosing.
  dismissed,

  /// The phone or browser did not say what happened. On the web this is
  /// usually a download.
  unknown,

  /// The copy could not be made or shared.
  failed,

  /// Delete everything was started while the copy was being made, so it
  /// was not shared. Nothing more needs saying.
  cancelled,
}

/// What happened, and how many photos could not be included.
typedef ShareReport = ({ShareOutcome outcome, int photosMissing});

/// Makes the zip of everything Kinfold keeps (see `data_export.dart`) and
/// opens the share sheet with it.
///
/// On phones the zip is written to a folder of Kinfold's own inside the
/// temporary folder and deleted once the share sheet closes. On the web it
/// is handed to the browser, which shares it or, more often, downloads it.
/// Never throws.
Future<ShareReport> shareMyData(
  AppScope scope, {
  ShareSheet? shareSheet,
  Rect? origin,
  DateTime? now,
}) async {
  final share = shareSheet ?? defaultShareSheet;
  final madeAt = now ?? AppClock.now();
  final job = _ExportJob(
    json: YourDataScreen.exportJson(scope),
    photos: exportPhotos(scope.memories.memories, scope.dailyPhotos.photos),
    documents: PhotoStore.documentsPath,
    madeAt: madeAt,
  );
  Directory? folder;
  var missing = 0;
  // Delete everything started after this point means the copy, made from
  // data now deleted, must not be shared.
  final deletions = ExportFiles._deletions;
  bool deleted() => ExportFiles._deletions != deletions;
  const cancelled = (outcome: ShareOutcome.cancelled, photosMissing: 0);
  try {
    // Reading every photo and making the zip can take a moment, so on
    // phones it is done away from the screen. (On the web, compute runs it
    // here: the web's photos are already in memory.)
    final String fileName;
    final XFile file;
    if (kIsWeb) {
      final export = await compute(_build, job);
      missing = export.photosMissing.length;
      fileName = export.fileName;
      file = XFile.fromData(
        export.bytes,
        name: fileName,
        mimeType: 'application/zip',
      );
    } else {
      final temp = await ExportFiles.temporaryFolder();
      if (temp == null) return (outcome: ShareOutcome.failed, photosMissing: 0);
      await ExportFiles.deleteLeftovers(temp);
      folder = Directory('$temp/${ExportFiles.folderName}');
      await folder.create(recursive: true);
      fileName = exportFileName(madeAt);
      final path = '${folder.path}/$fileName';
      // The other isolate writes the zip straight to the file, one photo
      // at a time, and sends back only what went into it, so neither
      // isolate ever holds every photo (see writeDataExportFile).
      final summary = await compute(_write, (job: job, path: path));
      missing = summary.photosMissing.length;
      file = XFile(path, name: fileName, mimeType: 'application/zip');
    }
    if (deleted()) return cancelled;
    final result = await share(
      ShareParams(
        files: [file],
        fileNameOverrides: [fileName],
        subject: 'My Kinfold data',
        title: 'A copy of my Kinfold data',
        sharePositionOrigin: origin,
        // Never open an email app with the data written out in it.
        mailToFallbackEnabled: false,
      ),
    );
    return (
      outcome: switch (result.status) {
        ShareResultStatus.success => ShareOutcome.shared,
        ShareResultStatus.dismissed => ShareOutcome.dismissed,
        ShareResultStatus.unavailable => ShareOutcome.unknown,
      },
      photosMissing: missing,
    );
  } on Object catch (error) {
    // Delete everything may have removed the file while it was written.
    if (deleted()) return cancelled;
    logProblem('Could not share a copy of the data', error);
    return (outcome: ShareOutcome.failed, photosMissing: missing);
  } finally {
    // The receiving app has its own copy by now (on Android, share_plus
    // copies it into its own folder first; see [ExportFiles]).
    if (folder != null) await ExportFiles.deleteFolder(folder);
  }
}

class _ExportJob {
  const _ExportJob({
    required this.json,
    required this.photos,
    required this.documents,
    required this.madeAt,
  });

  final String json;
  final List<ExportPhoto> photos;
  final String? documents;
  final DateTime madeAt;
}

DataExport _build(_ExportJob job) => buildDataExport(
  json: job.json,
  photos: job.photos,
  madeAt: job.madeAt,
  // The web has no photo files: its photos are data: URLs.
  readFile: (_) => null,
);

DataExportSummary _write(({_ExportJob job, String path}) work) {
  final job = work.job;
  return writeDataExportFile(
    json: job.json,
    photos: job.photos,
    madeAt: job.madeAt,
    path: work.path,
    // One photo at a time, let go once written.
    readFile: (saved) {
      final path = PhotoStore.resolve(saved, documents: job.documents);
      if (path == null) return null;
      final file = File(path);
      return file.existsSync() ? file.readAsBytesSync() : null;
    },
  );
}

/// The copies of the zip left on the phone, and how they are removed.
///
/// Kinfold writes the zip to `kinfold-export` in the app's temporary
/// folder and deletes it when the share sheet closes. On Android, share_plus
/// first copies it to `share_plus` in the same folder, and removes that
/// copy only at the next share, so [deleteLeftovers] removes it too: at the
/// next share, at start-up after an hour, and in Delete everything.
abstract final class ExportFiles {
  /// Kinfold's own folder for the zip, inside the temporary folder.
  static const folderName = 'kinfold-export';

  /// share_plus's folder for files it shares on Android.
  static const sharePlusFolderName = 'share_plus';

  /// The app's temporary folder, or null when it cannot be found (or on the
  /// web, which has none).
  static Future<String?> temporaryFolder() async {
    if (kIsWeb) return null;
    if (PhotoStore.temporaryPath case final path?) return path;
    try {
      return (await getTemporaryDirectory()).path;
    } on Object catch (error) {
      logProblem('Could not find the temporary folder', error);
      return null;
    }
  }

  /// Deletes every copy of the zip in [temp] (the temporary folder) that is
  /// at least [olderThan] old. Never throws.
  static Future<void> deleteLeftovers(
    String temp, {
    Duration olderThan = Duration.zero,
    DateTime? now,
  }) async {
    final cutoff = (now ?? DateTime.now()).subtract(olderThan);
    for (final name in [folderName, sharePlusFolderName]) {
      final dir = Directory('$temp/$name');
      try {
        if (!dir.existsSync()) continue;
        for (final f in dir.listSync(followLinks: false).whereType<File>()) {
          final file = f.uri.pathSegments.last;
          if (!_isExport(file)) continue;
          if (f.lastModifiedSync().isAfter(cutoff)) continue;
          await f.delete();
        }
        if (name == folderName && dir.listSync().isEmpty) await dir.delete();
      } on Object catch (error) {
        logProblem('Could not delete an old copy of the data', error);
      }
    }
  }

  /// Deletes [folder] and what is in it. Never throws.
  static Future<void> deleteFolder(Directory folder) async {
    try {
      if (folder.existsSync()) await folder.delete(recursive: true);
    } on Object catch (error) {
      logProblem('Could not delete the copy of the data', error);
    }
  }

  /// How many times [deleteAll] has been started, so a copy being made
  /// meanwhile is not shared.
  static var _deletions = 0;

  /// Deletes every copy of the zip, of any age, and stops a copy being
  /// made now from being shared. For Delete everything. Like
  /// [PhotoStore.deleteAll], deletes nothing before [PhotoStore.init] has
  /// found the temporary folder (as in tests).
  static Future<void> deleteAll() async {
    _deletions++;
    if (kIsWeb) return;
    final temp = PhotoStore.temporaryPath;
    if (temp != null) await deleteLeftovers(temp);
  }

  static bool _isExport(String name) =>
      name.startsWith('kinfold-my-data-') && name.endsWith('.zip');
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../logging.dart';

/// Picks a photo and keeps a copy the app owns.
///
/// Picker results live in temporary storage that the OS may clear, so on
/// phones and tablets the photo is copied into the app's documents folder.
/// On the web it is stored as a small `data:` URL.
///
/// Only the file *name* is saved with a memory, never the full path: on iOS
/// the documents folder moves when the app is updated or restored from a
/// backup, which would break every saved absolute path. [resolve] turns a
/// saved value back into a path, and also repairs absolute paths saved by
/// earlier versions.
class PhotoStore {
  PhotoStore({this._picker});

  /// The app's documents folder, set once by [init] at startup. Null on the
  /// web and before [init], for example in tests.
  static String? documentsPath;

  /// The app's temporary folder, where the photo picker leaves its copies.
  /// Set by [init]; looked up again when needed if null.
  static String? temporaryPath;

  /// Shared instance used by screens unless one is passed in.
  static PhotoStore shared = PhotoStore();

  /// Looks up the documents folder so [resolve] can be synchronous.
  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      documentsPath = (await getApplicationDocumentsDirectory()).path;
      temporaryPath = (await getTemporaryDirectory()).path;
    } on Object catch (error) {
      logProblem('Could not find the app folders', error);
    }
  }

  static const _imageExtensions = {
    'jpg',
    'jpeg',
    'png',
    'heic',
    'heif',
    'webp',
    'gif',
  };

  static bool _isImage(String name) {
    final dot = name.lastIndexOf('.');
    return dot >= 0 &&
        _imageExtensions.contains(name.substring(dot + 1).toLowerCase());
  }

  /// The file path, or `data:` URL, for a saved photo value. Null when it
  /// cannot be found.
  static String? resolve(String? saved, {String? documents}) {
    if (saved == null || saved.isEmpty) return null;
    if (saved.startsWith('data:')) return saved;
    final docs = documents ?? documentsPath;
    // Absolute paths come from earlier versions; the photo is still in the
    // documents folder, which may have moved since.
    final name = saved.split(RegExp(r'[/\\]')).last;
    if (docs == null) return saved.contains('/') ? saved : null;
    // Only ever a file directly inside the documents folder.
    if (name.isEmpty || name == '.' || name == '..') return null;
    return '$docs/$name';
  }

  /// The name a picked photo is saved under: `photo_<stamp>` and the
  /// picked file's extension, or `.jpg` when it has none or an odd one. The
  /// picked name comes from the picker, so nothing in it may reach outside
  /// the documents folder.
  @visibleForTesting
  static String fileNameFor(String pickedName, int stamp) {
    final dot = pickedName.lastIndexOf('.');
    final extension = dot == -1 ? '' : pickedName.substring(dot);
    final safe = RegExp(r'^\.[A-Za-z0-9]{1,5}$').hasMatch(extension);
    return 'photo_$stamp${safe ? extension : '.jpg'}';
  }

  /// Whether [saved] names one of Kinfold's own photo copies.
  static bool _isOwnCopy(String saved) =>
      saved.split(RegExp(r'[/\\]')).last.startsWith('photo_');

  ImagePicker? _picker;

  /// Lets the player choose or take a photo. Returns the value to save with
  /// the memory, or null when they cancel.
  Future<String?> pick(ImageSource source) async {
    final picked = await (_picker ??= ImagePicker()).pickImage(
      source: source,
      // Plenty for a phone screen, and keeps storage small. The height is
      // limited too, so a very long screenshot cannot become a huge image
      // to decode every time it is shown.
      maxWidth: kIsWeb ? 900 : 1600,
      maxHeight: kIsWeb ? 1800 : 3200,
      imageQuality: kIsWeb ? 70 : 85,
    );
    if (picked == null) return null;

    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      final mime = picked.mimeType ?? 'image/jpeg';
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }

    final docs =
        documentsPath ?? (await getApplicationDocumentsDirectory()).path;
    final fileName = fileNameFor(
      picked.name,
      DateTime.now().microsecondsSinceEpoch,
    );
    await picked.saveTo('$docs/$fileName');
    return fileName;
  }

  /// Deletes every photo file Kinfold has kept, including copies no memory
  /// refers to any more, and the photo picker's temporary copies. Never
  /// throws.
  Future<void> deleteAll() async {
    // No folders are known on the web, or before [init] (as in tests).
    if (kIsWeb || documentsPath == null) return;
    final docs = documentsPath!;
    // Kinfold's own copies in the documents folder (not its subfolders).
    try {
      final dir = Directory(docs);
      if (dir.existsSync()) {
        for (final f in dir.listSync(followLinks: false).whereType<File>()) {
          if (!f.uri.pathSegments.last.startsWith('photo_')) continue;
          if (_isInside(f, dir)) await f.delete();
        }
      }
    } on Object catch (error) {
      logProblem('Could not delete photos in the documents folder', error);
    }
    // The photo picker's copies in the app's own temporary folder. Newer
    // Android versions keep the original name inside a subfolder, so every
    // image file there is removed. Only on phones: on a computer the
    // temporary folder is shared with other programs.
    if (!cleansTemporaryFolder()) return;
    var temp = temporaryPath;
    if (temp == null) {
      try {
        temp = (await getTemporaryDirectory()).path;
      } on Object catch (error) {
        logProblem('Could not find the temporary folder', error);
      }
    }
    if (temp == null || temp == docs) return;
    try {
      final dir = Directory(temp);
      if (!dir.existsSync()) return;
      // Links are never followed, so nothing outside the folder is reached.
      final files = dir
          .listSync(recursive: true, followLinks: false)
          .whereType<File>();
      for (final f in files) {
        final name = f.uri.pathSegments.last;
        if (!name.startsWith('image_picker') && !_isImage(name)) continue;
        if (_isInside(f, dir)) await f.delete();
      }
    } on Object catch (error) {
      logProblem('Could not delete photos in the temporary folder', error);
    }
  }

  /// Whether the temporary folder is cleaned. True on phones; tests can
  /// change it.
  static bool Function() cleansTemporaryFolder = () =>
      Platform.isAndroid || Platform.isIOS;

  /// Whether [file], with any links resolved, is inside [folder].
  static bool _isInside(File file, Directory folder) {
    try {
      final root = folder.resolveSymbolicLinksSync();
      final real = file.resolveSymbolicLinksSync();
      final sep = Platform.pathSeparator;
      return real.startsWith(root.endsWith(sep) ? root : '$root$sep');
    } on Object {
      return false;
    }
  }

  /// Deletes the app's copy of a photo. Never throws: a photo that cannot be
  /// deleted only wastes a little space. Only Kinfold's own copies
  /// (`photo_…`) are deleted, whatever a damaged saved value says.
  Future<void> delete(String? saved) async {
    if (kIsWeb || saved == null || saved.startsWith('data:')) return;
    if (!_isOwnCopy(saved)) return;
    final path = resolve(saved);
    if (path == null) return;
    try {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    } on Object catch (error) {
      logProblem('Could not delete a photo', error);
    }
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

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

  /// Shared instance used by screens unless one is passed in.
  static PhotoStore shared = PhotoStore();

  /// Looks up the documents folder so [resolve] can be synchronous.
  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      documentsPath = (await getApplicationDocumentsDirectory()).path;
    } on Object catch (error) {
      debugPrint('Could not find the documents folder: $error');
    }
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
    return '$docs/$name';
  }

  ImagePicker? _picker;

  /// Lets the player choose or take a photo. Returns the value to save with
  /// the memory, or null when they cancel.
  Future<String?> pick(ImageSource source) async {
    final picked = await (_picker ??= ImagePicker()).pickImage(
      source: source,
      // Plenty for a phone screen, and keeps storage small.
      maxWidth: kIsWeb ? 900 : 1600,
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
    final name = picked.name;
    final dot = name.lastIndexOf('.');
    final extension = dot == -1 ? '.jpg' : name.substring(dot);
    final fileName = 'photo_${DateTime.now().microsecondsSinceEpoch}$extension';
    await picked.saveTo('$docs/$fileName');
    return fileName;
  }

  /// Deletes every photo file Kinfold has kept, including copies no memory
  /// refers to any more, and the photo picker's temporary copies. Never
  /// throws.
  Future<void> deleteAll() async {
    // No folders are known on the web, or before [init] (as in tests).
    if (kIsWeb || documentsPath == null) return;
    final folders = <String?>[documentsPath];
    try {
      folders.add((await getTemporaryDirectory()).path);
    } on Object catch (error) {
      debugPrint('Could not find the temporary folder: $error');
    }
    for (final path in folders.nonNulls) {
      try {
        final dir = Directory(path);
        if (!dir.existsSync()) continue;
        for (final f in dir.listSync().whereType<File>()) {
          final name = f.uri.pathSegments.last;
          final isPhoto =
              name.startsWith('photo_') ||
              (path != documentsPath && name.startsWith('image_picker'));
          if (isPhoto) await f.delete();
        }
      } on Object catch (error) {
        debugPrint('Could not delete photos in $path: $error');
      }
    }
  }

  /// Deletes the app's copy of a photo. Never throws: a photo that cannot be
  /// deleted only wastes a little space.
  Future<void> delete(String? saved) async {
    if (kIsWeb || saved == null || saved.startsWith('data:')) return;
    final path = resolve(saved);
    if (path == null) return;
    try {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    } on Object catch (error) {
      debugPrint('Could not delete photo $saved: $error');
    }
  }
}

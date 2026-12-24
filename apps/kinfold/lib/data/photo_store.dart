import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Picks a photo and keeps a copy the app owns.
///
/// Picker results live in temporary storage that the OS may clear, so on
/// phones and tablets the photo is copied into the app's documents folder.
/// On the web it is stored as a small `data:` URL.
class PhotoStore {
  PhotoStore({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  Future<String?> pick(ImageSource source) async {
    final picked = await _picker.pickImage(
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

    final docs = await getApplicationDocumentsDirectory();
    final name = picked.name;
    final dot = name.lastIndexOf('.');
    final extension = dot == -1 ? '.jpg' : name.substring(dot);
    final path =
        '${docs.path}/photo_${DateTime.now().microsecondsSinceEpoch}$extension';
    await picked.saveTo(path);
    return path;
  }
}

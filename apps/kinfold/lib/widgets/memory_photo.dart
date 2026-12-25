import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show Uint8List;
import 'package:material_ui/material_ui.dart';

import '../data/family_memory.dart';
import '../data/photo_store.dart';

/// Shows a memory's photo, or an illustrated placeholder until one is added.
///
/// Screen readers hear [semanticsLabel]: by default who is in the photo
/// and where and when it was taken (see [describe]). A quiz about the photo
/// passes a label that leaves out the answer.

class MemoryPhoto extends StatelessWidget {
  const MemoryPhoto({
    super.key,
    required this.memory,
    this.height = 220,
    this.label,
  });

  /// A photo of the day as a preview memory, so it can be shown here too.
  MemoryPhoto.daily({
    super.key,
    required String? imagePath,
    this.height = 220,
    String this.label = 'Your photo of the day',
  }) : memory = FamilyMemory(
         id: 'daily',
         personName: '',
         relationship: '',
         place: '',
         year: 0,
         caption: '',
         addedBy: '',
         scene: MemoryScene.garden,
         imagePath: imagePath,
       );

  final FamilyMemory memory;
  final double height;

  /// What a screen reader says for the photo. Null: [describe] the memory.
  final String? label;

  /// What a screen reader says for the photo.
  String get semanticsLabel => label ?? describe(memory);

  /// Who is in [memory]'s photo, and where and when it was taken, as a
  /// screen reader should say it: "Photo of Amara, your granddaughter, at
  /// Brighton beach, 2019".
  static String describe(FamilyMemory memory) {
    final who = [
      memory.personName,
      memory.relationship,
    ].map((s) => s.trim()).where((s) => s.isNotEmpty).join(', ');
    final place = memory.place.trim();
    final buffer = StringBuffer(who.isEmpty ? 'Family photo' : 'Photo of $who');
    if (place.isNotEmpty) buffer.write('${who.isEmpty ? '' : ','} at $place');
    if (memory.year > 0) buffer.write(', ${memory.year}');
    return buffer.toString();
  }

  static const _icons = {
    MemoryScene.home: Icons.home_rounded,
    MemoryScene.beach: Icons.beach_access_rounded,
    MemoryScene.party: Icons.cake_rounded,
    MemoryScene.garden: Icons.local_florist_rounded,
    MemoryScene.travel: Icons.flight_takeoff_rounded,
    MemoryScene.school: Icons.school_rounded,
  };

  // Decoded `data:` URLs (web photos), most recently used last. Decoding on
  // every rebuild would also hand Image.memory new bytes each time, which
  // the image cache treats as a new image, so the photo would be decoded
  // and would flicker again on every rebuild.
  static final _dataCache = <String, Uint8List?>{};
  static const _dataCacheSize = 24;

  /// The bytes of a `data:` URL, or null if it is malformed.
  @visibleForTesting
  static Uint8List? decodeDataUrl(String url) {
    // Removing and re-adding keeps the most recently used entry last.
    Uint8List? bytes;
    if (_dataCache.containsKey(url)) {
      bytes = _dataCache.remove(url);
    } else {
      try {
        bytes = UriData.parse(url).contentAsBytes();
      } on FormatException {
        bytes = null;
      }
    }
    _dataCache[url] = bytes;
    if (_dataCache.length > _dataCacheSize) {
      _dataCache.remove(_dataCache.keys.first);
    }
    return bytes;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final path = PhotoStore.resolve(memory.imagePath);
    Widget placeholder(BuildContext _, Object _, StackTrace? _) =>
        _placeholder(scheme);

    return Semantics(
      // Its own node, so the label is not run into the text around it.
      container: true,
      image: true,

      label: semanticsLabel,

      // The picture, or the placeholder's icon, says nothing more.
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Decode at display size, not the full 1600 px photo.
              final width = constraints.maxWidth;
              final cacheWidth = width.isFinite && width > 0
                  ? (width * MediaQuery.devicePixelRatioOf(context)).round()
                  : null;
              if (path != null && path.startsWith('data:')) {
                final bytes = decodeDataUrl(path);
                if (bytes == null) return _placeholder(scheme);
                return Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  cacheWidth: cacheWidth,
                  gaplessPlayback: true,
                  errorBuilder: placeholder,
                );
              }
              if (path != null && !kIsWeb) {
                return Image.file(
                  File(path),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  cacheWidth: cacheWidth,
                  gaplessPlayback: true,
                  errorBuilder: placeholder,
                );
              }
              return _placeholder(scheme);
            },
          ),
        ),
      ),
    );
  }

  Widget _placeholder(ColorScheme scheme) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [scheme.primaryContainer, scheme.tertiaryContainer],
      ),
    ),
    child: Center(
      child: Icon(
        _icons[memory.scene],
        size: height * 0.4,
        color: scheme.onPrimaryContainer,
      ),
    ),
  );
}

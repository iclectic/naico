import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../data/family_memory.dart';

/// Shows a memory's photo, or an illustrated placeholder until one is added.
class MemoryPhoto extends StatelessWidget {
  const MemoryPhoto({super.key, required this.memory, this.height = 220});

  final FamilyMemory memory;
  final double height;

  static const _icons = {
    MemoryScene.home: Icons.home_rounded,
    MemoryScene.beach: Icons.beach_access_rounded,
    MemoryScene.party: Icons.cake_rounded,
    MemoryScene.garden: Icons.local_florist_rounded,
    MemoryScene.travel: Icons.flight_takeoff_rounded,
    MemoryScene.school: Icons.school_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final path = memory.imagePath;
    final Widget content = switch (path) {
      final p? when p.startsWith('data:') => Image.memory(
        UriData.parse(p).contentAsBytes(),
        fit: BoxFit.cover,
        width: double.infinity,
      ),
      final p? when !kIsWeb => Image.file(
        File(p),
        fit: BoxFit.cover,
        width: double.infinity,
        errorBuilder: (_, _, _) => _placeholder(scheme),
      ),
      _ => _placeholder(scheme),
    };
    return Semantics(
      image: true,
      label: 'Family photo',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(height: height, width: double.infinity, child: content),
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

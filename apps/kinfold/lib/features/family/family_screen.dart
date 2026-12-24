import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../widgets/memory_photo.dart';
import 'add_memory_screen.dart';

/// The family's shared memories, and the way to add more.
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = AppScope.of(context).memories;
    final theme = Theme.of(context);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const AddMemoryScreen())),
        icon: const Icon(Icons.add_photo_alternate_rounded),
        label: const Text('Add a memory'),
      ),
      body: ListenableBuilder(
        listenable: repo,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text(
              'Photos and stories shared by your family. Memory Lane '
              'makes games from them.',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            for (final m in repo.memories.reversed)
              Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MemoryPhoto(memory: m, height: 140),
                      const SizedBox(height: 12),
                      Text(
                        '${m.personName}, ${m.relationship}',
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        '${m.place} · ${m.year}',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(m.caption, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 8),
                      Text(
                        'Shared by ${m.addedBy}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

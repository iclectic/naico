import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../content/sensitive_copy.dart';
import '../your_data/your_data_screen.dart';
import '../../widgets/heading.dart';

/// Links to the evidence page and the memory concerns page.
class InfoLinks extends StatelessWidget {
  const InfoLinks({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget link(String title, IconData icon, Widget page) => Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minTileHeight: 64,
        leading: Icon(icon, size: 32),
        title: Text(title, style: theme.textTheme.titleMedium),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
      ),
    );
    return Column(
      children: [
        link(
          'What the research says',
          Icons.menu_book_rounded,
          const EvidenceScreen(),
        ),
        link(
          'Worried about your memory?',
          Icons.support_rounded,
          const MemoryConcernScreen(),
        ),
        link('Your data', Icons.lock_rounded, const YourDataScreen()),
      ],
    );
  }
}

class EvidenceScreen extends StatelessWidget {
  const EvidenceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('What the research says')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final line in evidenceIntro)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(line, style: theme.textTheme.titleMedium),
            ),
          for (final item in evidenceItems)
            Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Heading(item.title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(item.finding, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 12),
                    Heading(
                      'What it does not show',

                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(item.limits, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: 12),
                    Text(
                      'Source: ${item.source}',
                      style: theme.textTheme.bodyLarge,
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: item.url));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Link copied')),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copy link to source'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MemoryConcernScreen extends StatelessWidget {
  const MemoryConcernScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Worried about your memory?')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final p in memoryConcernParagraphs)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(p, style: theme.textTheme.bodyLarge),
            ),
        ],
      ),
    );
  }
}

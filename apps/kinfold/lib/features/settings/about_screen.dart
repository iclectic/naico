import 'package:material_ui/material_ui.dart';

import '../../widgets/heading.dart';

/// What Kinfold is, what it is not, and the open-source software it uses.
class AboutKinfoldScreen extends StatelessWidget {
  const AboutKinfoldScreen({super.key});

  /// Kept in step with `version` in pubspec.yaml by a test.
  static const version = '0.1.0';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget para(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: theme.textTheme.bodyLarge),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('About Kinfold')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Heading('Kinfold $version', style: theme.textTheme.headlineSmall),

            const SizedBox(height: 12),
            para(
              'Kinfold is a practice app: short exercises for attention, '
              'speed and recall, cards made from your own photos and '
              'stories, and a weekly plan of everyday habits.',
            ),
            para(
              'It is not a medical device and does not give medical '
              'advice. If you are worried about your memory, see '
              '"Worried about your memory?" on the Today page.',
            ),
            para(
              'Everything you add stays in Kinfold on this device. Kinfold '
              'has no account and sends nothing to the internet.',
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Kinfold',
                applicationVersion: version,
              ),
              child: const Text('Open-source software used'),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../data/settings.dart';
import 'settings_scope.dart';
import 'about_screen.dart';
import 'your_plan_screen.dart';
import '../your_data/your_data_screen.dart';
import '../../widgets/heading.dart';

/// Text size and motion, with a preview that changes as you choose.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    final theme = Theme.of(context);
    final steps = AppSettings.textScaleSteps;
    final index = steps.indexWhere((s) => s >= settings.textScale - 0.001);
    final current = index < 0 ? steps.length - 1 : index;
    final percent = (settings.textScale * 100).round();
    final shown = MediaQuery.textScalerOf(context).scale(100) / 100;
    final phoneIsLarger = shown > settings.textScale + 0.01;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Heading('Text size', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                percent == 100 ? 'Standard (100%)' : '$percent%',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: current < steps.length - 1
                  ? () => settings.textScale = steps[current + 1]
                  : null,
              icon: const Icon(Icons.text_increase_rounded),
              label: const Text('Larger text'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: current > 0
                  ? () => settings.textScale = steps[current - 1]
                  : null,
              icon: const Icon(Icons.text_decrease_rounded),
              label: const Text('Smaller text'),
            ),
            if (phoneIsLarger) ...[
              const SizedBox(height: 12),
              Text(
                'Your phone is set to larger text, so Kinfold uses '
                'that size.',
                style: theme.textTheme.bodyLarge,
              ),
            ],
            const SizedBox(height: 16),
            Card(
              color: theme.colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Preview',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This is how text will look. Take your time: there '
                      'is no rush in Kinfold.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Heading('Movement', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.reduceMotion,
              onChanged: (v) => settings.reduceMotion = v,
              title: const Text('Reduce motion'),
              subtitle: Text(
                'Pages appear without sliding, and buttons do not ripple '
                'when tapped.'
                '${View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations ? ' Your phone already reduces motion, so this is on for Kinfold too.' : ''}',
              ),
            ),
            const SizedBox(height: 24),
            Heading('Your plan', style: theme.textTheme.titleLarge),

            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              title: const Text('Your name, goals, days and new words'),
              subtitle: const Text(
                'Change what you chose when you began, turn on a reminder, '
                'and more.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const YourPlanScreen()),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              title: const Text('Your data'),
              subtitle: const Text('Copy everything, or delete it.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const YourDataScreen()),
              ),
            ),
            const SizedBox(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              title: const Text('About Kinfold'),
              subtitle: const Text('Version, and what Kinfold is and is not.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AboutKinfoldScreen(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

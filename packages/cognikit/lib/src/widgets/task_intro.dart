import 'package:material_ui/material_ui.dart';

/// Instructions shown before a task starts, with one large start button.
class TaskIntro extends StatelessWidget {
  const TaskIntro({
    super.key,
    required this.title,
    required this.instructions,
    required this.onStart,
    this.icon,
  });

  final String title;
  final String instructions;
  final VoidCallback onStart;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null)
                Icon(icon, size: 72, color: theme.colorScheme.primary),
              const SizedBox(height: 16),
              Semantics(
                container: true,
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 16),
              Text(
                instructions,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: onStart,
                style: FilledButton.styleFrom(minimumSize: const Size(220, 64)),
                child: const Text('Start'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small progress label, e.g. "3 of 12".
class TaskProgress extends StatelessWidget {
  const TaskProgress({super.key, required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Question $current of $total',
    excludeSemantics: true,
    child: Text(
      '$current of $total',
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );
}

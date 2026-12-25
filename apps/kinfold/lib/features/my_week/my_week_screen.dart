import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../content/habit_suggestions.dart';
import '../../data/habit_store.dart';
import '../../widgets/heading.dart';

/// The weekly plan: a few real-world actions, ticked off as they happen.
class MyWeekScreen extends StatefulWidget {
  const MyWeekScreen({super.key});

  @override
  State<MyWeekScreen> createState() => _MyWeekScreenState();
}

class _MyWeekScreenState extends State<MyWeekScreen> {
  /// Rebuilds when the app comes back, so a new week shows its own plan.
  late final _lifecycle = AppLifecycleListener(onResume: () => setState(() {}));

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _lifecycle; // Created on first build.
    final habits = AppScope.of(context).habits;
    return ListenableBuilder(
      listenable: habits,
      builder: (context, _) {
        final week = habits.thisWeek();
        if (week.isEmpty) return const _ChoosePlan();
        return _WeekPlan(week: week);
      },
    );
  }
}

class _WeekPlan extends StatelessWidget {
  const _WeekPlan({required this.week});

  final List<PlannedHabit> week;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final habits = AppScope.of(context).habits;
    final done = week.where((h) => h.done).length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Heading(
          'Habits done this week: $done of ${week.length}.',
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          done == week.length
              ? 'You have done everything you planned this week.'
              : 'Tap "I did this" each time you do one.',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 16),
        for (final h in week)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    h.suggestion!.category.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(h.suggestion!.text, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    h.target == 1
                        ? (h.done ? 'Done.' : 'Not done yet.')
                        : '${h.timesDone} of ${h.target} times.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      if (!h.done)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 52),
                          ),
                          onPressed: () => habits.markDone(
                            h.habitId,
                            weekStart: h.weekStart,
                          ),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('I did this'),
                        ),
                      if (h.timesDone > 0)
                        TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 52),
                          ),
                          onPressed: () =>
                              habits.undo(h.habitId, weekStart: h.weekStart),
                          child: const Text('Undo'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: const Text('Change this week')),
                body: const SafeArea(child: _ChoosePlan(editing: true)),
              ),
            ),
          ),
          child: const Text('Change this week\'s plan'),
        ),
      ],
    );
  }
}

class _ChoosePlan extends StatefulWidget {
  const _ChoosePlan({this.editing = false});

  /// True when changing an existing plan from its own page.
  final bool editing;

  @override
  State<_ChoosePlan> createState() => _ChoosePlanState();
}

class _ChoosePlanState extends State<_ChoosePlan> {
  Set<String>? _chosen;

  /// Save was tapped before enough were chosen. Said beside Save rather
  /// than in a snack bar, which would cover Save and the count.
  var _tooFew = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chosen ??= {
      for (final h in AppScope.of(context).habits.thisWeek()) h.habitId,
    };
  }

  void _save(List<String> ids) {
    AppScope.of(context).habits.plan(ids);
    if (widget.editing) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final habits = AppScope.of(context).habits;
    final chosen = _chosen!;
    final last = habits.lastWeek();
    final enough = chosen.length >= HabitStore.minPerWeek;
    final full = chosen.length >= HabitStore.maxPerWeek;
    final bar = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_tooFew && !enough) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              _chooseThree,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
        Semantics(
          liveRegion: true,
          child: Text(
            full
                ? 'You have chosen 5, the most for one week.'
                : 'Chosen: ${chosen.length} of 3 to 5.',
            style: theme.textTheme.bodyLarge,
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
          // Always tappable: a greyed-out button looks usable but does
          // nothing, so a tap too early says what is needed instead.
          onPressed: enough
              ? () => _save([
                  for (final s in habitSuggestions)
                    if (chosen.contains(s.id)) s.id,
                ])
              : () => setState(() => _tooFew = true),
          child: const Text('Save my week'),
        ),
      ],
    );
    final children = <Widget>[
      Heading(
        'Choose 3 to 5 things to do this week.',
        style: theme.textTheme.headlineSmall,
      ),
      const SizedBox(height: 4),
      Text(
        'Small, everyday things you can fit around your week.',
        style: theme.textTheme.bodyLarge,
      ),
      if (!widget.editing && last.isNotEmpty) ...[
        const SizedBox(height: 16),
        FilledButton.tonal(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
          onPressed: () => _save([for (final h in last) h.habitId]),
          child: const Text('Use last week\'s plan'),
        ),
      ],
      for (final category in HabitCategory.values) ...[
        const SizedBox(height: 20),
        Heading(category.label, style: theme.textTheme.titleLarge),

        const SizedBox(height: 4),
        for (final s in habitSuggestions.where((s) => s.category == category))
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: chosen.contains(s.id),
            onChanged: !chosen.contains(s.id) && full
                ? null
                : (on) => setState(
                    () => on! ? chosen.add(s.id) : chosen.remove(s.id),
                  ),
            title: Text(s.text, style: theme.textTheme.bodyLarge),
            subtitle: s.timesPerWeek > 1
                ? Text(
                    '${s.timesPerWeek} times this week',
                    style: theme.textTheme.bodyLarge,
                  )
                : null,
          ),
      ],
    ];
    // The count and Save stay in view below the list, so the person can
    // see how many they have chosen while ticking. On a short screen, or
    // with very large text, a pinned bar would leave no room for the list,
    // so it goes at the end of the list instead.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < 560) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [...children, const SizedBox(height: 16), bar],
          );
        }
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: children,
              ),
            ),
            Material(
              color: theme.colorScheme.surfaceContainer,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: bar,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

const _chooseThree = 'Please choose at least 3 things first.';

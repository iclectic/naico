import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/profile.dart';

/// The choices from set-up, to change at any time: what to practise, which
/// days, the time of day, glasses and hearing.
class YourPlanScreen extends StatelessWidget {
  const YourPlanScreen({super.key});

  static const dayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = AppScope.of(context).profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Your plan')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: profile,
          builder: (context, _) {
            final prefs = profile.preferences;
            void save(Preferences p) => profile.preferences = p;
            Widget section(String text) => Padding(
              padding: const EdgeInsets.only(top: 24, bottom: 4),
              child: Text(text, style: theme.textTheme.titleLarge),
            );
            Widget tick(
              String label,
              bool value,
              ValueChanged<bool> onChanged,
            ) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              title: Text(label),
            );
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                section('What would you like to practise?'),
                Text(
                  'Today suggests these first.',
                  style: theme.textTheme.bodyLarge,
                ),
                for (final goal in PractiseGoal.values)
                  tick(
                    goal.label,
                    prefs.goals.contains(goal),
                    (on) => save(
                      prefs.copyWith(
                        goals: on
                            ? {...prefs.goals, goal}
                            : ({...prefs.goals}..remove(goal)),
                      ),
                    ),
                  ),
                section('Which days suit you?'),
                Text(
                  'Your weekly goal is one session on each day you choose. '
                  'Keep at least one day.',
                  style: theme.textTheme.bodyLarge,
                ),
                for (var d = 1; d <= 7; d++)
                  tick(dayNames[d - 1], prefs.days.contains(d), (on) {
                    final days = {...prefs.days};
                    on ? days.add(d) : days.remove(d);
                    if (days.isNotEmpty) save(prefs.copyWith(days: days));
                  }),
                section('What time of day suits you?'),
                Text(
                  'Kinfold does not send reminders yet.',
                  style: theme.textTheme.bodyLarge,
                ),
                for (final t in TimeOfDayChoice.values)
                  tick(
                    t.label,
                    prefs.timeOfDay == t,
                    (on) => save(prefs.copyWith(timeOfDay: t)),
                  ),
                section('Glasses and hearing'),
                tick(
                  'I use glasses for reading',
                  prefs.readingGlasses ?? false,
                  (on) => save(prefs.copyWith(readingGlasses: on)),
                ),
                tick(
                  'I use a hearing aid',
                  prefs.hearingAid ?? false,
                  (on) => save(prefs.copyWith(hearingAid: on)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

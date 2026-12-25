import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/profile.dart';
import '../../widgets/heading.dart';

/// The choices from set-up, to change at any time: what to practise, which
/// days, the time of day, glasses and hearing, and whether to learn new
/// words.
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
              child: Heading(text, style: theme.textTheme.titleLarge),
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
                section('Your name'),
                const _NameField(),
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
                // One choice, so radio buttons: screen readers say so.
                RadioGroup<TimeOfDayChoice>(
                  groupValue: prefs.timeOfDay,
                  onChanged: (t) {
                    if (t != null) save(prefs.copyWith(timeOfDay: t));
                  },
                  child: Column(
                    children: [
                      for (final t in TimeOfDayChoice.values)
                        RadioListTile<TimeOfDayChoice>(
                          contentPadding: EdgeInsets.zero,
                          minTileHeight: 56,
                          value: t,
                          title: Text(t.label),
                        ),
                    ],
                  ),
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
                section('New words'),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  minTileHeight: 56,
                  value: prefs.learnWords,
                  onChanged: (on) => save(prefs.copyWith(learnWords: on)),
                  title: const Text('Learn a new word'),
                  subtitle: const Text(
                    'Adds one new word a day, at most, to your recall cards. '
                    'If you turn this off, no new words are added, and words '
                    'you have started still come back until you rest them.',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Changes the name used on Today. Saved with the Save button.
class _NameField extends StatefulWidget {
  const _NameField();

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _controller = TextEditingController(
    text: AppScope.of(context).profile.name ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please tell us your name');
      return;
    }
    AppScope.of(context).profile.setName(name);
    setState(() => _error = null);
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Your name is saved.')));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          textCapitalization: TextCapitalization.words,
          // The same limit as at set-up.
          inputFormatters: [LengthLimitingTextInputFormatter(60)],
          decoration: InputDecoration(
            labelText: 'Your first name',
            errorText: _error,
          ),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
          onPressed: _save,
          child: const Text('Save name'),
        ),
      ],
    );
  }
}

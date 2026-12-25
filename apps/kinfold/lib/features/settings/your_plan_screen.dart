import 'dart:async';

import 'package:flutter/services.dart' show LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/profile.dart';
import '../../widgets/form_text_field.dart';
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
                Text(
                  'Changes are saved as you go.',
                  style: theme.textTheme.bodyLarge,
                ),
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
                    'you have started still come back until you tap Stop asking '
                    'about this word on its card.',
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

/// Changes the name used on Today. Saved by itself, like the rest of the
/// page: a moment after typing stops, when the box is left, and when the
/// page is. An empty name is never saved.
class _NameField extends StatefulWidget {
  const _NameField();

  /// How long after the last key press the name is saved.
  static const pause = Duration(milliseconds: 600);

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final Profile _profile = AppScope.of(context).profile;
  late final _controller = TextEditingController(text: _profile.name ?? '');
  final _focus = FocusNode(debugLabel: 'Your first name');
  Timer? _pending;
  String? _error;

  // A name typed just before Kinfold is put away is saved straight away,
  // rather than after the pause, in case the phone closes the app.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _save();
    });
    _lifecycle = AppLifecycleListener(onHide: _saveIfPending);
  }

  void _saveIfPending() {
    if (!(_pending?.isActive ?? false)) return;
    _pending!.cancel();
    final name = _controller.text.trim();
    if (name.isNotEmpty && name != _profile.name) _profile.setName(name);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    // Leaving the page part-way through typing still keeps the name. Saved
    // just after, as listeners cannot be told while the page is closing.
    if (_pending?.isActive ?? false) {
      _pending!.cancel();
      final name = _controller.text.trim();
      final profile = _profile;
      if (name.isNotEmpty && name != profile.name) {
        scheduleMicrotask(() => profile.setName(name));
      }
    }
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String text) {
    // The message goes as soon as something is typed.
    if (_error != null && text.trim().isNotEmpty) {
      setState(() => _error = null);
    }
    _pending?.cancel();
    _pending = Timer(_NameField.pause, _save);
  }

  void _save() {
    _pending?.cancel();
    if (!mounted) return;
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please tell us your name');
      return;
    }
    if (_error != null) setState(() => _error = null);
    if (name != _profile.name) _profile.setName(name);
  }

  @override
  Widget build(BuildContext context) {
    return LabelAbove(
      label: 'Your first name',
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        textCapitalization: TextCapitalization.words,
        // The same limit as at set-up.
        inputFormatters: [LengthLimitingTextInputFormatter(60)],
        decoration: InputDecoration(
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
        onChanged: _changed,
        onSubmitted: (_) => _save(),
      ),
    );
  }
}

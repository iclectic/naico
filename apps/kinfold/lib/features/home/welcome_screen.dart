import 'package:cognikit/cognikit.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/profile.dart';
import '../../data/settings.dart';
import '../../widgets/form_text_field.dart';
import '../settings/settings_scope.dart';
import '../settings/your_plan_screen.dart' show ReminderSetting;
import '../../widgets/heading.dart';

/// First launch: a short set-up, meant to take under three minutes.
///
/// Name, text size, what to practise, which days suit, glasses and hearing,
/// then an optional practice. Everything after the name can be skipped, and
/// nothing is final: Settings, under Your plan, can change it later. The name is
/// saved last, so leaving part-way starts set-up again next time.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  /// Below the time of day, where reminders can be shown.
  static const reminderLater =
      'You can turn on a reminder at this time later, in Settings, under '
      'Your plan. It is off unless you do.';

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

enum _Step { name, textSize, goals, days, sightAndHearing, practice }

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _name = TextEditingController();
  String? _error;

  /// Shown after trying to untick the last day.
  bool _keepADay = false;
  var _step = _Step.name;
  var _prefs = const Preferences();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _next() {
    if (_step == _Step.name && _name.text.trim().isEmpty) {
      setState(() => _error = 'Please tell us your name');
      return;
    }
    if (_step == _Step.values.last) {
      _finish();
      return;
    }
    setState(() {
      _error = null;
      _step = _Step.values[_step.index + 1];
    });
  }

  void _back() => setState(() => _step = _Step.values[_step.index - 1]);

  void _finish() {
    final profile = AppScope.of(context).profile;
    profile.preferences = _prefs;
    profile.setName(_name.text);
  }

  Future<void> _practise() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Practice')),
        body: SafeArea(
          child: SpeedTask(
            trialCount: 5,
            reduceMotion: MediaQuery.of(context).disableAnimations,
            // A practice round: nothing is saved.
            onComplete: (_) => Navigator.of(context).pop(),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = _step == _Step.values.last;
    // The phone's back button goes to the previous step, not out of the app.
    return PopScope(
      canPop: _step == _Step.name,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              // A new step opens at its top, not where the last one was.
              key: ValueKey(_step),
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_step != _Step.name)
                      Text(
                        'Step ${_step.index + 1} of ${_Step.values.length}',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ..._content(theme),
                    const SizedBox(height: 24),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 56),
                      ),
                      onPressed: _next,
                      child: Text(switch (_step) {
                        _Step.name => 'Let\'s begin',
                        _ when last => 'Start using Kinfold',
                        _ => 'Next',
                      }),
                    ),
                    if (_step != _Step.name) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 52),
                        ),
                        onPressed: _back,
                        child: const Text('Back'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(ThemeData theme) {
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Heading(text, style: theme.textTheme.headlineMedium),
    );
    Widget body(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: theme.textTheme.bodyLarge),
    );
    Widget choice({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // Screen readers say "selected" as well as showing the tick.
      child: MergeSemantics(
        child: Semantics(
          selected: selected,
          child: selected
              ? FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 56),
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: onTap,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(label),
                )
              : OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 56),
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: onTap,
                  child: Text(label),
                ),
        ),
      ),
    );

    switch (_step) {
      case _Step.name:
        return [
          Icon(
            Icons.local_florist_rounded,
            size: 88,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Heading(
            'Welcome to Kinfold',
            style: theme.textTheme.headlineLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            'Practise attention, speed and memory, and build everyday '
            'habits that support brain health.',
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Setting up takes about three minutes.',
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          LabelAbove(
            label: 'What should we call you?',
            child: TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              inputFormatters: [LengthLimitingTextInputFormatter(60)],
              onSubmitted: (_) => _next(),
              // The message goes as soon as something is typed.
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              style: theme.textTheme.titleLarge,
              decoration: InputDecoration(
                errorText: _error,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
        ];
      case _Step.textSize:
        final settings = SettingsScope.of(context);
        final steps = AppSettings.textScaleSteps;
        final i = steps.indexWhere((s) => s >= settings.textScale - 0.001);
        final current = i < 0 ? steps.length - 1 : i;
        return [
          heading('Is this text easy to read?'),
          body(
            'Make it larger until it is comfortable. You can change this '
            'later in Settings.',
          ),
          Text(
            'Text size: ${(settings.textScale * 100).round()}%',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
            onPressed: current < steps.length - 1
                ? () => settings.textScale = steps[current + 1]
                : null,
            icon: const Icon(Icons.text_increase_rounded),
            label: const Text('Larger text'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
            onPressed: current > 0
                ? () => settings.textScale = steps[current - 1]
                : null,
            icon: const Icon(Icons.text_decrease_rounded),
            label: const Text('Smaller text'),
          ),
        ];
      case _Step.goals:
        return [
          heading('What would you like to practise?'),
          body('Choose any. This only changes what Today suggests first.'),
          for (final g in PractiseGoal.values)
            choice(
              label: g.label,
              selected: _prefs.goals.contains(g),
              onTap: () => setState(() {
                final goals = {..._prefs.goals};
                goals.contains(g) ? goals.remove(g) : goals.add(g);
                _prefs = _prefs.copyWith(goals: goals);
              }),
            ),
        ];
      case _Step.days:
        const names = [
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
          'Sunday',
        ];
        return [
          heading('Which days suit you?'),
          body(
            'Three days a week is a good start. Your weekly goal is one '
            'session on each day you choose.',
          ),
          for (var d = 1; d <= 7; d++)
            choice(
              label: names[d - 1],
              selected: _prefs.days.contains(d),
              onTap: () => setState(() {
                final days = {..._prefs.days};
                days.contains(d) ? days.remove(d) : days.add(d);
                _keepADay = days.isEmpty;
                if (days.isNotEmpty) _prefs = _prefs.copyWith(days: days);
              }),
            ),
          if (_keepADay)
            Semantics(
              container: true,
              liveRegion: true,
              child: body('Choose at least one day.'),
            ),
          const SizedBox(height: 12),
          Heading(
            'What time of day suits you?',
            style: theme.textTheme.titleLarge,
          ),
          body(
            AppScope.of(context).reminders.isSupported
                ? WelcomeScreen.reminderLater
                : ReminderSetting.notHere,
          ),
          for (final t in TimeOfDayChoice.values)
            choice(
              label: t.label,
              selected: _prefs.timeOfDay == t,
              onTap: () =>
                  setState(() => _prefs = _prefs.copyWith(timeOfDay: t)),
            ),
        ];
      case _Step.sightAndHearing:
        return [
          heading('Glasses and hearing'),
          body('Optional. You can change this later in Settings.'),
          Heading(
            'Do you use glasses for reading?',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          choice(
            label: 'Yes',
            selected: _prefs.readingGlasses == true,
            onTap: () =>
                setState(() => _prefs = _prefs.copyWith(readingGlasses: true)),
          ),
          choice(
            label: 'No',
            selected: _prefs.readingGlasses == false,
            onTap: () =>
                setState(() => _prefs = _prefs.copyWith(readingGlasses: false)),
          ),
          if (_prefs.readingGlasses == true)
            body('Keep them nearby: the exercises use small pictures.'),
          const SizedBox(height: 12),
          Heading(
            'Do you use a hearing aid?',
            style: theme.textTheme.titleLarge,
          ),

          const SizedBox(height: 8),
          choice(
            label: 'Yes',
            selected: _prefs.hearingAid == true,
            onTap: () =>
                setState(() => _prefs = _prefs.copyWith(hearingAid: true)),
          ),
          choice(
            label: 'No',
            selected: _prefs.hearingAid == false,
            onTap: () =>
                setState(() => _prefs = _prefs.copyWith(hearingAid: false)),
          ),
          if (_prefs.hearingAid == true)
            body('Kinfold makes no sounds yet, so nothing needs adjusting.'),
        ];
      case _Step.practice:
        return [
          heading('Try a short practice'),
          body(
            'Quick Look shows a picture for a moment, then asks what it was. '
            'The practice takes about two minutes and nothing is saved.',
          ),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
            onPressed: _practise,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start the practice'),
          ),
          const SizedBox(height: 8),
          body('Or skip it and start using Kinfold.'),
        ];
    }
  }
}

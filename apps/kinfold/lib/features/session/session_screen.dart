import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../games/exercise_builder.dart';
import '../games/exercise_exit_guard.dart';
import '../games/game_catalog.dart';
import '../../widgets/heading.dart';
import 'session_plan.dart';
import '../../clock.dart';

/// Runs a short or standard session, one exercise after another.
///
/// Between exercises the person can carry on or stop. Stopping keeps what
/// is done, and Today offers to carry on later the same day.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.kind,
    this.startAt = 0,
    this.screenReader = false,
  });

  final SessionKind kind;
  final int startAt;

  /// Planned for someone using a screen reader: exercises that can only
  /// be followed by sight are left out.
  final bool screenReader;

  static Future<void> open(
    BuildContext context,
    SessionKind kind, {
    int startAt = 0,
    bool screenReader = false,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SessionScreen(
        kind: kind,
        startAt: startAt,
        screenReader: screenReader,
      ),
    ),
  );

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  /// The day the session began. A session that runs past midnight belongs
  /// to that day, so the next day starts fresh rather than "done".
  final _day = SessionProgress.dayOf(AppClock.now());

  late int _index = widget.startAt;

  /// True while showing the pause between two exercises.
  bool _between = false;

  /// The title of an exercise stopped part-way, shown on the next page.
  String? _stopped;

  late final List<String> _ids = widget.kind.taskIdsFor(
    screenReader: widget.screenReader,
  );

  GameInfo get _game => gameById(_ids[_index])!;

  /// Moves on from an exercise stopped part-way. Its answers are not
  /// kept; the rest of the session carries on.
  void _stop() {
    final title = _game.title;
    _done();
    setState(() => _stopped = title);
  }

  void _done([TaskSession? session]) {
    final scope = AppScope.of(context);
    if (session != null) scope.progress.add(session);
    final next = _index + 1;
    SessionProgress(
      kind: widget.kind,
      day: _day,
      nextIndex: next,
      screenReader: widget.screenReader,
    ).save(scope.store);
    setState(() {
      _index = next;
      _between = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = _ids.length;
    if (_index >= total) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.kind.title)),
        body: SafeArea(
          child: _Message(
            icon: Icons.check_circle_rounded,
            text: _stopped != null
                ? '$_stopped stopped. That\'s the end of today\'s session.'
                : 'Done. That\'s today\'s session finished.',
            primary: ('Back to Today', () => Navigator.of(context).pop()),
          ),
        ),
      );
    }
    if (_between) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.kind.title)),
        body: SafeArea(
          child: _Message(
            // A tick reads as "done", which a stopped exercise is not.
            icon: _stopped != null
                ? Icons.pause_circle_outline_rounded
                : Icons.check_circle_outline_rounded,
            text: _stopped != null
                ? '$_stopped stopped. Next: ${_game.title}.'
                : 'That\'s $_index of $total done. Next: ${_game.title}.',
            primary: (
              'Carry on',
              () => setState(() {
                _between = false;
                _stopped = null;
              }),
            ),
            secondary: ('Stop for now', () => Navigator.of(context).pop()),
            // After a stop, "What you have done is saved" would seem to
            // contradict "Your answers so far won't be kept".
            footer:
                'If you stop, you can carry on from here later today. '
                '${_stopped != null ? 'Exercises you finished are saved.' : 'What you have done is saved.'}',
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text('${_index + 1} of $total: ${_game.title}')),
      body: SafeArea(
        child: KeyedSubtree(
          key: ValueKey(_index),
          child: ExerciseExitGuard(
            onStop: _stop,
            child: Builder(
              builder: (context) => buildExercise(
                context,
                _game,
                onComplete: _done,
                onSelfSavedDone: _done,
              ),
            ),
          ),
        ),
      ),
      // Keeps the theme consistent with standalone exercises.
      backgroundColor: theme.colorScheme.surface,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    required this.primary,
    this.secondary,
    this.footer,
  });

  final IconData icon;
  final String text;
  final (String, VoidCallback) primary;
  final (String, VoidCallback)? secondary;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(icon, size: 80, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Heading(
              text,
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: primary.$2,
              child: Text(primary.$1),
            ),
            if (secondary case final s?) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 56),
                ),
                onPressed: s.$2,
                child: Text(s.$1),
              ),
            ],
            if (footer case final f?) ...[
              const SizedBox(height: 16),
              Text(
                f,
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

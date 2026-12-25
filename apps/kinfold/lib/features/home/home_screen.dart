import 'package:cognikit/cognikit.dart' show screenReaderOn;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/profile.dart';
import '../../data/reminders.dart';
import '../../widgets/heading.dart';
import '../daily_photo/daily_photo_screen.dart';
import '../games/game_catalog.dart';
import '../games/games_screen.dart';
import '../stories/tell_story_screen.dart';
import '../info/info_pages.dart';
import '../my_week/my_week_screen.dart';
import '../session/session_plan.dart';
import '../session/session_screen.dart';
import '../settings/settings_scope.dart';

/// Today: the weekly goal, today's story and suggested exercises.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final progress = scope.progress;
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        progress,
        scope.stories,
        scope.profile,
        // What Today suggests depends on whether there are photos.
        scope.memories,
        scope.dailyPhotos,
        scope.reminders,
      ]),
      builder: (context, _) {
        final toldToday = scope.stories.toldToday();
        final thisWeek = progress.daysPlayedThisWeek();
        final returning =
            thisWeek == 0 &&
            progress.daysPlayedLastWeek() == 0 &&
            progress.sessions.isNotEmpty;
        final goal = scope.profile.preferences.weeklyGoalDays;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Heading(
              'Hello, ${scope.profile.name ?? 'there'}',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              returning
                  ? 'Welcome back. Shall we start with a short one?'
                  : 'Days practised this week: '
                        '${thisWeek.clamp(0, goal)} of $goal.',
              style: theme.textTheme.titleLarge,
            ),
            if (!returning && thisWeek >= goal)
              Text(
                'You have reached this week\'s goal.',
                style: theme.textTheme.bodyLarge,
              ),
            const SizedBox(height: 24),
            const SessionCard(),
            const SizedBox(height: 16),
            if (scope.reminders.shouldSuggestQuieter(progress.practisedOn)) ...[
              const QuieterRemindersCard(),
              const SizedBox(height: 16),
            ],
            if (scope.profile.preferences.goals.contains(PractiseGoal.habits))
              const _MyWeekSummary(),
            Card(
              color: theme.colorScheme.tertiaryContainer,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: Icon(
                  toldToday ? Icons.check_circle_rounded : Icons.mic_rounded,
                  size: scaledIconSize(context, 36),
                ),
                title: Text(
                  toldToday ? 'Story told today' : 'Tell today\'s story',
                  style: theme.textTheme.titleLarge,
                ),
                subtitle: Text(
                  toldToday
                      ? 'Tell another, or come back tomorrow to recall it.'
                      : 'A few sentences about anything. Tomorrow, see what '
                            'you remember.',
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TellStoryScreen()),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const DailyPhotoCard(),
            const SizedBox(height: 24),
            Heading('Today\'s exercises', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final game in suggestedGames(
              scope.profile.preferences.goals,
              empty: emptyExercises(scope),
              screenReader: screenReaderOn(context),
            ))
              GameCard(game: game, playedToday: playedToday(progress, game)),
            const SizedBox(height: 24),
            const InfoLinks(),
          ],
        );
      },
    );
  }
}

/// Offers fewer reminder days after three reminders in a row came on days
/// with no exercise. One tap takes it; either answer means it is not
/// offered again for weeks ([Reminders.quietPause]).
class QuieterRemindersCard extends StatelessWidget {
  const QuieterRemindersCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reminders = AppScope.of(context).reminders;
    final messenger = ScaffoldMessenger.of(context);
    final quieter = reminders.quieterSchedule;
    final color = theme.colorScheme.onSecondaryContainer;
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading(
              'Fewer reminders?',
              style: theme.textTheme.titleLarge?.copyWith(color: color),
            ),
            const SizedBox(height: 8),
            Text(
              quieter == null
                  ? 'The last three reminders came on days without a '
                        'session, which is fine. Would you rather have no '
                        'reminder for now?'
                  : 'The last three reminders came on days without a '
                        'session, which is fine. Would fewer days suit you '
                        'better? Kinfold could remind you on '
                        '${dayList(quieter)} only, and your weekly goal '
                        'would be ${quieter.length} days.',
              style: theme.textTheme.bodyLarge?.copyWith(color: color),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                await reminders.acceptQuieter();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      quieter == null
                          ? 'The reminder is off. You can turn it on again '
                                'in Settings, under Your plan.'
                          : 'Reminders now come on ${dayList(quieter)}.',
                    ),
                  ),
                );
              },
              child: Text(
                quieter == null
                    ? 'Turn the reminder off'
                    : 'Remind me on ${quieter.length} days',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: reminders.keepSchedule,
              child: const Text('Keep my days as they are'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Start a short or standard session, or carry on with today's.
class SessionCard extends StatefulWidget {
  const SessionCard({super.key});

  /// Shown when any exercise, recall cards included, was done today but
  /// no session was started. The day already counts towards the week, so
  /// the card says so rather than reading as if nothing had been done.
  static const practisedText =
      'You have practised today, so today counts towards this week. A '
      'session is here if you would like to do more: speed first, then '
      'recall, then a challenge.';

  /// [practisedText] with a screen reader on, when sessions have no speed
  /// exercise.
  static const practisedTextScreenReader =
      'You have practised today, so today counts towards this week. A '
      'session is here if you would like to do more: recall, then a '
      'challenge.';

  @override
  State<SessionCard> createState() => _SessionCardState();
}

class _SessionCardState extends State<SessionCard> {
  /// Opens a session, then refreshes: stopping part-way changes what this
  /// card offers even when no exercise was saved.
  Future<void> _open(
    SessionKind kind, {
    int startAt = 0,
    required bool screenReader,
  }) async {
    await SessionScreen.open(
      context,
      kind,
      startAt: startAt,
      screenReader: screenReader,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    // Rebuilt when an exercise is saved, which can change what it says.
    return ListenableBuilder(
      listenable: scope.progress,
      builder: (context, _) => _build(context, scope),
    );
  }

  Widget _build(BuildContext context, AppScope scope) {
    final theme = Theme.of(context);
    final reader = screenReaderOn(context);
    final unfinished = SessionProgress.unfinishedToday(
      scope.store,
      screenReader: reader,
    );
    // With a screen reader, two kinds of session can end up with the same
    // exercises: only the first is offered.
    final kinds = <SessionKind>[];
    for (final kind in SessionKind.values) {
      final ids = kind.taskIdsFor(screenReader: reader);
      if (!kinds.any(
        (k) => listEquals(k.taskIdsFor(screenReader: reader), ids),
      )) {
        kinds.add(kind);
      }
    }
    final finished = unfinished == null
        ? SessionProgress.finishedToday(scope.store)
        : null;
    Widget button(
      String label,
      VoidCallback onPressed, {
      bool main = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: main
          ? FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: onPressed,
              child: Text(label, textAlign: TextAlign.center),
            )
          : OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: onPressed,
              child: Text(label, textAlign: TextAlign.center),
            ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading('Today\'s session', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            if (finished != null)
              Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: theme.colorScheme.primary,
                    size: scaledIconSize(context, 32),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Today\'s session is done. Well done. You can do '
                      'another if you like.',
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              )
            else if (unfinished == null && scope.progress.practisedToday())
              Text(
                reader
                    ? SessionCard.practisedTextScreenReader
                    : SessionCard.practisedText,
                style: theme.textTheme.bodyLarge,
              )
            else
              Text(
                reader
                    ? 'Recall first, then a challenge. You can stop between '
                          'exercises.'
                    : 'Speed first, then recall, then a challenge. You can '
                          'stop between exercises.',
                style: theme.textTheme.bodyLarge,
              ),
            if (unfinished != null)
              button(
                // Says what comes next rather than how many are "done":
                // an exercise stopped part-way is not.
                'Carry on with '
                '${gameById(unfinished.taskIds[unfinished.nextIndex])?.title ?? 'the session'} '
                '(${unfinished.nextIndex + 1} of '
                '${unfinished.taskIds.length})',
                () => _open(
                  unfinished.kind,
                  startAt: unfinished.nextIndex,
                  screenReader: unfinished.screenReader,
                ),
                main: true,
              ),
            for (final kind in kinds)
              button(
                '${kind.title} (about ${kind.minutes} minutes)',
                () => _open(kind, screenReader: reader),
                main:
                    unfinished == null &&
                    finished == null &&
                    kind == SessionKind.short,
              ),
          ],
        ),
      ),
    );
  }
}

/// Today's three suggestions, led by what the person chose to practise
/// during set-up. With no choice: Quick Look, recall cards, Memory Lane.
///
/// Exercises in [empty] (nothing to show yet, such as Memory Lane before
/// any photos are added) move to the end.
///
/// With [screenReader] on, exercises that can only be followed by sight
/// are left out.
List<GameInfo> suggestedGames(
  Set<PractiseGoal> goals, {
  Set<String> empty = const {},
  bool screenReader = false,
}) {
  const byGoal = {
    PractiseGoal.speed: ['speed', 'challenge_today'],
    PractiseGoal.memory: ['recall_cards', 'memory_lane', 'story_recall'],
  };
  final listed = gameCatalog
      .where((g) => g.inExercises && !(screenReader && g.visualOnly))
      .toList();
  final first = goals.any(byGoal.containsKey)
      ? [
          for (final goal in PractiseGoal.values)
            if (goals.contains(goal)) ...?byGoal[goal],
        ]
      // As the brief puts it: speed leads, then recall.
      : ['speed', 'recall_cards', 'memory_lane'];
  final ordered = [
    for (final id in first)
      if (gameById(id) case final g? when listed.contains(g)) g,
    for (final g in listed)
      if (!first.contains(g.taskId)) g,
  ];
  return [
    ...ordered.where((g) => !empty.contains(g.taskId)),
    ...ordered.where((g) => empty.contains(g.taskId)),
  ].take(3).toList();
}

/// Exercises with nothing to show yet.
Set<String> emptyExercises(AppScope scope) {
  final noPhotos = scope.memories.active.isEmpty;
  final noStories = scope.stories.stories.isEmpty;
  return {
    if (noPhotos) 'memory_lane',
    if (noStories) 'story_recall',
    if (noPhotos && noStories && scope.dailyPhotos.photos.isEmpty)
      'recall_cards',
  };
}

/// For people who chose everyday habits: this week's plan at a glance.
class _MyWeekSummary extends StatelessWidget {
  const _MyWeekSummary();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final habits = AppScope.of(context).habits;
    return ListenableBuilder(
      listenable: habits,
      builder: (context, _) {
        final week = habits.thisWeek();
        final done = week.where((h) => h.done).length;
        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            minTileHeight: 72,
            leading: Icon(
              Icons.event_available_rounded,
              size: scaledIconSize(context, 32),
            ),
            title: Text('My week', style: theme.textTheme.titleLarge),
            subtitle: Text(
              week.isEmpty
                  ? 'Choose a few things to do this week.'
                  : '$done of ${week.length} done this week.',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('My week')),
                  body: const SafeArea(child: MyWeekScreen()),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

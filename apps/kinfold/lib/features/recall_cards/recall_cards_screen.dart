import 'package:cognikit/cognikit.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../data/family_memory.dart';
import '../../data/recall_store.dart';
import '../../data/story.dart';
import '../../widgets/memory_photo.dart';

/// Today's recall cards, one at a time.
///
/// Each card asks the person to try to remember first. Only then does
/// "Show me" reveal the answer, and they say how it went. Reviews are
/// spaced out by [ReviewSchedule].
class RecallCardsScreen extends StatefulWidget {
  const RecallCardsScreen({super.key, this.clock, this.onDone});

  static const taskId = 'recall_cards';

  /// The current time. Defaults to [DateTime.now]; tests pass a fixed day.
  final DateTime Function()? clock;

  /// Called by the end message's button. Defaults to closing the page; a
  /// session uses it to move on to the next exercise.
  final VoidCallback? onDone;

  @override
  State<RecallCardsScreen> createState() => _RecallCardsScreenState();
}

/// A card ready to show: its id, and the memory or story it is about.
class _Card {
  const _Card(this.cardId, this.kind, {this.memory, this.story});

  final String cardId;
  final RecallCardKind kind;
  final FamilyMemory? memory;
  final Story? story;
}

class _RecallCardsScreenState extends State<RecallCardsScreen> {
  List<_Card>? _queue;
  var _index = 0;
  var _revealed = false;
  final _trials = <Trial>[];
  late DateTime _startedAt;
  var _recorded = false;

  /// Whether there were any cards today when the screen opened.
  var _hadCards = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_queue != null) return;
    final scope = AppScope.of(context);
    final memories = scope.memories.memories;
    final stories = scope.stories.stories;
    scope.recall.sync(memories, stories);
    _startedAt = _now();
    final byMemory = {for (final m in memories) m.id: m};
    final byStory = {for (final s in stories) s.id: s};
    _queue = [
      for (final card in scope.recall.today(_startedAt))
        ?_resolve(card.cardId, byMemory, byStory),
    ];
    _hadCards = _queue!.isNotEmpty;
  }

  /// The card with what it is about, or null if that has gone.
  static _Card? _resolve(
    String cardId,
    Map<String, FamilyMemory> memories,
    Map<String, Story> stories,
  ) {
    final ref = RecallCardRef.parse(cardId);
    if (ref == null) return null;
    if (ref.fromStory) {
      final story = stories[ref.sourceId];
      return story == null ? null : _Card(cardId, ref.kind, story: story);
    }
    final memory = memories[ref.sourceId];
    return memory == null ? null : _Card(cardId, ref.kind, memory: memory);
  }

  void _rate(RecallRating rating) {
    final card = _queue![_index];
    AppScope.of(context).recall.rate(card.cardId, rating, _now());
    _trials.add(
      Trial(correct: rating == RecallRating.gotIt, condition: rating.name),
    );
    _next();
  }

  void _rest(FamilyMemory memory) {
    final scope = AppScope.of(context);
    scope.memories.setResting(memory.id, resting: true);
    scope.recall.removeMemory(memory.id);
    // Later cards from the same photo go too, not just this one.
    final queue = _queue!;
    final before = queue.take(_index).toList();
    final after = queue
        .skip(_index + 1)
        .where((c) => c.memory?.id != memory.id)
        .toList();
    setState(() {
      _queue = [...before, ...after];
      _revealed = false;
    });
    _recordIfFinished();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text(
          'This photo is resting. You can use it again from Family photos '
          'and stories, under Exercises.',
        ),
      ),
    );
  }

  void _next() {
    setState(() {
      _index++;
      _revealed = false;
    });
    _recordIfFinished();
  }

  /// Saves the session once the last card is done, so it counts towards
  /// the weekly goal.
  void _recordIfFinished() {
    if (_recorded || _index < _queue!.length || _trials.isEmpty) return;
    _recorded = true;
    AppScope.of(context).progress.add(
      TaskSession(
        taskId: RecallCardsScreen.taskId,
        domain: CognitiveDomain.episodicMemory,
        startedAt: _startedAt,
        trials: _trials,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final queue = _queue!;
    if (!_hadCards) {
      return _EndMessage(
        onDone: widget.onDone,
        icon: Icons.event_available_rounded,
        text: 'Nothing to review today.',
      );
    }
    if (_index >= queue.length) {
      return _EndMessage(
        onDone: widget.onDone,
        icon: Icons.check_circle_rounded,
        text: 'Done. That\'s today\'s cards.',
      );
    }
    final card = queue[_index];
    final theme = Theme.of(context);
    final memory = card.memory;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Card ${_index + 1} of ${queue.length}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        if (memory != null) MemoryPhoto(memory: memory, height: 260),
        if (card.story case final story?)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(story.title, style: theme.textTheme.headlineSmall),
            ),
          ),
        const SizedBox(height: 16),
        Text(switch (card.kind) {
          RecallCardKind.who => 'Who is this?',
          RecallCardKind.where => 'Where was this taken?',
          RecallCardKind.what => 'What happened?',
        }, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        if (!_revealed) ...[
          Text(
            'Take a moment to remember. Then tap Show me.',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: _bigButton,
            onPressed: () => setState(() => _revealed = true),
            child: const Text('Show me'),
          ),
        ] else ...[
          _Answer(card: card),
          const SizedBox(height: 20),
          Text('How did you do?', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          FilledButton(
            style: _bigButton,
            onPressed: () => _rate(RecallRating.gotIt),
            child: const Text('Got it'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            style: _bigButton,
            onPressed: () => _rate(RecallRating.partly),
            child: const Text('Partly'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: _bigButton,
            onPressed: () => _rate(RecallRating.notThisTime),
            child: const Text('Not this time'),
          ),
        ],
        if (memory != null) ...[
          const SizedBox(height: 28),
          TextButton.icon(
            style: _bigButton,
            onPressed: () => _rest(memory),
            icon: const Icon(Icons.bedtime_outlined),
            label: const Text('Rest this photo'),
          ),
        ],
      ],
    );
  }
}

final _bigButton = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
  textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 20)),
);

/// The answer, in the family's own words.
class _Answer extends StatelessWidget {
  const _Answer({required this.card});

  final _Card card;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final memory = card.memory;
    final story = card.story;
    final (String headline, String body, String? footer) = switch (card.kind) {
      RecallCardKind.who => (
        '${memory!.personName}, ${memory.relationship}',
        memory.caption,
        'Shared by ${memory.addedBy}',
      ),
      RecallCardKind.where => (
        '${memory!.place}, ${memory.year}',
        memory.caption,
        'Shared by ${memory.addedBy}',
      ),
      RecallCardKind.what => (
        story!.text,
        [
          if (story.who.trim().isNotEmpty) 'With ${story.who}',
          if (story.where.trim().isNotEmpty) 'At ${story.where}',
        ].join(' · '),
        null,
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(headline, style: theme.textTheme.headlineSmall),
            if (body.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(body, style: theme.textTheme.titleMedium),
            ],
            if (footer != null) ...[
              const SizedBox(height: 12),
              Text(footer, style: theme.textTheme.bodyLarge),
            ],
          ],
        ),
      ),
    );
  }
}

class _EndMessage extends StatelessWidget {
  const _EndMessage({required this.icon, required this.text, this.onDone});

  final IconData icon;
  final String text;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 80, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              text,
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            FilledButton(
              style: _bigButton,
              onPressed: onDone ?? () => Navigator.of(context).maybePop(),
              child: Text(onDone == null ? 'Back' : 'Continue'),
            ),
          ],
        ),
      ),
    );
  }
}

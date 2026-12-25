import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app.dart';
import 'package:kinfold/data/demo_data.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:material_ui/material_ui.dart';

/// Storage that is full: every write fails, as browser storage does when
/// its quota is used up.
class _FullStore extends InMemoryStore {
  @override
  Future<void> write(String key, String value) async =>
      throw StateError('QuotaExceededError');
}

void main() {
  testWidgets('a failed save is explained, not lost silently', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final store = _FullStore();
    final stories = StoryRepository(store: store);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ada'),
        memories: MemoryRepository(),
        stories: stories,
        progress: ProgressStore(),
        store: store,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(SaveProblemNotice.message), findsNothing);

    stories.add(demoStories().first);
    await tester.pumpAndSettle();
    expect(find.text(SaveProblemNotice.message), findsOneWidget);

    // A second failure soon after does not stack another message.
    stories.add(demoStories().last);
    await tester.pump();
    expect(find.text(SaveProblemNotice.message), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
  });

  testWidgets('saves that work show nothing', (tester) async {
    final store = InMemoryStore();
    final stories = StoryRepository(store: store);
    await tester.pumpWidget(
      KinfoldApp(
        profile: Profile(name: 'Ada'),
        memories: MemoryRepository(),
        stories: stories,
        progress: ProgressStore(),
        store: store,
      ),
    );
    stories.add(demoStories().first);
    await tester.pumpAndSettle();
    expect(find.text(SaveProblemNotice.message), findsNothing);
  });
}

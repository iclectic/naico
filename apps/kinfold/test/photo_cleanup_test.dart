import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/photo_store.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/family/add_memory_screen.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Hands out numbered photos and records which ones are deleted.
class _FakePhotos extends PhotoStore {
  var _next = 0;
  final deleted = <String>[];

  @override
  Future<String?> pick(ImageSource source) async => 'photo_${_next++}.jpg';

  @override
  Future<void> delete(String? saved) async {
    if (saved != null) deleted.add(saved);
  }
}

const _memory = FamilyMemory(
  id: 'm1',
  personName: 'Kemi',
  relationship: 'your niece',
  place: 'Abuja',
  year: 2010,
  caption: 'Her first bike.',
  addedBy: 'Tola',
  imagePath: 'photo_kemi.jpg',
);

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  MemoryRepository memories,
) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      memories: memories,
      progress: ProgressStore(),
      stories: StoryRepository(),
      profile: Profile(name: 'Ngozi'),
      child: MaterialApp(home: home),
    ),
  );
}

class _BrokenPhotos extends PhotoStore {
  @override
  Future<String?> pick(ImageSource source) async =>
      throw StateError('PlatformException(photo_access_denied)');
}

void main() {
  testWidgets('removing a memory deletes its photo', (tester) async {
    final photos = _FakePhotos();
    final memories = MemoryRepository(initial: [_memory]);
    await _pump(tester, Scaffold(body: FamilyScreen(photos: photos)), memories);

    await tester.ensureVisible(find.byTooltip('Delete this family photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete this family photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(memories.memories, isEmpty);
    // Kept while Undo is offered, then deleted.
    expect(photos.deleted, isEmpty);
    await tester.pump(FamilyScreen.undoTime);
    await tester.pumpAndSettle();
    expect(photos.deleted, ['photo_kemi.jpg']);
  });

  testWidgets('keeping a memory keeps its photo', (tester) async {
    final photos = _FakePhotos();
    final memories = MemoryRepository(initial: [_memory]);
    await _pump(tester, Scaffold(body: FamilyScreen(photos: photos)), memories);

    await tester.ensureVisible(find.byTooltip('Delete this family photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete this family photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();

    expect(photos.deleted, isEmpty);
  });

  testWidgets('photos picked but never saved are cleaned up', (tester) async {
    final photos = _FakePhotos();
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AddMemoryScreen(photos: photos),
            ),
          ),
          child: const Text('open'),
        ),
      ),
      MemoryRepository(),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take photo'));
    await tester.pumpAndSettle();
    // The first photo was replaced before saving.
    expect(photos.deleted, ['photo_0.jpg']);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(photos.deleted, ['photo_0.jpg', 'photo_1.jpg']);
  });

  testWidgets('a saved memory keeps its photo', (tester) async {
    final photos = _FakePhotos();
    final memories = MemoryRepository();
    await _pump(tester, Scaffold(body: FamilyScreen(photos: photos)), memories);
    await tester.tap(find.text('Add a family photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose photo'));
    await tester.pumpAndSettle();

    // The form's own scrolling, not a text box's.
    final scrollable = find
        .descendant(
          of: find.byType(SingleChildScrollView).last,
          matching: find.byType(Scrollable),
        )
        .first;
    final fields = find.byType(TextFormField);
    const values = ['Kemi', 'your niece', 'Abuja', '2010', 'A bike.', 'Tola'];
    for (var i = 0; i < values.length; i++) {
      await tester.scrollUntilVisible(
        fields.at(i),
        100,
        scrollable: scrollable,
      );
      await tester.enterText(fields.at(i), values[i]);
    }
    // Right to the end, so Save is fully on screen.
    final save = find.text('Save family photo');
    await tester.drag(scrollable, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(memories.memories.single.imagePath, 'photo_0.jpg');
    expect(photos.deleted, isEmpty);
  });

  testWidgets('a failed photo pick shows a friendly message', (tester) async {
    await _pump(
      tester,
      AddMemoryScreen(photos: _BrokenPhotos()),
      MemoryRepository(),
    );
    await tester.tap(find.text('Choose photo'));
    await tester.pump();
    expect(find.textContaining('could not be added'), findsOneWidget);
    expect(find.textContaining('PlatformException'), findsNothing);
  });

  testWidgets('free-text fields are limited in length', (tester) async {
    await _pump(tester, const AddMemoryScreen(), MemoryRepository());
    final person = find.byType(TextFormField).first;
    await tester.enterText(person, 'x' * 500);
    expect(
      tester.widget<TextFormField>(person).controller!.text,
      hasLength(80),
    );
  });
}

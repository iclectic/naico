import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/app_scope.dart';
import 'package:kinfold/data/family_memory.dart';
import 'package:kinfold/data/memory_repository.dart';
import 'package:kinfold/data/profile.dart';
import 'package:kinfold/data/progress_store.dart';
import 'package:kinfold/data/story.dart';
import 'package:kinfold/features/family/family_screen.dart';
import 'package:kinfold/widgets/memory_photo.dart';
import 'package:material_ui/material_ui.dart';

FamilyMemory _with(String relationship, {String name = 'Tom'}) => FamilyMemory(
  id: 'x',
  personName: name,
  relationship: relationship,
  place: '',
  year: 0,
  caption: '',
  addedBy: '',
);

void main() {
  test('a leading possessive reads "your", in lower case', () {
    expect(_with('My grandson').whoLine, 'Tom, your grandson');
    expect(_with('my grandson').whoLine, 'Tom, your grandson');
    expect(_with('MY grandson').whoLine, 'Tom, your grandson');
    expect(_with('Your grandson').whoLine, 'Tom, your grandson');
    expect(_with('your grandson').whoLine, 'Tom, your grandson');
    expect(_with('  My  grandson ').whoLine, 'Tom, your  grandson');
    expect(_with('Our neighbour').whoLine, 'Tom, our neighbour');
    expect(_with('Her husband').whoLine, 'Tom, her husband');
  });

  test('names and other words are left as they are', () {
    expect(_with('Uncle Bob').whoLine, 'Tom, Uncle Bob');
    expect(_with('My Uncle Bob').whoLine, 'Tom, your Uncle Bob');
    expect(_with('Grandson').whoLine, 'Tom, Grandson');
    // Only a whole first word: "Myra" and "Hereford" are names.
    expect(_with('Myra\'s son').whoLine, 'Tom, Myra\'s son');
    expect(_with('Hereford cousin').whoLine, 'Tom, Hereford cousin');
    expect(_with('My').whoLine, 'Tom, My');
    expect(_with('').whoLine, 'Tom');
    // The saved text is not changed.
    expect(_with('My grandson').relationship, 'My grandson');
  });

  test('photo descriptions use the same wording', () {
    expect(
      MemoryPhoto.describe(_with('My grandson')),
      'Photo of Tom, your grandson',
    );
  });

  testWidgets('the Family list shows "Tom, your grandson"', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        memories: MemoryRepository(initial: [_with('My grandson')]),
        progress: ProgressStore(),
        stories: StoryRepository(),
        profile: Profile(name: 'Ada'),
        child: const MaterialApp(home: Scaffold(body: FamilyScreen())),
      ),
    );
    expect(find.text('Tom, your grandson'), findsOneWidget);
    expect(find.text('Tom, My grandson'), findsNothing);
  });
}

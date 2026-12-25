import 'package:flutter_test/flutter_test.dart';
import 'package:kinfold/content/photo_course.dart';
import 'package:material_ui/material_ui.dart';
import 'package:kinfold/data/persistence.dart';
import 'package:kinfold/features/course/photo_course_screen.dart';

import 'app_test.dart' show pumpApp, tapVisible;

void main() {
  test('eight weeks, numbered in order', () {
    expect(photoCourse, hasLength(8));
    for (final (i, week) in photoCourse.indexed) {
      expect(week.number, i + 1);
      expect(week.tryThis, isNotEmpty);
    }
  });

  test('the first week not tried is suggested', () {
    final store = InMemoryStore({PhotoCourseScreen.doneKey: '1,2,4,x,99'});
    expect(PhotoCourseScreen.doneWeeks(store), {1, 2, 4});
    expect(PhotoCourseScreen.suggested(store)!.number, 3);
    expect(
      PhotoCourseScreen.suggested(
        InMemoryStore({PhotoCourseScreen.doneKey: '1,2,3,4,5,6,7,8'}),
      ),
      isNull,
    );
  });

  testWidgets('opens from Exercises and marks a week tried', (tester) async {
    final store = InMemoryStore();
    await pumpApp(tester, store: store);
    await tester.tap(find.text('Exercises'));
    await tester.pumpAndSettle();
    await tapVisible(tester, 'Photography course');
    expect(find.text('Week 1: Notice the light'), findsOneWidget);
    expect(find.text('0 of 8 tried.'), findsOneWidget);
    final tried = find.text('I tried this').first;
    await tester.ensureVisible(tried);
    await tester.pumpAndSettle();
    await tester.tap(tried);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('1 of 8 tried.'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('1 of 8 tried.'), findsOneWidget);
    expect(PhotoCourseScreen.doneWeeks(store), {1});
  });
}

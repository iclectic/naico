import 'package:material_ui/material_ui.dart';

import '../../app_scope.dart';
import '../../content/photo_course.dart';
import '../../data/persistence.dart';
import '../../widgets/heading.dart';

/// The eight-week photography course. Weeks can be done in any order; the
/// first not yet done is suggested.
class PhotoCourseScreen extends StatefulWidget {
  const PhotoCourseScreen({super.key});

  static const doneKey = 'course.photo.done';

  /// The week numbers marked done.
  static Set<int> doneWeeks(KeyValueStore store) {
    final raw = store.read(doneKey);
    if (raw == null || raw.isEmpty) return {};
    return {
      for (final part in raw.split(','))
        if (int.tryParse(part) case final n?)
          if (n >= 1 && n <= photoCourse.length) n,
    };
  }

  /// The first week not yet done, or null when all are done.
  static CourseWeek? suggested(KeyValueStore store) {
    final done = doneWeeks(store);
    for (final week in photoCourse) {
      if (!done.contains(week.number)) return week;
    }
    return null;
  }

  @override
  State<PhotoCourseScreen> createState() => _PhotoCourseScreenState();
}

class _PhotoCourseScreenState extends State<PhotoCourseScreen> {
  void _toggle(KeyValueStore store, int number) {
    final done = PhotoCourseScreen.doneWeeks(store);
    done.contains(number) ? done.remove(number) : done.add(number);
    safeWrite(
      store,
      PhotoCourseScreen.doneKey,
      (done.toList()..sort()).join(','),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = AppScope.of(context).store;
    final done = PhotoCourseScreen.doneWeeks(store);
    final next = PhotoCourseScreen.suggested(store);
    return Scaffold(
      appBar: AppBar(title: const Text('Photography course')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Eight short ideas, one a week, to try with Photo of the day. '
              'Go at your own pace.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Text(
              next == null
                  ? 'You have tried all eight. Come back to any week.'
                  : '${done.length} of ${photoCourse.length} tried.',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            for (final week in photoCourse)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: week == next
                    ? theme.colorScheme.secondaryContainer
                    : null,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Heading(
                        'Week ${week.number}: ${week.title}',

                        style: theme.textTheme.titleLarge,
                      ),
                      if (week == next)
                        Text(
                          'Suggested next',
                          style: theme.textTheme.titleSmall,
                        ),
                      const SizedBox(height: 8),
                      Text(week.idea, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 8),
                      Text(
                        'Try this: ${week.tryThis}',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        minTileHeight: 56,
                        value: done.contains(week.number),
                        onChanged: (_) => _toggle(store, week.number),
                        title: Text('I tried week ${week.number}'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

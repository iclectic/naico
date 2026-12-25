/// Suggested real-world actions for the weekly plan.
///
/// Plain, practical suggestions only. They make no promise about what the
/// actions do for memory or thinking; the research page covers the evidence.
library;

enum HabitCategory {
  move('Move'),
  learn('Learn'),
  connect('Connect'),
  eat('Eat'),
  check('Check');

  const HabitCategory(this.label);
  final String label;
}

class HabitSuggestion {
  const HabitSuggestion({
    required this.id,
    required this.category,
    required this.text,
    this.timesPerWeek = 1,
  });

  /// Stable id, saved with the plan. Never reuse an id for different text.
  final String id;
  final HabitCategory category;
  final String text;

  /// How many times in the week counts as done.
  final int timesPerWeek;
}

const habitSuggestions = [
  HabitSuggestion(
    id: 'move.walk',
    category: HabitCategory.move,
    text: 'Go for a brisk walk of 20 minutes or more',
    timesPerWeek: 3,
  ),
  HabitSuggestion(
    id: 'move.strength',
    category: HabitCategory.move,
    text: 'Do strength exercises, such as standing up from a chair 10 times',
    timesPerWeek: 2,
  ),
  HabitSuggestion(
    id: 'move.active',
    category: HabitCategory.move,
    text: 'Dance, garden or do anything that gets you a little out of breath',
    timesPerWeek: 2,
  ),
  HabitSuggestion(
    id: 'learn.new',
    category: HabitCategory.learn,
    text:
        'Spend 20 minutes learning something new, such as a language, '
        'an instrument or a craft',
    timesPerWeek: 3,
  ),
  HabitSuggestion(
    id: 'learn.read',
    category: HabitCategory.learn,
    text: 'Read a chapter of a book or a long article',
    timesPerWeek: 3,
  ),
  HabitSuggestion(
    id: 'learn.recipe',
    category: HabitCategory.learn,
    text: 'Cook a recipe you have never made before',
  ),
  HabitSuggestion(
    id: 'connect.call',
    category: HabitCategory.connect,
    text: 'Phone or video call a friend or relative',
    timesPerWeek: 2,
  ),
  HabitSuggestion(
    id: 'connect.meet',
    category: HabitCategory.connect,
    text: 'Meet someone in person for a chat',
  ),
  HabitSuggestion(
    id: 'connect.group',
    category: HabitCategory.connect,
    text: 'Go to a group, class or club',
  ),
  HabitSuggestion(
    id: 'eat.veg',
    category: HabitCategory.eat,
    text: 'Have vegetables or fruit with every meal for a day',
    timesPerWeek: 4,
  ),
  HabitSuggestion(
    id: 'eat.fish',
    category: HabitCategory.eat,
    text: 'Have a meal with fish, beans, lentils or nuts',
    timesPerWeek: 2,
  ),
  HabitSuggestion(
    id: 'check.eyes',
    category: HabitCategory.check,
    text: 'Book an eye test if your last one was more than two years ago',
  ),
  HabitSuggestion(
    id: 'check.hearing',
    category: HabitCategory.check,
    text: 'Book a hearing check if conversations have become harder to follow',
  ),
  HabitSuggestion(
    id: 'check.pressure',
    category: HabitCategory.check,
    text: 'Have your blood pressure checked, for example at a pharmacy',
  ),
];

HabitSuggestion? habitById(String id) {
  for (final h in habitSuggestions) {
    if (h.id == id) return h;
  }
  return null;
}

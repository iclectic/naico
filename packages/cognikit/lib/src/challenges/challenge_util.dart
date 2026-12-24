import 'dart:math';

import 'challenge_question.dart';

/// Builds a question from a correct answer and candidate distractors: picks
/// three distinct distractors (different from the answer) and shuffles.
ChallengeQuestion buildQuestion({
  required Random random,
  required String kind,
  required int level,
  required String prompt,
  required String answer,
  required Iterable<String> candidates,
  String? explanation,
  int optionCount = 4,
}) {
  final pool = <String>{...candidates}..remove(answer);
  final distractors = pool.toList()..shuffle(random);
  if (distractors.length < optionCount - 1) {
    throw StateError('Not enough distractors for "$prompt"');
  }
  final options = [answer, ...distractors.take(optionCount - 1)]
    ..shuffle(random);
  return ChallengeQuestion(
    kind: kind,
    level: level,
    prompt: prompt,
    options: options,
    correctIndex: options.indexOf(answer),
    explanation: explanation,
  );
}

/// A random element of [items].
T pick<T>(Random random, List<T> items) => items[random.nextInt(items.length)];

/// A random int from [min] to [max] inclusive.
int between(Random random, int min, int max) =>
    min + random.nextInt(max - min + 1);

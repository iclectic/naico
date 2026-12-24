# cognikit

Short, standard cognitive tasks as Flutter widgets, plus the scoring and
trend maths to make sense of them over time.

| Task | Widget | Measures |
|---|---|---|
| Simple reaction time | `ReactionTimeTask` | Processing speed |
| Stroop colour-word | `StroopTask` | Executive function (inhibition) |
| N-back (default 1-back) | `NBackTask` | Working memory |

Every task returns a `TaskSession` (trials with correctness, reaction time and
condition) that serialises to JSON.

## Use

```dart
StroopTask(
  onComplete: (TaskSession session) {
    final interference = stroopInterferenceMs(session);
    save(session.toJson());
  },
)
```

Compare a person's recent results on an exercise with their own early
ones:

```dart
const analyzer = TrendAnalyzer(baselineSize: 10, recentSize: 5);
final report = analyzer.analyze(scores, higherIsBetter: false);
```

A lower result is not a health signal. Results change with sleep, stress,
screen size and time of day. Do not use `TrendAnalyzer` to raise alerts or
suggest medical causes.

## Design choices

- **Older-adult friendly**: big targets, high contrast, whole-screen tap areas,
  semantic labels for screen readers.
- **Robust scoring**: median reaction time of correct trials; inverse
  efficiency to combine speed and accuracy.
- **Self-referenced progress**: compares a person with their own early
  sessions on the same exercise, never with other people.
- **Testable**: inject a `Random` for reproducible sequences.

## Important

These are practice exercises. They do not measure brain health, are not
diagnostic tools and have not been clinically validated in this form.

## Licence

Not yet chosen. Add a `LICENSE` file (for example MIT or BSD-3-Clause) before
publishing to pub.dev.

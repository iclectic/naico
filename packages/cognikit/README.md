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

Track change against a person's own baseline:

```dart
const analyzer = TrendAnalyzer(baselineSize: 10, recentSize: 5);
final report = analyzer.analyze(scores, higherIsBetter: false);
if (report.status == TrendStatus.declining) { /* gentle nudge */ }
```

## Design choices

- **Older-adult friendly**: big targets, high contrast, whole-screen tap areas,
  semantic labels for screen readers.
- **Robust scoring**: median reaction time of correct trials; inverse
  efficiency to combine speed and accuracy.
- **Self-referenced trends**: compares a person with their own early sessions,
  not population norms.
- **Testable**: inject a `Random` for reproducible sequences.

## Important

These tasks are for wellbeing and research. They are **not** diagnostic tools
and have not been clinically validated in this form.

## Licence

Not yet chosen. Add a `LICENSE` file (for example MIT or BSD-3-Clause) before
publishing to pub.dev.

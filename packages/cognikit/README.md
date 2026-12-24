# cognikit

Short, standard cognitive tasks as Flutter widgets, plus the scoring and
trend maths to make sense of them over time.

| Task | Widget | Measures |
|---|---|---|
| Simple reaction time | `ReactionTimeTask` | Processing speed |
| Stroop colour-word | `StroopTask` | Executive function (inhibition) |
| N-back (default 1-back) | `NBackTask` | Working memory |
| Quick look (speed and attention) | `SpeedTask` | Processing speed |
| Everyday maths | `EverydayMathsChallenge` | Working memory |
| Patterns | `PatternsChallenge` | Executive function |
| Words | `WordsChallenge` | Executive function |
| Switching | `SwitchingChallenge` | Executive function (switching) |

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

## Speed exercise

`SpeedTask` is practice for attention and speed. A picture appears briefly in
the middle of the screen, then a mask covers it. The person then says, with
no time limit, which picture they saw. From stage 2 a dot also appears at one
of eight places around a ring, and they say where it was.

- **Adaptive**: a 3-down 1-up staircase (`SpeedStaircase`) shortens the
  display time after three right answers in a row and lengthens it after one
  wrong answer, so about four answers in five are right.
- **Four stages**: picture only; picture and dot; look-alike pictures; and
  look-alike pictures with extra shapes around the ring. Rules and defaults
  are in `SpeedConfig`.
- **Frame-accurate**: display time is counted in screen frames. If a frame
  arrives late while the picture is showing, the trial is shown again and
  not scored.
- **Carries on**: save the `SpeedStaircaseState` from `onStaircaseChanged`
  and pass `state.forNextSession()` as `initialState` next time.
- **Calmer option**: `reduceMotion: true` uses softer colours and a plain grey
  card instead of the patterned mask.

```dart
SpeedTask(
  initialState: saved?.forNextSession(),
  onStaircaseChanged: (state) => save(state.toJson()),
  onComplete: (TaskSession session) => store(session.toJson()),
)
```

Display times depend on the screen's refresh rate, so results from different
devices are not directly comparable.

## Rotating challenge

Four short practice exercises, each about two to three minutes. Like the
other tasks, each one returns a `TaskSession`.

| Challenge | Widget | Task id |
|---|---|---|
| Everyday maths: change, shopping totals, splitting a bill, journey times | `EverydayMathsChallenge` | `challenge_maths` |
| Patterns: what comes next in numbers or pictures | `PatternsChallenge` | `challenge_patterns` |
| Words: odd one out, or the word that fits two clues | `WordsChallenge` | `challenge_words` |
| Switching: odd or even in the top box, lower or higher than 5 in the bottom box | `SwitchingChallenge` | `challenge_switching` |

- **Untimed choices**: maths, patterns and words have four options and no
  time limit. Feedback is calm: "Right." or "Not this time. It was …".
  The time to answer is recorded for information only.
- **Adaptive**: two right answers in a row move up a level (of three); a
  wrong answer moves down one (`ChallengeDifficulty`). Save the level from
  `onLevelChanged` and pass it as `initialLevel` next time.
- **Testable generators**: `EverydayMathsGenerator`, `PatternsGenerator` and
  `WordsGenerator` are plain Dart and take a `Random`. The word list
  (`WordList`) is built in, in British English.
- **Switching**: each trial is `switch`, `repeat` or `start` (the first
  number, or the first after a pause). `switchCostMs(session)` is the median
  reaction time of correct switch trials minus that of correct repeat trials.
- **Daily rotation**: `ChallengeRotation.forDate(date)` picks the day's
  challenge from the calendar date alone. The four take turns, so any four
  days in a row, and every week, include all of them.

```dart
final kind = ChallengeRotation.forDate(DateTime.now());
final Widget challenge = switch (kind) {
  ChallengeKind.maths => EverydayMathsChallenge(
    initialLevel: savedLevel,
    onLevelChanged: saveLevel,
    onComplete: store,
  ),
  ChallengeKind.patterns => PatternsChallenge(onComplete: store),
  ChallengeKind.words => WordsChallenge(onComplete: store),
  ChallengeKind.switching => SwitchingChallenge(onComplete: store),
};
```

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

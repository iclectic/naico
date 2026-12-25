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
  wrong answer, so about four answers in five are right. The stage only
  moves on after a right answer.
- **Four stages**: picture only; picture and dot; look-alike pictures; and
  look-alike pictures with extra shapes around the ring. Rules and defaults
  are in `SpeedConfig`.
- **Milliseconds, shown as whole frames**: difficulty is kept in
  milliseconds, so a level means the same on 60 Hz and 120 Hz screens. While
  the person looks at the focus cross, the time between frames is measured
  (phones often run slower or faster than their reported refresh rate), and
  each display time becomes the nearest whole number of those frames, at
  least one.
- **Frame-counted, with honest limits**: the picture is counted on and off
  by frames. If a frame arrives late while it is showing, or the platform
  reports that a picture frame finished drawing late (`FrameTiming`), the
  trial is shown again and not scored. Frame timings arrive in batches, so
  a late report that comes after the answer is not caught. Nothing in the
  app can see when light actually leaves the screen, so treat display times
  as close estimates, not exact values; check them on real devices.
- **Ends early honestly**: if presentations keep being repeated and nothing
  could be scored, `onEndedEarly` is called instead of `onComplete`, so an
  empty session is never saved.
- **Carries on**: save the `SpeedStaircaseState` from `onStaircaseChanged`
  and pass `state.forNextSession()` as `initialState` next time. States
  saved by older versions, in 60 Hz frames, still load.
- **Calmer option, no flash**: with `reduceMotion: true` the field keeps one
  calm colour throughout; the picture fades in over its first frames and
  fades out under a plain card instead of the patterned mask, so nothing
  changes the brightness of the whole field at once. The fades make the
  display time a little less exact. The intro suggests this setting, or
  skipping the exercise, to anyone bothered by flashing images.

```dart
SpeedTask(
  initialState: saved?.forNextSession(),
  onStaircaseChanged: (state) => save(state.toJson()),
  onComplete: (TaskSession session) => store(session.toJson()),
  onEndedEarly: showTryAgainLater,
)
```

Each trial records the intended display time (`displayMs`), the frames
used, the measured frame interval and the measured duration. Screens,
devices and lighting still differ, so results from different devices are
not directly comparable.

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

## Spaced recall

`ReviewSchedule` decides when a recall card comes back. It holds no
widgets: the app shows the card, asks the person to try first, then
records how it went.

- **Intervals:** after the first try a card comes back in 1 day, then 3,
  7, 14, 30 and then every 60 days (`intervalDays`).
- **Ratings:** **Got it** moves a card one step on; **Partly** repeats the
  same interval; **Not this time** starts again at 1 day. Nothing is
  timed.
- **Daily limits:** at most 5 new cards (`newCardsPerDay`) and 20 due
  reviews (`reviewsPerDay`) a day, counting what was already done that
  day, so a long break never ends in a pile of cards.
- **Days, not hours:** due dates are local calendar days, so a card due
  "tomorrow" is due from midnight.

```dart
const schedule = ReviewSchedule();
final now = DateTime.now();
final cards = [CardState.fresh('photo:1:who'), CardState.fresh('story:7:what')];

// Due reviews first, then new cards, within the daily limits.
final today = schedule.pickToday(cards, now);

// After the person rates a card:
final updated = schedule.rate(today.first, RecallRating.gotIt, now);
```

Save `CardState` with `toJson` / `fromJson`. Ids are the app's own; the
schedule never looks inside them.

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

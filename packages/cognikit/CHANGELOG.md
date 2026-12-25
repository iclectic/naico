## Unreleased

* `FitOrScroll` and `ShrinkableHeight`: a task keeps its usual layout when
  it fits and scrolls rather than cutting off when it does not, for
  example at 200% text on a small phone. Used by Colour Words, Quick Look
  and Switching; the task summary scrolls too and is a heading.
* Quick Look with reduce motion rebuilds only when a fade changes (10
  builds per presentation instead of 55).
* A saved session with an impossible reaction time (such as infinity)
  is kept, without that time, instead of failing to load.
* Quick Reactions' circle is a button for screen readers; Remember the
  Letter's buttons change label colour with their fill, with no
  low-contrast moment.
* `SpeedTask` (Quick Look): a picture shown for a few frames, then hidden,
  with an adaptive staircase (`SpeedStaircase`, `SpeedConfig`) that counts
  frames and keeps the level in milliseconds. Optional `introNote`.
* Rotating challenges: everyday maths, patterns, words and switching, with
  generators, `ChallengeRotation.forDate`, `ChallengeDifficulty` levels and
  switch-cost scoring.
* `ReviewSchedule` and `CardState`: spaced recall with intervals of 1, 3,
  7, 14, 30 and 60 days, daily limits for new cards and reviews, and
  calendar-day arithmetic.
* `TrialInterruption`: timed tasks pause when the app leaves the
  foreground, and the switching challenge also when it is briefly inactive.
  `holdTrials` and `releaseTrials` pause them while the app asks a
  question over the task, such as "Stop this exercise?".
* `plainSeconds`: durations in plain words ("about 1.5 seconds") for
  results people read; stored data stays in milliseconds.
* Quick Reactions says "Too soon. Wait for the circle." after an early
  tap, and Remember the Letter counts down the letters left.
* Screen readers: `screenReaderOn`, double response windows and longer
  feedback when one is on, with trials marked by `screenReaderTrialKey`.
* Accessibility: Stroop inks at 7:1, large-text layouts up to 200%,
  `reduceMotion`, screen-reader headings and live regions, and shape
  colours for dark backgrounds (`ShapeFigureIcon.coloursFor`).
* `Trial.data` for task-specific details.
* Documentation for every public member, checked by the
  `public_member_api_docs` lint.

## 0.1.0

* First version: reaction time, Stroop and n-back tasks, scoring helpers and
  `TrendAnalyzer`.

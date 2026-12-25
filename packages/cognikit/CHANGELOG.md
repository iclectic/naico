## Unreleased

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
* Accessibility: Stroop inks at 7:1, large-text layouts up to 200%,
  `reduceMotion`, screen-reader headings and live regions, and shape
  colours for dark backgrounds (`ShapeFigureIcon.coloursFor`).
* `Trial.data` for task-specific details.
* Documentation for every public member outside the widgets.

## 0.1.0

* First version: reaction time, Stroop and n-back tasks, scoring helpers and
  `TrendAnalyzer`.

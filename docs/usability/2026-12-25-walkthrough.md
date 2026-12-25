# Usability walkthrough: 25 December 2026

**What this was.** A structured walkthrough of the real web build on a
phone-sized screen. The reviewer acted as a first-time user aged about 70
who is not confident with phones, and looked for unclear wording, dead
ends, missing feedback and layout problems at large text sizes.

**What it was not.** It was carried out by an AI agent, not by older
people. It is a cheap first pass that catches obvious problems before real
testing; it does not replace testing with five to eight people aged 55–80,
including screen-reader users (see the [roadmap](../../ROADMAP.md)).

## What was found, and what changed

| # | Finding | Change |
|---|---|---|
| 1 | Results in milliseconds ("1506 ms"); charts unexplained | Plain seconds ("about 1.5 seconds"); one line under each chart: "Your first go is on the left and your latest on the right. Higher on the line means quicker." |
| 2 | "This week: 1 of 3" meant days on Today and habits on My week | "Days practised this week" and "Habits done this week" |
| 3 | Today looked the same after finishing a session | A tick and "Today's session is done. Well done." |
| 4 | Set-up steps could open scrolled half way down at 200% text | Each step opens at its top |
| 5 | Error messages stayed after typing | They clear as soon as something is typed |
| 6 | All four story boxes were required, without warning | Only the title and what happened are needed; the form says so |
| 7 | In delete dialogs the dangerous button was the prominent one | "Keep" is the filled button, delete is outlined in red; "Everything has been deleted." afterwards |
| 8 | Story Recall asked for a story on the day one was told | "You told a story today. Come back tomorrow…"; story cards also wait a day |
| 9 | Recall cards could open on a blank "Nothing to review" | Explains where cards come from and when they return |
| 10 | "Got it" could mean "OK, understood" | "I remembered", "I partly remembered", "I did not remember" |
| 11 | "Rest this photo" was unexplained jargon | "Stop asking about this photo", with where to undo it |
| 12 | One feature, several names ("Family", "Add a memory") | "Family photos and stories" and "Add a family photo" everywhere; challenges named as Today's challenge in Progress |
| 13 | Your plan's name needed its own Save; back left an exercise at once | The name saves itself; "Stop this exercise?" with "Keep going" first |
| 14 | No feedback on early taps; a letter count that never moved; "Copied." | "Too soon. Wait for the circle."; "12 letters to go"; "Copied. Open an email or a document, then choose Paste." |
| 15 | 17 habits with the count out of sight; Your data only at the bottom of Today | The count and Save stay in view; Your data is also in Settings |
| — | At 200% text, buttons and the top bar cut words off | Buttons keep wrapped words clear of their corners; the top bar grows with the text; every tab is checked on a 320 × 568 phone at 200% |

Kept, because it worked well: calm set-up with "Step 2 of 6", stopping
between exercises with "What you have done is saved", gentle wrong-answer
feedback ("Not this time. It was £19.00."), "I did this" with Undo, plain
intro screens, and honest wording with no health claims.

## Still open

- Whether set-up should ask about the time of day before reminders exist
  ([decision note](../decisions/reminders.md)).
- The iOS swipe-back gesture is off on exercise pages, so leaving part-way
  can be confirmed; the back arrow still works.
- Everything above needs confirming with real people.

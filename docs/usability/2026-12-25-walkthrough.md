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

## Second walkthrough

A shorter second pass checked the fixes and the areas the first pass
covered lightly. It was cut short, so the results screens, Memory Lane,
Story Recall, the challenges and Your data were not rechecked.

Confirmed working: weekly counts, the "done" state, set-up steps opening
at the top, errors clearing in the new forms, safe delete dialogs,
consistent names, the stop question, recall cards' empty page, the My
week count, and buttons and the top bar at 200% text.

| Finding | Change |
|---|---|
| Stopping one exercise ended the whole session, with no message | In a session, Stop goes on to the next exercise: "Today's challenge stopped. Next: Quick Look." |
| The set-up name error stayed after typing | It clears at once |
| "This cannot be undone." under Stop asking about this word was alarming | "Kinfold will not show this word again." |
| The note error was cut off ("Please write a few wo…") | It wraps |
| Quick Look's intro said "skip this exercise", with no Skip button | "…or use the back arrow to leave this exercise." |
| Your plan saved silently | "Changes are saved as you go." at the top |
| Removing a family photo mentioned only Memory Lane | "…will be removed from Kinfold, with its recall cards." |
| "Read the stories you have told" did not say they can be changed | "Read, change or delete the stories you have told." |
| Icons and the back arrow stayed small at 200% text | Icons grow with the text, more gently (36 instead of 24 at 200%) |
| A moon icon on Stop asking read as a sleep setting | A bell-off icon |
| "Remove photo" for family photos, "Delete" elsewhere | "Delete photo" everywhere |
| A greyed-out "Choose at least 3" button looked usable | "Save my week" is always tappable and says "Please choose at least 3 things first." |

Changed afterwards (third pass, same day):

| Finding | Change |
|---|---|
| A new word was asked before it was taught | The first time a word appears, its card shows the word, its meaning and an example with one "Got it" button; its meaning is asked on later days. The review schedule is unchanged, and reading a word is not scored |
| Adding a family photo needed six boxes | Only "Who is in the photo?" is needed; the others say "(optional)", and the form says so at the top. "Your name" is now "Who is adding this photo?", filled in with the name from set-up. The Family list, Memory Lane, recall cards and photo descriptions show only what was given, and Memory Lane never asks about a place or year left blank |
| "Tom, My grandson" | Reads "Tom, your grandson"; names such as "Uncle Bob" are left as typed |
| No Undo after deleting a family photo | "Family photo deleted." with Undo for 10 seconds, which puts back the photo and its recall cards exactly; the photo file is only removed once Undo has gone |
| A day counted as practised from recall cards alone, while Today's session card still offered a session as if nothing had been done | The day still counts; the card now says "You have practised today, so today counts towards this week. A session is here if you would like to do more…" |

Not yet changed (need a product decision or more time):

- In dark mode the Delete button's outline is a light pink rather than
  red (it meets contrast rules, but reads less clearly as a warning).
- A "Take a photo for this" button in the photography course.

## Still open

- Whether set-up should ask about the time of day before reminders exist
  ([decision note](../decisions/reminders.md)).
- The iOS swipe-back gesture is off on exercise pages, so leaving part-way
  can be confirmed; the back arrow still works.
- Everything above needs confirming with real people.

## Third walkthrough

A third pass on the real release web build (`tool/build_web.sh`, served
locally and driven in Chromium), again acting as a first-time user aged
about 70. Phone size 390 × 844, then 200% text (on 390 × 844 and on a
small 320 × 568 phone), then dark mode at 200%. It covered set-up, Today,
a short session with an exercise stopped part-way, recall cards with a
new word, adding a family photo with only a name, deleting it and Undo,
My week, Progress, Settings, Your plan and Your data. Screenshots were
taken at each step and looked at. Before it, the screens added by the
product work (the "A new word" card, "Family photo deleted." with Undo,
the lighter Add a family photo form and Today's "You have practised
today" card) were added to the automated checks: Flutter's guidelines in
light and dark, a small phone at 200% text, and what a screen reader
hears.

Confirmed working: set-up, the new-word card ("A new word", its meaning
and example, one "Got it"), "Family photo deleted." with Undo putting the
photo back, Today's session card, the stop question, My week's count,
Progress's empty state, Your data, and the dark theme's red delete
button.

| # | Finding | Change |
|---|---|---|
| 1 | At 200% text on a small phone, Save on Add a family photo saved a photo **with no name**: the form was a lazy list, which drops boxes scrolled far out of view, and a form only checks the boxes that are built | The form is a Column, so every box is checked; a failed Save scrolls to the box that needs filling in. Tell today's story was changed the same way |
| 2 | At 200% text on a small phone, every dialog ran off the bottom of the screen (by up to 350 px), hiding its buttons | Dialogs scroll, with their buttons in the scrolling part, and have narrower side margins; every dialog is checked at 200% on a 320 × 568 phone |
| 3 | Questions inside text boxes were cut off: "How are they related? (opti…" at 100% on a 390-wide phone, and every question at 200% ("Who is in the …", "What year? (…") | Questions sit above their boxes, where they wrap, on every form (Add a family photo, Tell today's story, Photo of the day, Welcome, Your plan); screen readers hear the question and the box as one. Examples read "For example: Amara", so an empty box does not look filled in |
| 4 | At 200% text on a small phone, the tab bar's words broke mid-word ("Exercis-es", "Progre-ss") and were cut off at the bottom; the icons were pushed above the bar | Tab words grow only while the longest still fits across a tab (never below 18 pt), the bar grows to the height its words take, and its icons grow gently (30 at 150% and above) |
| 5 | The tab bar's icons and the icons given their own size (ticks beside answers, "Played today", Today's rows) stayed the same size at 200% text | They grow in step with other icons (a 28 becomes 42 at 200%) |
| 6 | A tooltip repeating the tab's word covered the page after a mouse click | Tabs have no tooltip; their words are always shown |
| 7 | "Add a family photo" was a floating button, which at 200% text was wider than a small phone, started off the left edge and covered the list | A full-width button at the top of Family photos and stories, whose words wrap |
| 8 | Snack bars still grew and faded with Reduce motion on | They appear and go at once (Kinfold's switch or the phone's) |
| 9 | After stopping an exercise: "Your answers so far won't be kept", then a tick and "What you have done is saved" | A pause icon and "Exercises you finished are saved." |
| 10 | Today then offered "Carry on: 1 of 3 done", though nothing was finished | "Carry on with Recall cards (2 of 3)" |
| 11 | After Undo, the photo came back with no word, so a screen reader user could not tell it had worked | "Family photo put back." |
| 12 | "Kind of moment" choices read "home", "beach", "party" | "Home", "Beach", "Party" |

Not changed (larger, or need a product decision):

- **Reading a new word does not count.** After the only recall card of
  the day was a new word, Today still said "Days practised this week: 0
  of 3" and Progress listed Recall cards under "Not tried yet". This
  follows the rule that reading a meaning is not scored, but a
  first-time user may feel their effort was not seen. Suggestion: count
  a word read as a practised day (not as a score), or say on the "Done"
  page that new words are counted once they are asked about.
- **"A new word" comes after the word.** The heading sits below the
  word's own box, so someone moving by headings with a screen reader
  lands past the word. Suggestion: put the heading first on new-word
  cards (and consider it for the other recall cards, which share the
  layout).
- **Your plan says "Your name", then "Your first name".** Suggestion:
  drop the section heading or reword the question.
- **Set-up keeps nothing until it is finished.** Closing the browser at
  step 4 starts set-up again from the name. Probably acceptable for
  three minutes of set-up; worth checking with real people.
- **At 200% text on a small phone, pages are long.** The Family page's
  opening sentence alone is about half a screen high, and Today's session
  card needs scrolling. Nothing is cut off, but a shorter opening line
  on Family photos and stories would help.

Notes: typing straight after tapping a box in the automated browser
occasionally lost the first letter; with a short pause it never did,
so this was put down to the automation rather than the app. As before,
this pass was carried out by an AI agent, and everything above still
needs confirming with real people, including screen-reader users.

# Session lengths

**Question:** do the session buttons tell the truth about time?

**Today:** "Short session (about 12 minutes)" runs Quick Look, recall
cards and today's challenge. "Standard session (about 30 minutes)" adds
Quick Look again and Colour Words (Memory Lane was taken out of sessions;
see [quizzes-and-cards.md](quizzes-and-cards.md)). With a screen reader
on, both sessions are recall cards and today's challenge, so only the
short one is offered. A review estimated, without
a phone, about 5 to 9 minutes and 10 to 15 minutes. Recall cards vary most:
from none to twenty a day.

**Options**

1. **Relabel** to what people actually take, once timed.
2. **Add exercises** to the standard session (Story Recall, Remember the
   Letter) to reach the brief's 30 minutes.
3. **Time-based sessions** that stop offering exercises once the time is
   up.

**Recommendation:** time five people on real phones first. If the short
session is under 10 minutes, relabel it; make the standard session longer
with option 2.

**Needs:** testing with people, then a small change in
`apps/kinfold/lib/features/session/session_plan.dart`.

# Daily reminders

**Question:** should Kinfold send a reminder, and how?

**The brief:** at most one reminder a day; if three in a row are ignored,
suggest a quieter schedule.

**Today:** no reminders. Set-up asks which days and time of day suit, and
says plainly that there are no reminders yet.

**Options**

1. **No reminders.** Simplest; relies on habit.
2. **One local notification on chosen days, off by default.** Scheduled on
   the phone, nothing sent from a server. Needs a notifications package
   (a new dependency) and a permission prompt on iOS and Android 13+.
   Wording must follow the claims rules and never use loss or guilt
   ("You missed…"). After three ignored in a row, Today offers fewer days.
3. **Calendar entry.** Offer to add a repeating event to the person's own
   calendar. No notification permission, but needs a calendar package.

**Recommendation:** option 2, off by default, turned on from Settings →
Your plan, using the days and time already chosen. Suggested wording:
"Kinfold: a good day for a short session, if it suits you."

**Needs:** approval for the dependency and the wording.

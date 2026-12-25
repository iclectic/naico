# When photo-of-the-day cards come up

**Decided (25 December 2026):** option 2. Each day, one of the five
new-card places goes to the oldest photo of the day not yet asked about,
unless one has already been seen for the first time that day; the other
places follow the usual order. Changed in
`apps/kinfold/lib/data/recall_store.dart` (`RecallStore.today`), with a
test in `apps/kinfold/test/recall_cards_test.dart`.

**Question:** should a photo of the day jump ahead of other new recall
cards?

**Today:** a photo of the day becomes a recall card three days after it
was taken. New cards are shown at most five a day, in the order they were
added, and family photos and stories added earlier come first. A review
simulated 20 family photos and 5 stories at the start: the first photo of
the day came up on day 9, not day 3. The photo-of-the-day screen says
"In a few days, Kinfold will ask what you photographed."

**Options**

1. **Photos of the day first** among new cards, as they are time-bound.
2. **Keep one of the five daily new-card places** for a photo of the day.
3. **Leave the order**, and change the wording to "Later, Kinfold will
   ask…".

**Recommendation:** option 2. Photos of the day arrive close to the
promise, and family photos still come every day.

**Needs:** a decision; a small change in
`apps/kinfold/lib/data/recall_store.dart` with a test.

# 🗺️ Kinfold Roadmap

> **In one sentence:** Kinfold helps adults aged 40 and over practise
> attention, speed and memory, and build everyday habits that support brain
> health.

This plan follows the product brief. It is written so that anyone can follow
it, technical or not.

**What Kinfold will never do:** diagnose, screen for, predict or treat any
condition, give a "brain age" or risk score, or compare people with others.
Research links these habits with better thinking skills in later life. No
app can promise to prevent dementia.

---

## 📍 Where we are

| Phase | Status |
|---|---|
| Prototype (before the brief) | ✅ Done: exercises, photo questions, stories, saved data |
| **0. Review against the brief** | ✅ Done |
| **1. Foundations** | 🚧 Mostly done: claims check, evidence and concerns pages, weekly goal, new tabs, large text and reduce motion, set-up. Encrypted storage waits for a decision |
| **2. Speed exercise** | 🚧 Built (Quick Look). Needs checking on real phones |
| **3. Recall** | 🚧 Recall cards with spaced reviews, Stop asking about this photo, Photo of the day and Learn a new word. Licensed picture sets wait for a decision |
| **4. Session and week** | 🚧 Short and standard sessions, rotating challenges, weekly habits plan, optional reminder. The reminder needs checking on real phones |
| 5. Depth | 🚧 Copy, correct and delete your data; photography course; versioned saved data. Boosters planned |
| 6. Release preparation | ⏳ Planned |

> This work is on draft pull requests and has not been merged into `main`
> yet.

**Key:** ✅ done · 🚧 in progress · ⏳ planned

```mermaid
flowchart LR
    P0["0 · Review ✅"] --> P1["1 · Foundations 🚧"]
    P1 --> P2["2 · Speed exercise 🚧"]
    P2 --> P3["3 · Recall 🚧"]
    P3 --> P4["4 · Session & week 🚧"]
    P4 --> P5["5 · Depth 🚧"]
    P5 --> P6["6 · Release prep"]
```

---

## The three parts of Kinfold

| Part | What it means | Why |
|---|---|---|
| 🎯 **Train** | Short exercises that adapt to you, led by visual speed and divided attention | The main exercise follows the general approach of speed training studied in research |
| 🖼️ **Remember** | Try to recall your own photos, names and moments *before* the answer is shown | Actively recalling helps people remember better than looking again |
| 🌿 **Live** | A small weekly plan: move more, see people, learn something new, eat well, keep up with health checks | The strongest guidance supports programmes that combine several habits |

The app succeeds when people do more in real life, not when they spend more
time in the app.

---

## ✅ Phase 0: Review

- Compared the existing prototype with the brief and listed every conflict
- Removed decline alerts, health hints in results, and the daily streak

## 🚧 Phase 1: Foundations

**Goal:** a safe, accessible base that every later feature builds on.

- [x] `claims.md`: every sensitive sentence, where it appears and its source
- [x] Automated claims check that fails the build on restricted wording
- [x] "What the research says" page (approved evidence only, with limits)
- [x] "Worried about your memory?" page, always available, never triggered
      by scores
- [x] Weekly goal instead of a daily streak; "Welcome back" after a gap
- [x] Progress per exercise only, with calm wording when results dip
- [x] Main tabs: **Today, Exercises, My week, Progress** (family photos move under Exercises)
- [x] Design system: body text at least 18 pt, contrast at least 7:1,
      48 × 48 dp touch targets, labels beside icons
- [x] Accessibility settings: text size up to 200%, reduced motion
      (no exercise makes sounds yet, so there is no sound setting)
- [ ] Encrypted local storage with versioned data and migrations
      (versioned data and migrations done; encryption waits for a
      [decision](docs/decisions/encrypted-storage.md))
- [x] Onboarding in under three minutes: welcome, text size, goals, days and
      time, reading glasses (optional), a two-minute practice

**Milestone 🎯** Someone aged 70 can finish onboarding without help.

## 🚧 Phase 2: Speed exercise

**Goal:** an original speed and divided-attention exercise with
trustworthy timing.

- [x] One trial: focus point, then a central picture (and later an outer
      target) shown briefly, then a mask, then two untimed questions
- [x] Four stages, from one picture to similar pictures with distractors
- [x] Adaptive difficulty: faster after three correct in a row, slower after
      a mistake, settling at about 79% correct. All numbers in a config file
- [x] Timing tied to screen frames; trials with dropped frames are repeated
- [x] Photosensitivity notice and a no-flash alternative
- [x] Hidden developer screen showing display time, frames and stage
- [x] Tests: a simulated player settles near their ability, at 75–83%
      accuracy

**Milestone 🎯** Timing proven on a real phone and tablet, not just a
simulator.

> **Needs a person to check:** a patent and trademark search before release.

## 🚧 Phase 3: Recall

**Goal:** every recall card asks for an attempt before the answer appears.

- [ ] Card types: people (face, then name and a fact), moments (your
      photos), and new learning (licensed faces, plants, birds, landmarks or
      words)
      (people, moments and words done; picture sets need a licence)
- [x] Flow: try to recall, tap **Show me**, then **I remembered**, **I
      partly remembered** or **I did not remember**
- [x] Review after 1, 3, 7, 14, 30, then 60 days; up to five new cards a day
- [x] Optional Photo of the day, asked about a few days later
- [x] **Stop asking about this photo** on every card, removing it at once
- [x] Photos stay on the device; no face analysis, no uploads

Recall cards are built from your family photos and stories. Memory Lane and
Story Recall stay as quizzes in Exercises, but sessions use recall cards
([decision](docs/decisions/quizzes-and-cards.md)).

## 🚧 Phase 4: Session and week

- [x] Standard session (about 30 minutes, 3 days a week) and short session
      (about 12 minutes); switch at any time; pause and resume
- [x] Rotating challenge: everyday maths, reasoning, words, switching
- [x] Weekly plan of three to five real-world actions: Move, Learn, Connect,
      Eat, Check
- [x] At most one reminder a day; suggest a quieter schedule after three
      are ignored. Off by default; turned on in Settings → Your plan, using
      the days and time of day already chosen. A local notification, never
      sent over the internet. After three reminders in a row on days with
      no exercise, Today offers one fewer day in one tap, then does not ask
      again for four weeks. Not in the web version. Still to do: check on
      real Android and iOS phones
      ([decision](docs/decisions/reminders.md))
- [x] Progress for habits shown at least as prominently as exercise results

## ⏳ Phase 5: Depth

- [x] Eight-week beginner photography course linked to Photo of the day
- [ ] Booster schedule after the foundation programme
- [x] Export (share a zip with the photos, or copy as text) and **Delete everything**

## ⏳ Phase 6: Release preparation

- [ ] Full accessibility pass
      (automated checks done: 7:1 contrast in light and dark, 18 pt text, 48 dp
      targets, 200% text on a 320 x 568 phone (every timed exercise run to the
      end), icons that grow with the text, headings, photo labels, live regions
      and dialog reading order for screen readers, Reduce motion; Flutter's
      contrast, Android and iOS tap target and labelled target guidelines on
      every main screen, Settings page, exercise (intro, part-way and leaving)
      and dialog, in light and dark; still to do: testing with TalkBack and
      VoiceOver users, and with Switch Access or a keyboard)
- [x] Store listing that follows the claims rules (draft in
      [docs/release/store-listing.md](docs/release/store-listing.md), checked automatically)
- [ ] UK GDPR checklist, privacy policy, app store data declarations
      (drafts in docs/release/, waiting for review by a person with legal knowledge)
      (checklist drafted in [docs/release/privacy-checklist.md](docs/release/privacy-checklist.md);
      needs legal review)
      (for professional review)
- [ ] Testing with at least five people aged 55 and over, including one who
      rarely uses apps

**Later, only if requested:** buddy feature, step import from wearables,
more languages, a formal university study.

---

## ❓ Decisions still needed

| Decision | Why it matters |
|---|---|
| App name (currently Kinfold) | "Kin" suggests family, while the brief is broader |
| Free, one-off payment or subscription | Affects in-app purchases and store setup |
| Which devices to target | Web cannot guarantee exact frame timing for the speed exercise |
| Encrypted storage library | A larger dependency, which needs approval |
| Source of the licensed new-learning images | Licensing must be clear before release |
| Human review of `claims.md` and the memory concerns page | Needed before release |
| Reminders, data export format, session lengths, boosters, app icon | Written up with options in [docs/decisions](docs/decisions/README.md) |

**Decided on 25 December 2026** (delegated to engineering, recommendation
adopted; see [docs/decisions](docs/decisions/README.md#decided)): visual
exercises are hidden while a screen reader is on; one new recall card a
day is kept for a photo of the day; Memory Lane and Story Recall stay in
Exercises but not in sessions; set-up asks about reading glasses but no
longer about hearing aids; phone backups stay allowed.

---

## ⚠️ Risks

| Risk | How we handle it |
|---|---|
| Wording that implies a health benefit | `claims.md`, an automated check, and human review |
| Worrying people when results dip | No alerts, no medical reasons, the same calm sentence every time |
| Speed exercise timing is inaccurate on some phones | Frame-based timing, dropped-frame detection, real-device testing |
| Personal photos cause distress | **Stop asking about this photo**, no cheerful effects, no automatic captions |
| People stop using it | Weekly goals, short sessions, habits that matter in real life |
| Privacy | Offline first, data on the device, no trackers, export and delete |

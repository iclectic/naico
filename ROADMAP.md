# 🗺️ Kinfold Roadmap

> **In one sentence:** Kinfold grows from a working prototype into a trusted,
> family-centred brain-health app. It is tested with real families,
> backed by research partners, and its core tools are shared openly so
> others can build on them.

This document explains **what we are building, in what order, and why**.
It is written for everyone: family members, carers, researchers,
developers and funders. No technical knowledge is needed to follow it.

---

## 📍 Where we are now

| | Status |
|---|---|
| ✅ **Phase 0: Foundations** | Done. The app works on phones, tablets and the web. |
| 🔜 **Phase 1: Ready for everyday use** | Next. |
| ⏳ Phases 2 to 6 | Planned below. |

**Key:** ✅ done · 🚧 in progress · 🔜 next · ⏳ planned

---

## 📅 The plan at a glance

```mermaid
gantt
    title Kinfold timeline
    dateFormat  YYYY-MM
    axisFormat  %b %Y
    section Build
    Phase 0 Foundations            :done,    p0, 2026-12, 30d
    Phase 1 Everyday use           :active,  p1, 2027-01, 60d
    Phase 2 Family together        :         p2, after p1, 60d
    Phase 3 Trustworthy tracking   :         p3, after p2, 90d
    Phase 5 Launch                 :         p5, after p3, 90d
    section Share
    Phase 4 Open source (ongoing)  :         p4, 2027-02, 300d
    section Prove
    Phase 6 Research & growth      :         p6, after p5, 180d
```

<details>
<summary>🧭 <b>Why this order?</b> (click to open)</summary>

1. **First make it pleasant to use every day** (Phase 1). Nothing else
   matters if people don't come back.
2. **Then bring the family in** (Phase 2). Social connection is both the
   heart of the idea and one of the strongest motivators.
3. **Then make the tracking trustworthy** (Phase 3). This needs months of
   real use and a research partner, so it starts once people are using it.
4. **Share the building blocks openly all along** (Phase 4). This builds a
   community and public credibility early.
5. **Launch publicly** (Phase 5) only once families and researchers have
   tested it.
6. **Publish results and grow sustainably** (Phase 6).

</details>

---

## ✅ Phase 0: Foundations (done)

**Goal:** prove the idea works as real software.

| Feature | What it means for a user |
|---|---|
| ✅ Memory Lane | Questions about your own family photos: who, where and when |
| ✅ Story Thread & Story Recall | Tell a short story today; tomorrow, see what you remember |
| ✅ Three brain games | Quick Reactions (speed), Colour Words (focus), Remember the Letter (short-term memory) |
| ✅ Mind Garden | A garden that grows one flower per game. It never wilts. |
| ✅ Trends ("cognitive weather report") | Compares you with *your own* usual level, not with anyone else |
| ✅ Family photos | Add photos from the gallery or camera, with the story behind them |
| ✅ Saved on the device | Nothing is lost when the app closes |
| ✅ Large text, big buttons, screen-reader labels | Designed for older eyes and hands |
| ✅ `cognikit` toolkit | The games and maths, packaged separately so others can reuse them |
| ✅ Automatic checks | Every change is tested automatically before it is accepted |

---

## 🔜 Phase 1: Ready for everyday use (about 2 months)

**Goal:** an older adult can use Kinfold daily *without help*, and enjoys it.

### Features

- [ ] **Read aloud:** every question and instruction can be spoken by the
      phone (text-to-speech). Helps people with poor eyesight or low literacy.
- [ ] **Speak instead of type:** tell your daily story by voice, turned into
      text on the phone itself (nothing sent to the internet).
- [ ] **Gentle daily reminder** at a time the user chooses. Can be switched off.
- [ ] **Settings screen:** text size, high-contrast colours, sounds on or off,
      change your name, reminder time.
- [ ] **"My data" controls:** export everything to a file, or delete it all.
- [ ] **Spaced story recall:** ask about a story after 1 day, then 3 days,
      then a week. This follows how memory naturally fades and strengthens.
- [ ] **Difficulty that adapts:** games get slightly easier or harder so they
      always feel achievable but not boring.
- [ ] **Accessibility check:** test with screen readers and 200% text, and
      check colour contrast meets recognised standards (WCAG AA).
- [ ] **App icon and visual identity.**

### Milestone 🎯

**10 families use Kinfold for 2 weeks** through private test releases
(TestFlight on iPhone, internal testing on Android).

### How we'll know it worked

- At least 6 in 10 testers play on 4 or more days a week
- Testers can complete a game without help (observed in short video calls)
- No lost data, and no crashes reported

---

## ⏳ Phase 2: Family together (about 2 months)

**Goal:** relatives can take part from their own phones, wherever they live.

### Features

- [ ] **Family accounts:** a grandparent shares an invite code, and family
      join with one tap.
- [ ] **Add memories from afar:** a grandchild in another city adds a photo
      and the story behind it; it appears on Grandma's tablet.
- [ ] **Family Circle:** take-turns games between grandparent and
      grandchild ("Guess who's in this photo of me as a baby").
- [ ] **Weekly family note:** "Mum played 5 days this week and told 3
      stories". It celebrates; it never alarms.
- [ ] **Roles and permissions:** *player*, *family member* and *carer*.
      The player decides who sees what.
- [ ] **Care-home mode:** several residents on one shared tablet, each with
      their own profile.

### Milestone 🎯

**25 families, including at least 5 where relatives live in different cities
or countries.**

### How we'll know it worked

- Each active family adds at least 2 new memories a month
- Players who have active relatives keep playing longer than those who don't

<details>
<summary>🔒 <b>Privacy in Phase 2</b></summary>

Health-related information has special protection under UK and EU data law
(UK GDPR). Before any data leaves a device:

- A written privacy notice in plain language
- Clear consent from the player, who can withdraw at any time
- Data stored in the UK or EU, encrypted in transit and at rest
- Family members never see game scores unless the player allows it
- A Data Protection Impact Assessment completed before launch

</details>

---

## ⏳ Phase 3: Trustworthy tracking (about 3 months)

**Goal:** make the "cognitive weather report" reliable enough for researchers
to study, while **never** claiming to diagnose.

### Features

- [ ] **Practice-effect correction:** people naturally improve at a game for
      the first few weeks. Kinfold will allow for this, so early improvement
      isn't mistaken for real change and a later plateau isn't mistaken for
      decline.
- [ ] **Combined weekly picture:** look across all games together, not one
      at a time, to reduce false alarms.
- [ ] **Context notes:** "slept badly" or "feeling unwell" can be noted on a
      day, so a dip has an explanation.
- [ ] **Clinician summary (opt-in):** a one-page printout the player can
      choose to take to their GP. It describes patterns; it does not diagnose.
- [ ] **Research export:** anonymised data for approved studies, only with
      separate consent.

### Milestone 🎯

**A research partnership agreed** with a university ageing or dementia
research group, and **ethics approval** for a pilot study.

### How we'll know it worked

- Game scores are steady from week to week for people whose health hasn't
  changed (good *test-retest reliability*)
- Scores agree reasonably with established paper-based memory tests in the
  pilot

<details>
<summary>⚖️ <b>Why we are careful about medical claims</b></summary>

If an app claims to *detect or diagnose* a condition, UK law treats it as a
medical device. That needs approval from the MHRA (the UK's medicines and
medical devices regulator) and formal clinical evidence.

Kinfold is a **wellbeing app**. It encourages mental activity and social
connection, and it can *suggest* talking to a GP. It will only ever make
stronger claims after proper studies and the right approvals.

</details>

---

## 🔁 Phase 4: Open source and community (ongoing)

**Goal:** share Kinfold's building blocks so researchers and developers
worldwide can use and improve them.

- [ ] Publish **`cognikit`** on pub.dev, the official library store for Dart
      and Flutter
- [ ] Choose an open-source licence (for example MIT or BSD-3-Clause)
- [ ] An example app and step-by-step documentation
- [ ] More tasks: digit span, trail making and pattern memory
- [ ] A contributor guide and "good first issue" labels
- [ ] Talks at Flutter and health-tech meetups, plus blog posts on designing
      for older adults

### Milestone 🎯

**`cognikit` used by at least one project outside Kinfold**, such as a
research study or another app.

---

## ⏳ Phase 5: Public launch (about 3 months)

**Goal:** anyone can download Kinfold from the App Store and Google Play.

- [ ] Store listings with screenshots and a plain-language privacy label
- [ ] **More languages**, starting with those spoken in pilot communities
- [ ] **Works offline first**, and syncs when back online
- [ ] Onboarding designed with older adults, not just for them
- [ ] Partnerships with dementia and ageing charities, and with community
      groups
- [ ] Simple website and support email

### Milestone 🎯

**1,000 active families** within 3 months of launch.

---

## ⏳ Phase 6: Research and growth (6 months and beyond)

**Goal:** show the impact publicly, and keep Kinfold running long term.

- [ ] Publish pilot results in a peer-reviewed journal or at a conference
- [ ] Apply for research and innovation grants
- [ ] **Sustainable model:** free for families; a paid version for care homes
      with group dashboards and staff accounts
- [ ] Explore whether a regulated medical-device version makes sense, only
      if the evidence supports it

---

## 🏅 How this roadmap builds visa evidence

Talent visa assessments generally look for **innovation**, **impact beyond
your own job**, and **recognition by others**. Each phase produces
evidence of these:

| Phase | Evidence it creates |
|---|---|
| 0–1 | A working, original product; public code; tester feedback |
| 2 | Real families using it; testimonials |
| 3 | A university research partnership; recommendation letters from researchers |
| 4 | Open-source adoption (downloads, likes, outside projects); talks and articles |
| 5 | Public users, app store ratings, press coverage, charity partnerships |
| 6 | Published research; grants; a sustainable organisation |

> Always check the latest official guidance for your visa route, because
> criteria and endorsing bodies change.

---

## ⚠️ Risks and how we handle them

| Risk | What we do about it |
|---|---|
| People stop using it after a week | No-fail design, family involvement, gentle reminders, games that adapt |
| Worrying people unnecessarily | Compare people with themselves, require sustained change, use gentle wording, never diagnose |
| Privacy breach | Data stays on the device until Phase 2; encryption, minimal data, UK/EU storage, independent review |
| Hard to use for some older adults | Co-design sessions, read-aloud, voice input, large text, testing with screen readers |
| Over-claiming health benefits | Wellbeing wording only; stronger claims need studies and regulatory approval |
| Running out of time or money | Open-source core, grants, care-home revenue, phased scope |

---

## 🙌 Get involved

- **Families and carers:** sign up to test Phase 1 *(sign-up link coming
  soon)*
- **Researchers:** we welcome partners for the Phase 3 pilot
- **Developers:** see the [README](README.md#-for-developers) to run the
  project and contribute

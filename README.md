<div align="center">

# 🌼 Kinfold

### Brain games made from your family's own memories

**Kinfold helps older adults keep their minds active with short, friendly
games built from their own family's photos and stories. Over months, it
quietly shows how they're doing compared with their own usual level.**

[![Checks](https://github.com/iclectic/naico/actions/workflows/ci.yml/badge.svg)](https://github.com/iclectic/naico/actions/workflows/ci.yml)
![Built with Flutter](https://img.shields.io/badge/built%20with-Flutter%20%26%20Dart-02569B)
![Platforms](https://img.shields.io/badge/runs%20on-Android%20%C2%B7%20iPhone%20%C2%B7%20iPad%20%C2%B7%20Web-2E6B5E)
![Status](https://img.shields.io/badge/status-early%20prototype-orange)

<img src="docs/screenshots/1-today.jpg" width="230" alt="The Today screen: a greeting, a garden of flowers and today's games">
&nbsp;
<img src="docs/screenshots/4-memory-lane-answer.jpg" width="230" alt="Memory Lane: a question about a family photo, answered correctly, with the story behind it">
&nbsp;
<img src="docs/screenshots/8-trends.jpg" width="230" alt="Trends: each game's recent results compared with the player's usual level">

</div>

> [!IMPORTANT]
> Kinfold supports brain health. It is **not a medical device** and it
> **cannot diagnose** dementia or any other condition. If you are worried about
> memory, please talk to a doctor.

---

## 📖 Contents

1. [Kinfold in one minute](#%EF%B8%8F-kinfold-in-one-minute)
2. [Why Kinfold exists](#-why-kinfold-exists)
3. [How it works](#%EF%B8%8F-how-it-works)
4. [A tour of the app](#-a-tour-of-the-app)
5. [The "cognitive weather report"](#%EF%B8%8F-the-cognitive-weather-report)
6. [Your privacy and safety](#-your-privacy-and-safety)
7. [Try it yourself: step-by-step guide](#-try-it-yourself-step-by-step-guide)
8. [What's coming next](#-whats-coming-next)
9. [Questions people often ask](#-questions-people-often-ask)
10. [Glossary: plain meanings of technical words](#-glossary)
11. [For developers](#-for-developers)

---

## ⏱️ Kinfold in one minute

| | |
|---|---|
| **Who is it for?** | Older adults who want to keep their minds active, and the families who love them. |
| **What does it do?** | It offers short daily games (about 5 minutes), many made from the player's **own** family photos and stories. |
| **What makes it different?** | Most brain-training apps use the same puzzles for everyone. Kinfold uses *your* life: your grandchildren's faces, your memories, your stories. |
| **Is there a catch?** | You can't fail and you can't lose. Every game you finish grows a flower in your garden. |
| **What about tracking?** | Kinfold compares you with **yourself** over months. If your results stay lower than usual for a while, it gently suggests a chat with your doctor. It never diagnoses. |
| **What does it run on?** | Android phones, iPhones, iPads and tablets, and web browsers. |

---

## 💡 Why Kinfold exists

Many families worry about a parent or grandparent's memory. Experts agree
that **staying mentally active, staying socially connected and spending time
on meaningful memories** are all good for the ageing brain. Most brain-training
apps only cover the first of these, and they feel like tests.

Kinfold brings all three together:

| Ingredient | How Kinfold does it |
|---|---|
| 🧠 **Mental activity** | Short games for memory, focus and speed |
| 👨‍👩‍👧 **Family connection** | Relatives add photos and stories that become the games |
| 📸 **Meaningful memories** | Every answer, right or wrong, ends with the story behind the photo |

<details>
<summary>🔬 <b>The science, explained simply</b> (click to open)</summary>

<br>

- **Some dementia risk can be changed.** A major international review (the
  2024 *Lancet* Commission on dementia) listed 14 risk factors that people can
  change, including **social isolation**, **depression** and **low mental
  activity**. It estimated that tackling them could prevent or delay nearly
  half of dementia cases.
- **Brain training: some promising signs, not a guarantee.** One long US
  study (the ACTIVE trial) found that people who did a type of speed training
  had a lower rate of dementia ten years later. Results from brain-training
  research overall are mixed, which is why Kinfold doesn't promise to
  prevent anything.
- **Reminiscence** (talking through life memories, often with photos) is
  widely used in dementia care and can improve mood and wellbeing.
- **Remembering after a delay** is one of the abilities that changes
  earliest when memory starts to decline. Kinfold's **Story Recall** game is
  built around this: tell a story today, recall it tomorrow.

</details>

---

## ⚙️ How it works

```mermaid
flowchart LR
    A["👨‍👩‍👧 Family adds<br/>photos & stories"] --> B["🎮 Kinfold turns them<br/>into gentle games"]
    P["🧓 Player tells a<br/>short daily story"] --> B
    B --> C["🌼 Player plays<br/>~5 min a day"]
    C --> D["🌱 Garden grows<br/>(nothing is ever lost)"]
    C --> E["📈 Results saved<br/>on the device"]
    E --> F["☀️ Weather report:<br/>compared with own usual level"]
    F -->|"lower than usual<br/>for a while"| G["💬 Gentle suggestion<br/>to talk to a doctor"]
```

**In words:**

1. **Family members add memories**: a photo, who is in it, where and when it
   was taken, and the story behind it.
2. **The player tells a short story** about their day or their past.
3. **Kinfold turns these into games**, mixed with three classic brain games.
4. **The player plays for a few minutes**, and their garden grows.
5. **Results are saved on the device** and compared with the player's own
   usual level over weeks and months.

---

## 📱 A tour of the app

The app has four big tabs along the bottom, always labelled with words as
well as pictures.

<table>
<tr>
<td width="33%" align="center"><img src="docs/screenshots/1-today.jpg" width="220" alt="Today screen"><br><b>☀️ Today</b></td>
<td width="33%" align="center"><img src="docs/screenshots/2-games.jpg" width="220" alt="Games screen"><br><b>🧩 Games</b></td>
<td width="33%" align="center"><img src="docs/screenshots/7-family.jpg" width="220" alt="Family screen"><br><b>👨‍👩‍👧 Family</b></td>
</tr>
<tr>
<td valign="top">A warm greeting, your <b>Mind Garden</b>, how many days in a row you've played, a prompt to <b>tell today's story</b>, and suggested games.</td>
<td valign="top">All five games, with a tick on the ones you've played today.</td>
<td valign="top">Your family's shared photos and stories. Add a new one with a photo from the gallery or camera, or try a sample family first.</td>
</tr>
</table>

### 🎮 The games

<table>
<tr>
<td width="50%" align="center"><img src="docs/screenshots/3-memory-lane.jpg" width="220" alt="Memory Lane question"></td>
<td width="50%" align="center"><img src="docs/screenshots/5-story-recall.jpg" width="220" alt="Story Recall question"></td>
</tr>
<tr>
<td valign="top"><b>📸 Memory Lane</b><br>Who is in this photo? Where was it taken? What year? The questions come from your own family photos.</td>
<td valign="top"><b>📖 Story Recall</b><br>Questions about the stories <i>you</i> told on earlier days: who was there, where you were, which story you told.</td>
</tr>
</table>

<details>
<summary>👆 <b>Quick Reactions</b>: tap as soon as the circle appears</summary>

<br>

**What you do:** wait, then tap anywhere on the screen as soon as a big circle
appears.

**What it exercises:** *processing speed*, meaning how quickly your brain
notices something and responds. This is one of the abilities that changes
most with age.

**Kinder design:** the whole screen is the button, so it's easy even with
shaky hands.

</details>

<details>
<summary>🎨 <b>Colour Words</b>: name the ink colour, not the word</summary>

<br>

<img src="docs/screenshots/6-colour-words.jpg" width="200" alt="Colour Words game">

**What you do:** a colour word appears, like **BLUE**, sometimes written in a
*different* colour of ink. Tap the colour of the **ink**, not the word.

**What it exercises:** *focus and self-control*, meaning the ability to ignore
a habit (reading the word) and do what's needed instead. Scientists call this
the **Stroop test**, and it has been used for about 90 years.

</details>

<details>
<summary>🔤 <b>Remember the Letter</b>: spot when a letter repeats</summary>

<br>

**What you do:** letters appear one at a time. Tap **Same** when a letter is
the same as the one just before it.

**What it exercises:** *working memory*, meaning holding something in mind for
a few seconds while new things arrive. Scientists call this an **n-back**
task.

</details>

### 🌼 The Mind Garden

Every game you finish grows a flower, **whatever your score**. Missing a day
never takes anything away. Kinfold is designed so that nobody ever feels
they have failed.

---

## ☀️ The "cognitive weather report"

<img src="docs/screenshots/8-trends.jpg" width="230" align="right" alt="Trends screen">

The **Trends** tab shows each game as a little line chart and a simple
"weather" summary:

| Weather | What it means |
|---|---|
| 🌱 **Getting to know you** | Kinfold is still learning your usual level (about 15 sessions per game). |
| ☀️ **Steady** | You're performing at your usual level. |
| 📈 **Brightening** | Recently better than your early sessions. Practice pays off! |
| ☁️ **A bit cloudy lately** | Recent results are below your usual level. This often happens with tiredness or illness. If it continues, a chat with your doctor could help. |

**Why compare you with yourself?** Everyone is different. Age, eyesight,
education and comfort with phones all affect scores. Comparing you with
*your own* past is fairer and more meaningful than comparing you with
strangers.

<details>
<summary>🧮 <b>How the maths works</b> (for the curious)</summary>

<br>

1. Your **first 10 sessions** of a game form your *personal baseline* (your
   usual level).
2. Your **latest 5 sessions** are averaged.
3. Kinfold measures how far apart the two are, relative to how much your
   scores normally vary from day to day.
4. Only a clear, consistent difference changes the weather. One bad day
   doesn't.

For reaction-time games it uses the **median** (middle value) of your correct
answers, so one distracted moment doesn't spoil the result. For Colour Words
it combines speed and accuracy, so rushing and making mistakes doesn't look
like improvement.

</details>

<br clear="right">

---

## 🔒 Your privacy and safety

| Question | Answer |
|---|---|
| **Where is my information kept?** | On your own phone or tablet. Nothing is sent to the internet in the current version. |
| **Who can see my scores?** | Only people who can open the app on your device. Family sharing will always be your choice (see the [roadmap](ROADMAP.md)). |
| **Can I delete everything?** | Yes. Uninstalling the app removes all its data. A "delete my data" button is coming in Phase 1. |
| **Is Kinfold a medical test?** | No. It is a wellbeing app. It can suggest talking to a doctor, but it never diagnoses. |

---

## 🚀 Try it yourself: step-by-step guide

> [!TIP]
> **Not technical?** You don't need to install anything to understand Kinfold.
> The screenshots above show the real app. App store downloads are planned
> (see the [roadmap](ROADMAP.md)). The steps below are for people happy to
> follow some computer instructions.

### What you need

- A computer (Windows, Mac or Linux)
- About **30 minutes** the first time, mostly waiting for downloads
- An internet connection

### Step 1: Install Flutter (the free toolkit Kinfold is built with)

Follow Google's official guide for your computer:
**[docs.flutter.dev/get-started/install](https://docs.flutter.dev/get-started/install)**

Kinfold needs **Flutter 3.50 or newer**. Choose "Web" as your first target if
you just want to look around in a browser. It's the simplest option.

<details>
<summary>❓ <b>What's a "terminal"?</b></summary>

<br>

A terminal is a window where you type instructions for your computer.

- **Windows:** press the Windows key, type `PowerShell`, press Enter.
- **Mac:** press ⌘ + Space, type `Terminal`, press Enter.
- **Linux:** press Ctrl + Alt + T.

Type (or paste) each instruction below, then press **Enter**.

</details>

### Step 2: Download Kinfold

Either click the green **Code** button at the top of this page and choose
**Download ZIP** (then unzip it), or, if you have Git installed, run:

```bash
git clone https://github.com/iclectic/naico.git
```

### Step 3: Open the Kinfold folder in your terminal

```bash
cd naico
```

### Step 4: Fetch Kinfold's building blocks

```bash
flutter pub get
```

### Step 5: Start the app

**With a sample family** and three weeks of made-up history, so there's
plenty to explore straight away. Nothing is saved in this mode:

```bash
cd apps/kinfold
flutter run -d chrome --dart-define=KINFOLD_DEMO=true
```

**Or start fresh**, the way a real user would (everything is saved):

```bash
cd apps/kinfold
flutter run -d chrome
```

Kinfold opens in your Chrome browser. To use a phone instead, connect it
with a cable and leave out `-d chrome`.

<details>
<summary>🛠️ <b>Something went wrong?</b></summary>

<br>

| Problem | Try this |
|---|---|
| `flutter: command not found` | Flutter isn't installed yet, or your terminal can't find it. Re-check Step 1, then close and reopen the terminal. |
| `version solving failed` or an error about the SDK version | Your Flutter is too old. Run `flutter upgrade`. |
| `No devices found` | Install Google Chrome, or run `flutter devices` to see what's available. |
| Anything else | Run `flutter doctor` and follow its suggestions. |

</details>

---

## 🧭 What's coming next

The full plan, with goals and milestones, is in **[ROADMAP.md](ROADMAP.md)**.
In short:

| Phase | Goal | Highlights |
|---|---|---|
| ✅ **0. Foundations** | Prove the idea works | Five games, garden, trends, photos, saved data |
| 🔜 **1. Everyday use** | Easy to use daily without help | Read-aloud, speak your story, reminders, settings, adaptive difficulty |
| ⏳ **2. Family together** | Relatives take part from afar | Family accounts, add photos remotely, take-turns games |
| ⏳ **3. Trustworthy tracking** | Reliable enough for research | Research partner, practice-effect correction, GP summary |
| 🔁 **4. Open source** | Share the building blocks | Publish `cognikit`, docs, community |
| ⏳ **5. Launch** | Available in app stores | More languages, offline-first, charity partners |
| ⏳ **6. Research & growth** | Prove impact, keep it running | Published results, grants, care-home version |

---

## 🙋 Questions people often ask

<details>
<summary><b>Will Kinfold prevent dementia?</b></summary>

<br>

No app can promise that. Kinfold encourages things experts link with
healthier ageing: mental activity, social connection and meaningful
reminiscence. It's one helpful habit, alongside exercise, good sleep, hearing
care and seeing friends.

</details>

<details>
<summary><b>What if I get answers wrong?</b></summary>

<br>

That's completely fine, and expected. Every answer, right or wrong, is
followed by the story behind it. Your garden grows whatever your score.

</details>

<details>
<summary><b>How long does it take each day?</b></summary>

<br>

About 5 minutes. Each game takes 1 to 2 minutes. Play as many or as few as
you like.

</details>

<details>
<summary><b>Do I need the internet?</b></summary>

<br>

No. The current version works entirely on your device.

</details>

<details>
<summary><b>The "cloudy" weather appeared. Should I worry?</b></summary>

<br>

Not on its own. Scores naturally dip with tiredness, illness, stress or a
new medicine. If it stays cloudy for a few weeks, or you've noticed other
changes in memory, it's a good idea to mention it to your doctor. Kinfold
can't diagnose anything.

</details>

<details>
<summary><b>Why is the project folder called "naico"?</b></summary>

<br>

That's the name of the code repository. The app itself is called Kinfold:
"kin" (family) + "unfold" (stories opening up).

</details>

---

## 📚 Glossary

| Word | Plain meaning |
|---|---|
| **App** | A program on a phone, tablet or computer. |
| **Baseline** | Your usual level, worked out from your first few sessions. |
| **Cognitive** | To do with thinking: memory, attention, speed and problem-solving. |
| **Dart** | The programming language Kinfold is written in. |
| **Delayed recall** | Remembering something after time has passed (here, at least a day). |
| **Flutter** | Google's free toolkit for building one app that runs on phones, tablets and the web. |
| **Median** | The middle value when results are lined up from smallest to largest. |
| **Open source** | Code that anyone can read, use and improve. |
| **Reminiscence** | Remembering and talking about past experiences. |
| **Repository** | The online folder that holds a project's code and history. |
| **Session** | One play-through of one game. |
| **Stroop test** | A classic test of focus: name the ink colour of a colour word. |
| **Working memory** | Holding information in mind for a few seconds while using it. |

---

## 👩‍💻 For developers

<details open>
<summary><b>Project layout</b></summary>

```
naico/
├── apps/kinfold/            Flutter app (Android, iOS, web)
│   ├── lib/
│   │   ├── data/            Models, persistence, photos, demo data
│   │   ├── features/        One folder per screen or game
│   │   │   ├── home/        Today tab, Mind Garden, welcome screen
│   │   │   ├── games/       Game catalogue, runner, result screen
│   │   │   ├── recall/      Shared multiple-choice recall quiz
│   │   │   ├── memory_lane/ Photo questions
│   │   │   ├── stories/     Tell a story, Story Recall
│   │   │   ├── family/      Memories list, add memory
│   │   │   └── trends/      Weather report and sparklines
│   │   └── widgets/         Shared widgets
│   └── test/
├── packages/cognikit/       Reusable cognitive tasks, scoring and trends
├── docs/screenshots/        Images used in this README
├── ROADMAP.md
└── pubspec.yaml             Dart workspace root
```

</details>

<details>
<summary><b>Architecture</b></summary>

<br>

```mermaid
flowchart TB
    subgraph App["apps/kinfold"]
        UI["Screens<br/>(features/*)"] --> Scope["AppScope<br/>(InheritedWidget)"]
        Scope --> Repos["Profile · MemoryRepository<br/>StoryRepository · ProgressStore"]
        Repos --> KV["KeyValueStore<br/>(shared_preferences / in-memory)"]
    end
    subgraph Kit["packages/cognikit"]
        Tasks["Task widgets<br/>Reaction · Stroop · N-back"]
        Score["Scoring<br/>median RT · inverse efficiency"]
        Trend["TrendAnalyzer<br/>personal baseline"]
    end
    UI --> Tasks
    UI --> Trend
    Repos -->|TaskSession JSON| Score
```

- **State:** plain `ChangeNotifier`s exposed through an `InheritedWidget`,
  with `ListenableBuilder` for rebuilds. No state-management package needed.
- **Persistence:** `PersistedList<T>` saves itself as JSON on every change.
  Unreadable data is kept aside under `<key>.unreadable` rather than
  overwritten.
- **Material:** Flutter 3.47+ moved Material into `package:material_ui`, so
  imports use `package:material_ui/material_ui.dart`.
- **Testability:** every random choice accepts an injected `Random`; storage
  is an interface with an in-memory implementation.

</details>

<details>
<summary><b>Commands</b></summary>

```bash
flutter pub get                                   # resolve the whole workspace
flutter analyze                                   # static analysis
dart format apps/kinfold packages/cognikit        # formatting
(cd packages/cognikit && flutter test)            # package tests
(cd apps/kinfold && flutter test)                 # app tests
(cd apps/kinfold && flutter build web --dart-define=KINFOLD_DEMO=true)
```

GitHub Actions runs format, analyze and both test suites on every push and
pull request.

</details>

<details>
<summary><b>Using <code>cognikit</code> in your own app</b></summary>

```dart
StroopTask(
  onComplete: (TaskSession session) {
    final interference = stroopInterferenceMs(session);
    save(session.toJson());
  },
)

const analyzer = TrendAnalyzer(baselineSize: 10, recentSize: 5);
final report = analyzer.analyze(scores, higherIsBetter: false);
```

See [packages/cognikit/README.md](packages/cognikit/README.md).

</details>

---

<div align="center">

**Kinfold** · made with care for families everywhere 🌼

*Licence: not yet chosen. A licence will be added before public release.*

</div>

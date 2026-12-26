<p align="center">
  <img src="cbthabits/Assets.xcassets/AppIcon.appiconset/Gewohnheit.png" width="88" alt="Gewohnheit icon">
</p>

<h1 align="center">Gewohnheit - Mindful Habits</h1>
<p align="center">A minimal iPhone habit tracker for noticing what you do and how it feels.</p>

<p align="center">
  <img src="docs/screenshots/today.png" width="32%" alt="Today’s habits and two timestamped emotion check-ins">
  <img src="docs/screenshots/habit.png" width="32%" alt="Morning walk completion calendar and pleasure and mastery trends">
  <img src="docs/screenshots/emotions.png" width="32%" alt="Monthly emotion calendar and chart of daily averages">
</p>
<p align="center"><sub>Today · Habit statistics · Emotion trends — simulator screenshots with fictional entries</sub></p>

<details>
<summary>Compare dark mode</summary>
<p align="center">
  <img src="docs/screenshots/today-dark.png" width="32%" alt="Today in dark mode with honey-colored checkmarks">
  <img src="docs/screenshots/habit-dark.png" width="32%" alt="Habit calendar and ratings chart in dark mode">
  <img src="docs/screenshots/emotions-dark.png" width="32%" alt="Emotion calendar and trend in dark mode">
</p>
</details>

## A daily check-in

A morning walk might feel enjoyable but effortless. Finishing a difficult task might feel exactly the opposite. Gewohnheit lets you record those two experiences separately: **pleasure** (how much you enjoyed it) and **mastery** (your sense of accomplishment), each on a 1–5 scale.

1. Open **Configure Habits** using the sliders button. Add a habit, choose a reminder time, and decide whether to track ratings and notes. Turn both off for a simple checkbox.
2. Check off a habit in the app or from a Home Screen widget. Tap the habit name to add a reflection later.
3. Log an emotion as often as you like. Each entry has a 1–5 rating, a timestamp, and an optional note. If you log after midnight, select the day you want the entry to count toward.
4. Tap a chart icon to review the month. Compare pleasure and mastery, or explore how your daily average emotion changed over time.

Reminders at the same time arrive together. Completed habits drop out of that day's reminder, and the first emotion entry completes **Track Emotions** for the day.

## Your data

SwiftData stores entries locally. The app and widget share an App Group, and the app uses a private CloudKit database for iCloud sync when available.

Under **Configure Habits → Data → Export Data for AI Analysis**, choose 30 days, 90 days, or all time. Use **JSON** for structured analysis or **Markdown** for a readable journal. Exports are generated on device; the app doesn't send them to an AI service. Review the file before sharing it, since it includes freeform notes.

## Build and run

Requires **iOS 18+**, **Swift 6**, and **Xcode 16+**.

```sh
git clone https://github.com/xiamaz/gewohnheit.git
cd gewohnheit
open cbthabits.xcodeproj
```

Select the **cbthabits** app scheme, choose an iPhone simulator, and press **⌘R**. The project is checked in, so XcodeGen isn't required for a first build.

For a device build under your own Apple Developer account:

- Set your development team and unique app and widget bundle IDs in `project.yml`.
- Configure a shared App Group for both targets and a CloudKit container for the app. Match their identifiers in `project.yml` and `Shared/AppConstants.swift`.
- Regenerate with `xcodegen generate` and verify **Signing & Capabilities** in Xcode. Install [XcodeGen](https://github.com/yonaskolb/XcodeGen) with `brew install xcodegen` if needed.

## Project layout

The app appears as **Gewohnheit** on the Home Screen. The Xcode targets, bundle IDs, shared storage, and widget links retain the original `cbthabits` name for compatibility.

| Path | Responsibility |
| --- | --- |
| `cbthabits/` | SwiftUI screens, date selection, persistence updates, and exports |
| `cbthabitsWidget/` | Interactive small, medium, and large Home Screen widgets |
| `Shared/` | SwiftData models, check-in logic, reminders, widget intents, and deep links |
| `project.yml` | XcodeGen source of truth for targets, build settings, and entitlements |

<div align="center">

<img src="docs/images/icon.png" width="128" alt="FlipFocus icon">

# FlipFocus

**A dark, split-flap Pomodoro timer for macOS, with a mini timer that floats above every app.**

Native SwiftUI · Universal (Apple Silicon + Intel) · macOS 14 Sonoma or later · No dependencies

[**Download the latest release →**](https://github.com/t1chita/flipfocus/releases/latest)

<img src="docs/images/main.png" width="820" alt="FlipFocus main window showing a 50:00 Pomodoro on a split-flap clock">

</div>

---

## Contents

- [Features](#features)
- [Install](#install)
- [Templates](#templates)
- [Floating timer](#floating-timer)
- [Sounds](#sounds)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [Build from source](#build-from-source)
- [Project structure](#project-structure)
- [How the flip animation works](#how-the-flip-animation-works)

## Features

- **Split-flap clock.** Each digit is its own card. The top flap falls forward, the bottom flap lands with a small spring bounce, and multi-digit changes cascade right to left like an odometer.
- **Floating timer.** A compact timer stays above every app, on every Space, including full-screen apps.
- **20 templates.** Pomodoro cycles, single-use timers, a stopwatch and live countdowns to dates.
- **Generated sound design.** 20 alarms, 8 tick styles, 6 click styles, final 3-2-1 beeps and 8 focus ambiences, all synthesized in code with no audio files.
- **Dark mode only.** It's tuned for late-night study sessions.
- **Menu bar timer.** The remaining time shows in the menu bar, with quick controls and a template switcher.
- **Notifications** when a phase ends, with an optional auto-start for the next phase.
- **Daily stats.** Sessions and focus time are tracked for today.
- **Custom templates.** Set your own focus, break and round lengths, a custom label, a custom timer and a countdown to your own event.

## Install

1. Download **`FlipFocus-1.0.zip`** from the [Releases page](https://github.com/t1chita/flipfocus/releases/latest).
2. Unzip it and drag **FlipFocus.app** into your **Applications** folder.
3. FlipFocus isn't notarized by Apple, so macOS blocks it the first time you open it. Run this once in Terminal:

   ```bash
   xattr -dr com.apple.quarantine /Applications/FlipFocus.app
   ```

   Alternatively, try to open the app, then go to **System Settings → Privacy & Security** and click **Open Anyway**.

4. Allow notifications when asked, so you know when a session ends.

## Templates

<img src="docs/images/countdown.png" width="820" alt="New Year countdown with days, hours, minutes and seconds">

| Pomodoro | Focus / break / long break | Rounds |
|---|---|---|
| Classic | 25 / 5 / 15 min | 4 |
| Study Session ("STUDY WITH ME") | 50 / 10 / 30 min | 3 |
| Deep Work | 90 / 20 / 30 min | 2 |
| Flow State | 52 / 17 / 30 min | 3 |
| Sprint | 15 / 3 / 10 min | 4 |
| Code Session | 45 / 15 / 25 min | 3 |

| Timers | | Countdowns (live) | |
|---|---|---|---|
| Tea | 3 min | End of Day | until midnight |
| Soft Eggs | 6 min | Weekend | until Saturday 00:00 |
| Meditation | 10 min | New Year | days : hrs : min : sec |
| Power Nap | 20 min | My Event | your own name and date |
| Meeting | 30 min | | |
| Workout | 45 min | | |
| Reading Hour | 60 min | | |
| Stopwatch | counts up | | |

**Custom Pomodoro** and **Custom Timer** are editable with the sliders button in the toolbar. Every template has its own accent colour, which tints the label, the progress bar and the background glow.

## Floating timer

<img src="docs/images/floating-countdown.png" width="560" alt="Floating flip-clock panel">

Turn it on with **⌘F**, the picture-in-picture button in the toolbar, or the menu bar menu.

- It floats above every app and Space, including full-screen apps, and never steals focus.
- Drag it anywhere; it remembers its position.
- **Hover** over it to show reset, play/pause, skip and "open app" controls.
- **Right-click** it to choose Small, Medium, Large or Extra Large.

## Sounds

<img src="docs/images/sounds.png" width="380" alt="Sound settings panel">

Open the sound panel with the speaker button in the toolbar, or press **⌘,**. Choosing any option plays a preview.

| Category | Options |
|---|---|
| **Alarms** (separate choice for focus end and break end) | Chime, Church Bell, Marimba, Kitchen Ding, Digital Alarm, Gong, Harp, Music Box, Rising Tones, Arcade Win, Singing Bowl, Fanfare, plus the macOS sounds Glass, Hero, Ping, Submarine, Purr, Funk, Blow and Bottle |
| **Ticking** | Flip Flap, Soft Click, Woodblock, Tick-Tock, Typewriter, Water Drip, Heartbeat. Each tick is picked at random from slightly detuned variants, so it never sounds robotic. |
| **Final countdown** | Beeps at 3, 2 and 1 seconds before a timer ends |
| **Button clicks** | Soft, Pop, Wood, Glass, Bubble. Start goes up in pitch, pause goes down. |
| **Focus ambience** | Rain, Ocean, Fireplace, Brown Noise, Pink Noise, White Noise, Deep Space. Generated live, fades in during focus and out on pause or break. |

Every category has its own volume slider, plus a master volume and mute.

## Keyboard shortcuts

| Shortcut | Action |
|---|---|
| `Space` | Start / pause |
| `⌘R` | Reset the current phase |
| `⌘→` | Skip to the next phase |
| `⌘F` | Show / hide the floating timer |
| `⌘,` | Sound settings |

## Build from source

You need Xcode 15 or later (or the matching Swift toolchain) on macOS 14 or later.

```bash
git clone https://github.com/t1chita/flipfocus.git
cd flipfocus
./build-app.sh --open      # builds build/FlipFocus.app (universal) and launches it
./build-app.sh --zip       # also packages build/FlipFocus-<version>.zip for a release
```

For quick iteration you can also run `swift run`. The app icon is drawn in code by `Scripts/make-icon.swift` the first time you build.

**Debug switches** (environment variables):

| Variable | Effect |
|---|---|
| `FLIPFOCUS_STRESS=1` | Rapidly cycles templates, sizes and start/pause to catch layout bugs |
| `FLIPFOCUS_EXPORT_SOUNDS=/path` | Writes every generated sound as a WAV file and exits |
| `FLIPFOCUS_SHOW_SETTINGS=1` | Opens the sound settings on launch |

## Project structure

```
FlipFocus/
├── Package.swift                 Swift Package (executable target)
├── build-app.sh                  Builds, bundles, signs (ad-hoc) and zips the .app
├── Resources/
│   ├── Info.plist
│   └── AppIcon.icns
├── Scripts/
│   └── make-icon.swift           Renders the app icon with SwiftUI
├── docs/images/                  README screenshots
└── Sources/FlipFocus/
    ├── FlipFocusApp.swift        App entry, menu bar extra, commands, notifications
    ├── MainView.swift            Sidebar, clock, phase picker, controls, custom editor
    ├── FlipClock.swift           FlipDigit + FlipClockCard (the split-flap clock)
    ├── FloatingPanel.swift       Always-on-top NSPanel and its hover controls
    ├── TimerEngine.swift         Timer state machine, phases, stats
    ├── Templates.swift           All 20 templates and event date math
    ├── SoundManager.swift        AVAudioEngine playback, sound catalogs, live ambience
    ├── Synth.swift               Offline synthesizer that generates every sound
    ├── SoundSettingsView.swift   Sound panel UI
    ├── SoundExport.swift         Debug WAV export
    └── Theme.swift               Colours and shared styles
```

## How the flip animation works

Each `FlipDigit` stacks four half-cards:

1. **Static top**, showing the *new* digit (hidden at first).
2. **Top flap**, showing the *old* digit. It rotates 0° → −90° around its bottom edge and darkens as it falls.
3. **Static bottom**, showing the *old* digit until it's covered.
4. **Bottom flap**, showing the *new* digit. It rotates 90° → 0° around its top edge on an under-damped spring, which gives the landing bounce.

Timing works from an end date rather than by counting ticks, so the timer doesn't drift, survives sleep, and redraws the clock only when a whole second changes.

---

<div align="center">Made with SwiftUI. Stay focused. 🍅</div>

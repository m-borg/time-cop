<div align="center">
  <img src="https://raw.githubusercontent.com/m-borg/time-cop/assets/app-icon.png" alt="Time Cop Icon" width="128" height="128" />
  <h1>Time Cop</h1>
  <p>Ultra-low-power native macOS 26 Liquid Glass Pomodoro &amp; general timer for ADHD and focus.</p>
</div>

<p align="center">
  <img src="https://raw.githubusercontent.com/m-borg/time-cop/assets/screen1.png" alt="Time Cop idle menu bar popover" width="320" />
  &nbsp;&nbsp;&nbsp;
  <img src="https://raw.githubusercontent.com/m-borg/time-cop/assets/screen2.png" alt="Time Cop active focus session" width="320" />
</p>

---

## Highlights

- **Pomodoro & General Timer Modes**: Full Focus / Short Break / Long Break cycle with configurable intervals and daily goals (`Today X/10`), plus a flexible General Timer with quick anti-procrastination presets (`2m`, `5m`, `10m`, `15m`, `30m`, `45m`), `+1m`/`+5m` extensions, inline custom time editing, and draggable circular dial scrubbing.
- **Native macOS 26 Liquid Glass UI**: Built on native `MenuBarExtra(.window)` for Control Center–grade translucency and menu bar pill highlighting, paired with a phase-tinted ambient aura, watchmaker 60-tick dial, luminous progress ring, interactive Liquid Glass droplet knob, morphing pills, and a pop-out draggable floating window.
- **Near-Zero Battery & Resource Footprint**:
  - Drift-free wall-clock countdown (`targetEndDate`) with boundary-aligned coalesced timers (`Timer.tolerance`) instead of busy polling.
  - Zero SwiftUI / Metal updates while the popover is closed.
  - Preloaded pixel-aligned tomato template icons with zero redraws during countdowns.
  - Optional **Ultra-Low Power** menu bar modes (`25m` minutes-only or `Icon Only`) that sleep up to 60 seconds — or straight until completion — when closed.
- **ADHD-Friendly Flow**:
  - Wall-clock `"Ends at HH:mm"` anchor while running.
  - Zero-friction task entry (`Enter task name...`) that automatically links or creates tasks when you hit Play.
  - Loud synthesized multi-burst completion alarms (`Alarm Beep`, `Loud Chime`, `Sonar Pulse`), optional repeat-until-dismissed, live Mac mute detection, and a non-activating floating Liquid Glass completion banner.
  - Built-in task list with interval tracking and local JSON persistence (`~/Library/Application Support/TimeCop/state.json`).

## Requirements

- **macOS 26.0+** (Apple Silicon / macOS Tahoe or newer)

## Installation

### From Releases
1. Download the latest `TimeCop-*-macOS.zip` from the [Releases](https://github.com/m-borg/time-cop/releases) page.
2. Unzip and move `TimeCop.app` to `/Applications`.
3. Open `TimeCop.app` (on first launch, right-click → Open if prompted by macOS Gatekeeper since the app is ad-hoc signed).

### Build from Source
```bash
git clone https://github.com/m-borg/time-cop.git
cd time-cop
make run
```

## Development

```bash
make test   # Run unit tests (swift test)
make build  # Debug build (swift build)
make app    # Build release binary and assemble signed TimeCop.app
make run    # Build, bundle, and launch TimeCop.app
```

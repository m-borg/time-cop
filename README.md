# Time Cop

An ultra-low-power native macOS menu bar Pomodoro and general countdown timer designed to help manage ADHD and procrastination, built with Swift, SwiftUI, AppKit, and macOS 26 **Liquid Glass**.

## Highlights

- **Pomodoro & General Timer Modes**: Full Focus / Short Break / Long Break cycle with configurable intervals and daily goals (`Today X/10`), plus a flexible General Timer with quick anti-procrastination presets (`2m`, `5m`, `10m`, `15m`, `30m`, `45m`), `+1m`/`+5m` extensions, and draggable circular dial scrubbing.
- **Native macOS 26 Liquid Glass UI**: Translucent popover backdrop with phase-tinted ambient aura, watchmaker 60-tick dial, luminous progress ring, interactive Liquid Glass droplet knob, morphing mode/preset pills (`GlassEffectContainer` & `glassEffectID`), and a floating glass control dock.
- **Near-Zero Battery & Resource Footprint**:
  - Drift-free wall-clock countdown (`targetEndDate`) with boundary-aligned coalesced timers (`Timer.tolerance`) instead of busy polling.
  - Zero SwiftUI / Metal updates while the popover is closed.
  - Cached quantized `16x16` template menu bar icons and deduplicated status bar title updates.
  - Optional **Ultra-Low Power** menu bar modes (`25m` minutes-only or `Icon Only`) that sleep up to 60 seconds between visual updates.
- **ADHD-Friendly Flow**:
  - Wall-clock `"Ends at HH:mm"` anchor while running.
  - Zero-friction task entry (`Enter task name...`) that automatically links or creates tasks when you hit Play.
  - Pin button to keep the timer visible while working, plus right-click quick controls on the menu bar item.
  - Built-in task list with interval tracking, macOS system completion sounds, optional gentle ticking, and local JSON persistence (`~/Library/Application Support/TimeCop/state.json`).

## Requirements

- **macOS 26.0+** (Apple Silicon / macOS Tahoe or newer)

## Installation

### From Releases
1. Download `TimeCop-0.1.0-macOS.zip` from the [Releases](https://github.com/m-borg/time-cop/releases) page.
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

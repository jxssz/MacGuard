<div align="center">

<img src="docs/assets/banner.svg" alt="Process Guard" width="100%">

<br>

![macOS](https://img.shields.io/badge/macOS-14.0+-000000?style=for-the-badge&logo=apple&logoColor=white)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-333333?style=for-the-badge&logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI%20%2B%20AppKit-0A84FF?style=for-the-badge&logo=swift&logoColor=white)
![Version](https://img.shields.io/badge/version-1.0-blue?style=for-the-badge)
![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)
![On-device](https://img.shields.io/badge/data-on--device%20only-brightgreen?style=for-the-badge)
![Stars](https://img.shields.io/github/stars/jxssz/MacGuard?style=for-the-badge&logo=github)

[中文](README.md) | **English**

</div>

> 🛡️ **Core job: automatically fix the slowdowns, heat and fan noise caused by piled-up processes.**
>
> Some system service processes accumulate without limit, quietly eating memory and pushing load up — by the time you notice, the Mac is lagging, hot, and the fans are screaming. Process Guard watches them from the menu bar and **cleans them up automatically** before the pile gets out of hand, preventing memory overload from dragging the machine down.
>
> Everything is collected on-device. **No networking, no uploads.** Cleanup only ends piled-up system child processes — no files deleted, no settings changed.

---

## 📑 Contents

- [The problem](#-the-problem)
- [Showcase](#-showcase)
- [Features](#-features)
- [How cleanup works](#-how-cleanup-works)
- [Data sources](#-data-sources)
- [Privacy](#-privacy)
- [Requirements](#-requirements)
- [Build & run](#-build--run)
- [Usage notes](#-usage-notes)
- [Project structure](#-project-structure)
- [FAQ](#-faq)
- [Known limitations](#-known-limitations)
- [License](#-license)

---

## 🎯 The problem

Two macOS services spawn a brand-new process for every connection and never reclaim it:

| Service | Framework | What it does |
|---|---|---|
| 🔍 `SetStoreUpdateService` | CascadeSets.framework | Biome semantic indexing behind Spotlight semantic search, Siri suggestions and App Intents |
| 🎨 `MTLCompilerService` | Metal.framework | GPU shader compilation, shared by WindowServer, Chrome and every GPU-drawn app |

A healthy system has a few of each. A piled-up system can have dozens, each holding memory and a slot in the process table. They belong to no third-party app, they blend into the sea of system processes in Activity Monitor, and nothing tells you "this pile is safe to clear".

The cost of a pile-up is a chain reaction:

**More and more processes → memory fills up, swap and compression kick in → CPU and memory pressure climb → the body heats up → fans spin up and thermal throttling hits → the whole machine stutters.**

Process Guard counts that pile **separately**, labels it, and — with Persistent guard enabled — patrols every minute and cleans automatically over the threshold, no babysitting required. macOS respawns the services on demand afterwards — that is by design. This app fights the *runaway pile-up*, it does not disable the services: keep the count low and memory never fills up, so the heat and the fans never get triggered.

---

## ✨ Showcase

<div align="center">

<img src="docs/assets/logo.svg" alt="Process Guard logo" width="180">

<br><br>

| 🖥️ App icon | 🌙 Menu bar (dark) | ☀️ Menu bar (light) |
|:---:|:---:|:---:|
| Gradient squircle + layered shield | Solid white shield template | Solid black shield template |
| `AppIcon.icns` | SVG vector · auto-inverts | SVG vector · auto-inverts |

</div>

**The panel at a glance** (six panes, auto-refresh every 15 seconds):

| Pane | What you see |
|---|---|
| 📊 Overview | Three health checks (swap / memory pressure / thermal throttling), five-part memory composition, top 5 by CPU |
| 🧩 Services | Live counts of the two piling-up services, three-state badges: 🟢 OK · 🟠 High · 🔴 Piled up |
| 📋 Processes | Top 18 by CPU with an owner column, plus Rosetta translation warnings |
| 🕘 Activity | Before/after record of every cleanup and recheck |
| 🔎 Sources | Which command and which kernel subsystem every metric comes from |
| ⚙️ Settings | Theme / language / persistent guard / launch at login / hide on close |

---

## 🚀 Features

### 🤖 Core: automatic handling

- **Persistent guard (auto cleanup)**: checks every minute and cleans automatically once the pile exceeds 4 — pressing the pile down *before* memory fills up and the machine heats up, with zero manual intervention
- **Two-pass sweep + 6-second recheck**: designed around launchd's instant respawn, so a cleanup is verifiable, not theater (see "How cleanup works")
- **Manual fallback**: one-click cleanup from the menu bar or ⌘K at any time; the three health checks on the Overview pane show at a glance whether memory is overloaded or the CPU is already throttled

### 📊 Overview

- **System strip**: model and chip (`hw.model` / `machdep.cpu.brand_string`), macOS version, uptime, 1/5/15-minute load averages and core count
- **Three health checks** — three numbers that actually decide how the machine feels, instead of a wall of curves:
  - 💾 Is memory enough? Swap usage (`vm.swapusage`); 0 GB means RAM never had to spill to disk
  - 🧠 Memory available, system view: the free percentage reported by `memory_pressure`
  - 🌡️ Thermals & throttling: `CPU_Speed_Limit` from `pmset -g therm`; below 100 means the CPU is being heat-throttled
- **Memory composition**: a five-segment bar from `vm_stat` — Apps (anonymous), file cache, wired, compressed, free, in GB
- **Top 5 by CPU**: live sample with owner and memory usage

### 🧩 Services

- Live instance counts for both piling-up services with three-state badges: **≤4 OK (green) · 5–10 High (orange) · >10 Piled up (red)**
- Each service is labeled with its framework and its real purpose — no "click to speed up" scare copy

### 📋 Processes

- A **top 18 by CPU** table: PID, process name, **owner**, CPU %, memory MB
- The owner column is a highlight: processes are attributed by executable path to the app or system component they belong to (e.g. `/Applications/…` maps to that app, `mdworker` to Spotlight indexing, `WindowServer` to SkyLight display composition)
- **Rosetta warnings**: binaries under `/Applications` are inspected with `lipo -info`; apps shipping only an x86_64 slice — running translated on Apple silicon — are listed separately

### 🕘 Activity

Every cleanup, 6-second recheck and health run is recorded with timestamps and before/after numbers (instances ended, MB freed, total process count change), so you can tell whether a cleanup worked and whether a rebound is normal.

### 🔎 Sources

Every metric's provenance is spelled out in-app: which command, which kernel/framework subsystem (see the Data sources table below). No third-party data anywhere.

### ⚙️ Settings

- 🎨 **Theme**: System / Light / Dark, applied instantly
- 🌐 **Language**: 中文 / English, switched live across the whole UI
- 🧹 **Clean once now** (⌘K)
- 🔁 **Persistent guard**: checks every minute and only auto-cleans when the pile exceeds 4 — silent otherwise
- 🚀 **Launch at login**: registered through `SMAppService`, kept in two-way sync with System Settings → General → Login Items; if macOS requires approval, the app tells you to allow it there
- 🪟 **Hide on window close**: the red button hides the window while monitoring continues in the background; click the Dock icon to bring it back

### 🛡️ Menu bar

- A persistent shield template icon (SVG vector, `isTemplate`, adapts to light/dark menu bars automatically)
- Menu: Open panel, Refresh now, Clean now, Quit

---

## 🧹 How cleanup works

Cleanup is not a single blind `pkill` — it is designed around launchd's on-demand respawn behavior:

1. Collect once: count both services' instances and their total RSS
2. **Two passes**: `pkill` both services, wait 0.6s, sweep again — launchd respawns them within ~0.7s, so a single pass only *looks* clean
3. Collect again and report: instances ended, memory freed (MB), total process count before/after, elapsed time
4. **Recheck after 6 seconds**: collect once more, write the rebound count back into the result and the Activity log, explicitly noting that on-demand respawn is normal
5. With Persistent guard on, step 1–4 repeat silently every minute whenever the pile exceeds 4

Cleanup is strictly limited to those two kinds of system child processes. No user app and no other system process is ever ended.

---

## 🔬 Data sources

All metrics come from a single collection pass (`Collector.collect()` in `Metrics.swift` assembles one shell script and parses its sections):

| Metric | Command / API | Subsystem |
|---|---|---|
| Model, chip, RAM, cores | `sysctl hw.model / machdep.cpu.brand_string / hw.memsize / hw.ncpu` | Kernel sysctl |
| OS version | `sw_vers -productVersion` | — |
| Load averages | `sysctl vm.loadavg`, `uptime` | XNU scheduler |
| Swap usage | `sysctl vm.swapusage` | XNU virtual memory |
| Available memory % | `memory_pressure` | kern.memorystatus / jetsam |
| Memory composition | `vm_stat` (page size from `hw.pagesize`) | Mach `host_statistics64` |
| Process table & memory | `ps -axo pid,rss,comm` | BSD process table |
| CPU usage | `top -l 2`, double sample | `host_processor_info` / `task_info` |
| Thermal throttling | `pmset -g therm` | thermalmonitord + powerd |
| Piled-up service counts | `pgrep -f SetStoreUpdateService` / `MTLCompilerService` | — |
| Rosetta detection | `lipo -info` on `/Applications` binaries | Mach-O slices |

---

## 🔒 Privacy

- 🚫 No networking: the app contains no network code at all; collection uses local commands only
- 🚫 No uploads, no analytics, no log files (the Activity log lives in memory and is gone when the app quits)
- 🚫 No permission prompts: it reads no user files, and cleanup only ends processes

---

## 💻 Requirements

- macOS 14.0 or later
- Apple silicon (the build script targets `arm64-apple-macosx14.0`)
- Xcode Command Line Tools (for `swiftc`) to build

---

## 🔨 Build & run

There is no Xcode project — the script compiles the sources with `swiftc` and assembles the `.app` directly:

```bash
git clone https://github.com/jxssz/MacGuard.git
cd MacGuard
./build.sh
open "进程守护.app"
```

What `build.sh` does:

1. Compiles the four source files (`MacGuardApp.swift`, `Metrics.swift`, `Monitor.swift`, `ContentView.swift`) with `swiftc -O`
2. Assembles the standard `进程守护.app` bundle layout and generates `Info.plist` (bundle ID `local.jinxiao.processguard`, version 1.0, `LSUIElement` menu-bar app)
3. Copies in `AppIcon.icns` and `menubar-icon.svg`
4. Ad-hoc signs the bundle (`codesign --sign -`)

> ⚠️ Ad-hoc signing means Gatekeeper may block the first launch — right-click → Open in Finder. This is not a notarized/App Store build.

---

## ⌨️ Usage notes

- Shortcuts: **⌘R** refresh now, **⌘K** clean once now
- Single-instance guard: launching a second copy activates the existing window and exits, so you never run two
- New to swap? The Overview pane explains it in plain words. For a health verdict, the three health-check lights are enough.

### Command-line debug arguments

Launch with arguments to open a specific pane or state (mainly for debugging and screenshots):

| Argument | Effect |
|---|---|
| `--pane-services` / `--pane-processes` / `--pane-logs` / `--pane-settings` / `--pane-sources` | Open that pane on launch |
| `--autoclean` | Run one cleanup 1.2s after launch |
| `--lang-en` | Launch with the English UI |
| `--light` / `--dark` | Force Light / Dark theme |
| `--collapsed` | Launch with the sidebar collapsed |

---

## 🗂️ Project structure

| File | Role |
|---|---|
| `MacGuardApp.swift` | Entry point: `@main`, menu-bar icon loading (SVG template), single-instance guard, menu-bar menu, About dialog |
| `Metrics.swift` | Data layer: `Shell` command runner, `Snapshot` model, `Collector` collection & parsing, process-owner attribution |
| `Monitor.swift` | State layer: the `Monitor` object — refresh timer, cleanup flow, persistent guard, login-item registration, theme/language/background settings state, activity log and toasts |
| `ContentView.swift` | UI layer: sidebar and six panes (Overview / Services / Processes / Activity / Sources / Settings), memory composition bar, health-report sheet |
| `build.sh` | Compile + assemble `.app` + ad-hoc signing |
| `AppIcon.icns` | App icon |
| `menubar-icon.svg` | Menu-bar vector template icon (tight canvas, no padding, shown at 15×18pt) |
| `docs/assets/logo.svg` | Logo used in this README |
| `docs/assets/banner.svg` | Banner at the top of this README |
| `makeicon.swift` | Icon-making helper (not part of the app build) |
| `maskicon.swift` | Icon-cropping helper (not part of the app build) |
| `ICON_REPLACEMENT_REPORT.md` | Delivery report of one icon replacement |

---

## ❓ FAQ

### Why is my Mac's fan so loud and the body overheating?

One common cause is piled-up system processes: as they accumulate, memory fills up, the system starts swapping and compressing memory, CPU and memory pressure climb together — and you get heat, loud fans, thermal throttling and stutter. Open Process Guard's Services pane: if the two services are flagged red, that's your culprit. Clean once, or enable Persistent guard.

### What is MTLCompilerService? Why are there so many of them?

It is Metal's GPU shader compilation service, shared by WindowServer, browsers and everything that draws with the GPU. The catch: it spawns a new process per connection and never reclaims it, so dozens pile up over time. One is harmless; a pile is a burden. Killing the pile is safe — macOS respawns it on demand.

### What is SetStoreUpdateService? Can I kill it?

It is the CascadeSets / Biome semantic indexing service behind Spotlight semantic search and Siri suggestions — same spawn-per-connection, never-reclaimed pattern. Yes, you can kill the piled-up instances: the service itself is restarted by the system on demand, and no index files are deleted.

### My Mac's memory is almost full and swap usage is high — what can I do?

Start with the three health checks on Process Guard's Overview pane: swap above 0 means RAM already ran out and spilled to disk. Besides quitting heavy apps, check for invisible system-process pile-ups — they are not in your open-apps list, so quitting apps never touches them.

### The processes came back after cleanup — did it fail?

No. launchd respawns both services on demand whenever something connects; that is normal. Process Guard fights the *runaway pile-up*: bringing the count from dozens back to single digits and keeping it low — not holding it at zero forever. Persistent guard patrols every minute and cleans automatically over the threshold.

### Will cleanup kill other processes or delete my files?

No. Cleanup is strictly limited to `SetStoreUpdateService` and `MTLCompilerService` child processes. It never ends user apps, never deletes files, never changes system settings, and runs fully on-device with no networking and no uploads.

---

## ⚠️ Known limitations

- **Rebound after cleanup is normal**: both services are respawned on demand; cleanup keeps the pile low, it does not disable the services. For a permanently low count, enable Persistent guard
- **Apple silicon only**: the build target is hard-coded to arm64; Intel machines need the `-target` in `build.sh` adjusted
- **Health-script entry** (`Monitor.runScript()`) currently points at a script path on the author's own machine and is unavailable elsewhere — a personal feature yet to be factored out

---

## 📄 License

Released under the [MIT License](LICENSE).

---

<div align="center">

**Process Guard** — collected on-device, guarded on-device.

Author's blog: [行不由径 (Xing Bu You Jing)](https://blog.jxihub.cn) — firsthand notes on AI tools, indie development and self-hosting (in Chinese).

</div>

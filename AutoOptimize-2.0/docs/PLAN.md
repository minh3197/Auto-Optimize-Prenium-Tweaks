# 🗓️ Auto Optimize — Long-Term Plan

> by **minh3197** · © minh3197
>
> One theme per release. No feature dumps. Every version must pass its
> test gate before the next one starts.

## Principles

1. **Stability before features.** A version is done when it is tested on
   real Windows, not when the code is written.
2. **One theme per release.** Small, reviewable changes with a clear story.
3. **Dangerous stays dangerous.** Locked, manual-only, restore-point
   mandatory — forever.
4. **Measure on real hardware.** Use a reproducible method when
   reporting results.
5. **The author sets the pace.** minh3197 approves each release before
   anything is merged or published.

## Release train

### ✅ 2.0 — Foundation (done)
761 tweaks at 2.1.0.1 on branch `upgrade/auto-optimize-2.0`
(`main` not merged; the newer GUI content batch is still local),
locked Dangerous (Advanced) category, mandatory verified
System Restore Point, backup manifest + undo, dark/light GUI, EN catalog.

### ✅ 2.1 — Trust & tools (done, awaiting real-Windows test)
Already-applied detection, conflict detection, risk filter, export/import
selection, EN/VI toggle, benchmark snapshot, startup manager, DNS picker,
Restore Point manager, update checker, CLI mode.

### 🔴 2.1.x — Stabilize (next, no new features)
- [ ] Windows 10 + 11 VM test matrix, profile by profile
- [ ] CI moved to repository root, green on every push
- [ ] Real screenshots in README
- [ ] Fix bugs found in testing, then merge and tag the release
- **Gate:** matrix passes → only then start 2.2

### 🖱️ 2.2 — Input & interface
- Mouse/keyboard latency tweaks (double-click speed, raw sensitivity,
  scroll, pointer effects, keyboard repeat levels)
- Sidebar navigation like Facebook Settings: Overview, Profiles, Gaming,
  Input, Wi-Fi & Network, Visual & UI, Privacy, Services, App removal,
  Dangerous, Tools
- Windows UI tweaks (taskbar, Explorer, effects, clock seconds, alignment)
- **Gate:** GUI tested at 100%/125%/150% DPI, dark + light, EN + VI

### 📶 2.3 — Wi-Fi & network
- Wi-Fi tweaks with safe/dangerous split (offload settings, TCP globals —
  each with before-state capture and undo)
- Ping/jitter test tool (gateway, Cloudflare, Google)
- DNS picker improvements from real-world feedback
- **Gate:** network tweaks verified to restore exactly on undo

### 🎮 2.4 — Game / Work profiles & RAM-heavy apps
- Game Session and Work Focus service profiles
- Per-app optimization for built-in RAM-heavy apps (Edge, Teams, OneDrive,
  Widgets, Search, Xbox, Store)
- RAM analyzer: top processes by memory, read-only
- **Gate:** profiles contain no conflicts and no Dangerous tweaks

### 🧠 2.5 — Smart features
- Smart Scan + Cache report: hardware-aware profile
  recommendation and read-only cache size report, emoji console output
- Smart Scan: hardware-aware recommendations with reasons, never auto-apply
- Focus Session + Storage health: temporary quiet
  mode with exact state restore; read-only disk health/TRIM report
- Health score: read-only 0-100 reference indicator
  with explainable deductions
- Cache cleanup with size preview + confirmation:
  user-scoped caches only, disclaimer before deleting
- **Gate:** recommendations reviewed against at least three machine types
  (desktop, laptop, low-RAM)

### 🎛️ 2.6 — GPU / CPU / RAM branches
- Hardware detection first: NVIDIA (discrete), AMD (integrated + discrete),
  Intel (integrated + Arc), unknown/VM fallback to generic tweaks only
- Per-branch GPU optimization, CPU burden reduction, RAM pressure discipline
- Full specification: `docs/PROMPT-GPU-CPU-RAM.md`
- **Gate:** detection + apply/undo verified per branch on real machines

### 🚀 3.0 — Packaging & public release
- Portable EXE + auditable PowerShell source
- Code signing, signed tweak catalog
- Full EN/VI localization including tweak descriptions
- GitHub Release with ZIP, checksums, screenshots, benchmark report

## Cadence

- Work in small batches; review before pushing anything user-facing.
- Each release: changelog, screenshots, test notes, known limitations.
- Ideas go into this plan first — they earn a version slot, not a same-day
  commit.

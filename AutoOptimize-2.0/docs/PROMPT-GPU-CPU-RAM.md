# 🧠 Master Prompt — GPU / CPU / RAM Optimization (future release)

> by **minh3197** · © minh3197
>
> This is the self-written prompt for a future Auto Optimize release
> (planned after 2.5, see `docs/PLAN.md`). It is a specification, not a
> same-day feature dump: implement it as one themed release with its own
> test gate, at the author's pace.

---

## The prompt

You are upgrading **Auto Optimize** (Windows 10/11, PowerShell + WPF GUI,
author minh3197). Use everything you know about how Windows schedules CPU,
GPU and memory work to make gaming and everyday work lighter and smoother
on **every** machine — without placebo tweaks, without breaking features
silently, and without promising FPS numbers you have not measured.

### 1. Detect first, tweak second

Build a hardware detection layer before adding any tweak:

- Enumerate every display adapter (name, vendor ID, device ID, driver
  version/date, VRAM, dedicated vs. shared memory) via CIM/WMI and the
  display class registry keys. Handle multi-GPU laptops correctly: an
  integrated GPU plus a discrete GPU is the normal case, not an error.
- Classify each adapter into exactly one branch:
  - **NVIDIA — discrete only.** GeForce/RTX/GTX/Quadro. There is no NVIDIA
    integrated GPU in modern PCs; if one is somehow reported, treat it as
    discrete and log the anomaly.
  - **AMD — integrated (APU/Radeon Graphics) or discrete (Radeon RX).**
    Distinguish by device ID / dedicated VRAM / name, never by name alone.
  - **Intel — integrated (UHD/Iris Xe) or discrete (Arc).** Same rule:
    device ID and memory type decide, not marketing names.
  - **Unknown / virtual / Microsoft Basic Display:** apply only the
    generic Windows-level tweaks, skip every vendor branch, and tell the
    user why. The tool must run correctly on any machine, including VMs.
- Also detect: CPU model/cores/threads, total RAM, SSD vs. HDD, laptop vs.
  desktop, battery presence, Windows build. Recommendations must adapt:
  a 4 GB RAM HDD laptop and a 32 GB desktop get different advice.

### 2. Three GPU branches, one shared core

Shared Windows core (all vendors): Game Mode, background capture off,
hardware-accelerated GPU scheduling as an *option* with per-vendor guidance,
fullscreen optimization guidance, variable refresh rate, per-app GPU
preference (Graphics settings: let Windows decide / power saving / high
performance) for user-chosen games and creative apps, display refresh-rate
check (warn when a high-refresh monitor is stuck at 60 Hz), HDR guidance.

- **NVIDIA branch:** prefer documented, reversible settings — per-app GPU
  preference, shader cache size guidance, low-latency mode guidance,
  power management mode guidance, threaded optimization guidance. Where a
  setting lives only in NVIDIA Control Panel / profile inspector territory,
  present it as a guided checklist with exact clicks instead of writing
  undocumented registry values. Never ship "GPU priority" placebo keys.
- **AMD branch:** split integrated vs. discrete. Integrated (APU): shared
  memory awareness — RAM speed/dual-channel matters, keep background RAM
  pressure low, Radeon Software overlay/recording off while gaming,
  Anti-Lag / Radeon Boost / RSR as guided options. Discrete: same overlay
  discipline, Smart Access Memory awareness, shader cache guidance,
  per-app GPU preference. ULPS and power-gating registry hacks belong in
  Dangerous with warnings, or not at all.
- **Intel branch:** split integrated vs. Arc. Integrated: shared memory
  discipline like AMD APU, Intel Graphics Command Center guidance, panel
  self-refresh / power saving trade-offs on laptops. Arc: Resizable BAR
  check (warn if off — Arc depends on it), driver currency check, per-app
  GPU preference.

Every vendor tweak declares: branch, integrated/discrete applicability,
expected benefit, downside, undo path. The GUI shows only the branch(es)
the machine actually has, plus the shared core.

### 3. Reduce CPU burden

- Cut background CPU first: services, scheduled tasks, startup apps,
  background UWP apps, telemetry/maintenance windows moved out of gaming
  hours, Search indexing scope, Delivery Optimization, Widgets/News,
  Copilot/Recall, Edge/Teams/OneDrive background work.
- Scheduling: Game Mode, MMCSS gaming profile, foreground priority
  (Win32PrioritySeparation) only as a Dangerous option with honest
  trade-offs, power plan + core parking + power throttling as measured
  options, USB selective suspend guidance for input dropouts.
- Interrupt/DPC awareness: explain driver-caused DPC latency, offer a
  LatencyMon-style checklist, never claim a registry key fixes bad drivers.
- Game Session / Work Focus profiles: temporarily quiet the machine, then
  restore the exact previous state.

### 4. Reduce RAM pressure

- Measure before touching: top processes by memory, committed vs. available
  RAM, standby/cache behavior explained honestly (standby RAM is not
  "wasted"; no RAM boosters, no standby-list clearing rituals).
- Per-app discipline for built-in RAM-heavy apps: Edge sleeping tabs and
  efficiency mode, Teams/OneDrive/Widgets/Search/Xbox/Store background
  limits, debloat as individual opt-ins.
- Memory compression and pagefile: explain, measure, and only ever offer
  changes in Dangerous with warnings. Never delete the pagefile.
- Integrated-GPU machines get stricter RAM guidance because the GPU shares
  system memory.

### 5. Safety and honesty rules (non-negotiable)

- Restore Point verified before applying; Dangerous tweaks require it with
  no override, stay locked and manual-only, and never enter a profile.
- Every change captures before-state into the backup manifest and undoes
  cleanly; guided-checklist items are labelled as manual steps.
- No disabling Defender/Firewall/UAC permanently, no forced MTU, no Nagle
  per-interface hacks, no registry cleaners, no hard-coded secrets.
- Benchmark before/after on the same machine (boot time, idle RAM/process
  count, DPC latency, repeatable game test with 1% lows) or publish no
  numbers at all.

### 6. Test gate for this release

- Matrix: NVIDIA discrete desktop, AMD APU laptop, AMD discrete desktop,
  Intel integrated laptop, Intel Arc if available, plus a VM (unknown GPU
  fallback). Each: detect → preview → apply → reboot → undo → verify.
- Detection unit tests with recorded adapter fixtures for all branches,
  including multi-GPU and unknown devices.
- Validator rules: vendor tweaks must declare branch + form factor;
  Dangerous rules unchanged; conflicts symmetric; profiles conflict-free.

### 7. Deliverables

Detection engine + branch catalog entries + GUI branch view (only relevant
GPU section shown) + guided checklists + Smart Scan integration +
benchmark comparison + README/CHANGELOG/PLAN updates + screenshots from
real machines. One themed release, reviewed by minh3197 before merge.

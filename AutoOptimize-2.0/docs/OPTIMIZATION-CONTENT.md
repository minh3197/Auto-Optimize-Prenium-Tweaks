# 🔍 Optimization Content Backlog

> by **minh3197** · © minh3197
>
> More things Auto Optimize can optimize beyond registry tweaks. Each item
> earns a release slot in `docs/PLAN.md`; nothing here is a same-day dump.
> Rule for every item: detect → explain → preview → apply → undo, with a
> verified Restore Point before system changes. No placebo, no fake numbers.

## 🖥️ Display & GPU content
- Refresh-rate audit: warn when a 144/165/240 Hz monitor runs at 60 Hz
- Resolution scaling check: native vs. scaled, per-monitor DPI sanity
- HDR on/off guidance per game vs. desktop, Auto HDR, SDR brightness
- Variable refresh rate (G-Sync/FreeSync) detection and guidance
- Color profile (ICC) backup/restore, night light schedule
- Multi-monitor: mixed refresh rates, GPU assignment per display
- Shader cache cleanup (DirectX/NVIDIA/AMD/Intel) with size report
- DirectX / VC++ redistributables / .NET runtime inventory and repair links

## 🔊 Audio content
- Exclusive mode, sample rate/bit depth sanity per device
- Audio enhancements off for gaming, spatial sound guidance
- Microphone noise suppression, communications ducking off
- Default device per app (game vs. Discord vs. browser)
- Bluetooth audio codec/latency guidance

## 🖱️ Peripherals content
- Mouse polling rate guidance, DPI stages, angle snapping off
- Keyboard NKRO, repeat rate/delay profiles for gaming vs. typing
- Controller: wired vs. Bluetooth latency, Xbox Accessories firmware check
- USB port audit: hub overload, selective suspend per device
- Monitor OSD checklist: overdrive, low-latency mode, black equalizer

## 🌐 Network content
- Ethernet vs. Wi-Fi decision helper with measured ping/jitter
- Wi-Fi band/channel scan, 2.4 vs. 5 vs. 6 GHz guidance
- Router placement/DNS benchmark already planned; add MTU *detection*
  (measure only, never force), bufferbloat test guidance
- Game server ping matrix for popular titles/regions
- Adapter driver currency check, offload settings with undo

## 💾 Storage content
- SSD health (SMART/NVMe), TRIM status, free-space guardrails
- Largest folders/apps report, duplicate-file finder (report only)
- Temp/cache cleanup with size preview: Windows Update cache, Delivery
  Optimization cache, thumbnail/icon caches, crash dumps, shader caches
- Pagefile sizing guidance by RAM (Dangerous-gated changes only)
- Storage Sense configuration, OneDrive Files On-Demand guidance
- Game library move helper (Steam/Xbox/Epic) to faster SSD

## 🌡️ Thermal & power content
- CPU/GPU temperature and throttling readout with plain-language advice
- Fan curve / dust / repaste checklist when throttling is detected
- Laptop: battery health, charge limit, plugged-in gaming profile
- Power plan per scenario: Game / Work / Battery with exact restore
- Wake timers and wake sources audit ("why did my PC wake up?")

## 🎮 Game-specific content
- Per-game profile: GPU preference, fullscreen optimization, DPI scaling,
  compatibility flags, priority — saved per executable
- Popular titles checklists (Valorant, CS2, LoL, Fortnite, Minecraft,
  Roblox, GTA V, FC/EA Sports) with in-game settings that matter
- Capture/streaming: OBS NVENC/AMF/QSV guidance, encoder load balance
- Anti-cheat compatibility warnings for aggressive tweaks

## 💼 Work & creator content
- Browser: tab sleeping, extension audit, hardware acceleration guidance
- Office/Teams/Zoom/Slack background discipline, camera/mic defaults
- Adobe/DaVinci/Blender: cache disk, GPU acceleration, scratch disks
- Developer: WSL2 memory cap (.wslconfig), Docker resource limits,
  Windows Terminal, PowerShell profile startup time, Git/Node caches,
  antivirus exclusions for build folders (guided, security-noted)
- Virtualization: Hyper-V/VMware/VirtualBox coexistence guidance

## 🧠 Memory content
- Top RAM processes with "safe to close?" explanations
- Startup impact report with delay/impact measured, not guessed
- Browser tab/session restore cost, extension memory report
- Integrated-GPU shared-memory guidance (dual-channel RAM matters)

## 🔐 Security-with-performance content
- Defender: scan schedule out of gaming hours, exclusions guidance
- SmartScreen/Core Isolation (HVCI) performance trade-off explained,
  Dangerous-gated only, never silently disabled
- Driver signature and outdated-driver report
- Optional Windows features audit (Hyper-V, WSL, Sandbox, Media features)

## ♿ Accessibility & comfort content
- Text scaling, cursor size/color, caret browsing, focus highlight
- Night light + dark mode schedule, blue-light guidance
- Keyboard/mouse accessibility prompts that interrupt games

## 🛟 Safety content
- Backup health check: Restore Points, File History, OneDrive, image backup
- "Undo everything" panic button restoring the oldest backup manifest
- Export a full system report (HTML) for support/sharing, secrets redacted
- Pre-flight check before big Windows updates: space, drivers, restore point

## 📊 Measurement content
- Repeatable benchmark suite: boot, idle RAM/CPU, DPC latency, disk,
  network ping/jitter, game FPS + 1% lows with CapFrameX-style import
- Before/after comparison report generated automatically per session
- Long-term health score trend, clearly labelled as a reference indicator

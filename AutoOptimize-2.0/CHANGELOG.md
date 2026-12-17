# Changelog

All notable changes to Auto Optimize are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.1.0.1] - Unreleased

### GUI content update (local, unreleased)

- Harmonized purple palette across dark/light modes: deep plum
  background/sidebar/console, one violet primary color for selected
  navigation, pills, toggles and Apply actions, lavender accents and
  borders, muted orchid/indigo glows, violet-to-lavender progress
  gradient, consistent hover/pressed edges, and theme-aware muted
  warning/Dangerous/risk colors with readable contrast.

- Time-of-day greeting on app opening: the Dashboard header greets by
  local hour (morning/midday/afternoon/evening/night, EN/VI) with a
  matching icon and localized date line; the console logs the greeting
  at startup, and the app now opens on the Dashboard.

- Real Dashboard view (Health Score visual, system cards, selected/applied
  counts, profile cards, quick actions, recent activity), selected-tweaks
  tray with risk counts and conflict indicator, expandable tweak-card
  details, Utilities/Cleaner tool grid, and a Settings view (theme,
  language, animation toggle, console visibility/height). Fully localized
  EN/VI; no About section.

### Overnight batch (pushed to `upgrade/auto-optimize-2.0` 2026-12-14; version stays 2.1.0.1)

- **Catalog expansion to 761 tweaks** (+64 quality batch): Game DVR
  capture, input/accessibility, Explorer/Shell, Edge/Office background
  and security policies, Defender PUA/scan-CPU/cloud-block controls,
  SmartScreen/UAC hardening, PowerShell/process auditing, Disk Cleanup
  profile flags, 8 more services and 8 scheduled tasks. Every new tweak
  ships with English and Vietnamese name/description (761/761
  translated, 0 missing). Profiles: Safe 24, Balanced 162, Gaming 72,
  Lightweight 411; 238 tweaks are manual-only; Dangerous stays 64;
  53 conflict pairs. Pushed to `upgrade/auto-optimize-2.0` on
  2026-12-14 (`main` not merged); not yet tested on real Windows.
- **Health score** (`Get-AOHealthScore`): read-only 0-100 reference
  indicator with explainable deductions. GUI button and CLI
  `-HealthScore`.
- **Cache cleanup** (`Get-AOCacheCleanupPreview` /
  `Invoke-AOCacheCleanup`): size preview, liability disclaimer and
  confirmation before deleting only user-scoped caches (user
  temp/crash dumps older than 7 days, DirectX shader cache,
  thumbnail/icon cache files); locked files are skipped and system
  caches are never deleted. GUI button and CLI
  `-CacheCleanupPreview` (preview only).

- Language modes are now 100% English and 100% Vietnamese: sidebar, pills, profiles, search, cards, categories, dialogs, main console logs, and Vietnamese `nameVi`/`descriptionVi` for all 697 tweaks (Dangerous descriptions start with `CẢNH BÁO:`).

- 697 tweaks, Focus Session, Storage health.
- Glass/blur GUI refresh: blurred purple glows, translucent sidebar/cards/console, card hover lift, smooth toggles and section transitions.
- Sparkle-style purple GUI, Dangerous at the bottom of Tweaks, disclaimer
  on any Apply.

## [2.1.0] - Unreleased

### Added

- **Catalog expansion to 697 tweaks** (+60 local batch): input/shell/visual,
  Explorer, settings-sync and update active-hours controls, network
  (SMB/DNS/TCP), 14 more services, 8 scheduled tasks, 6 Appx removals and
  4 more locked Dangerous entries (64 total). Profiles: Safe 22,
  Balanced 148, Gaming 69, Lightweight 389; 206 tweaks are manual-only.
  Prepared locally; not yet tested on real Windows.
- **Focus Session** (`Start-AOFocusSession` / `Stop-AOFocusSession`):
  temporary quiet mode with disclaimer, verified Restore Point first,
  prior values (including missing values) saved to a session file and
  restored exactly on stop.
- **Storage health** (`Get-AOStorageHealth`): read-only physical-disk
  health/media/bus, wear/temperature/power-on hours when exposed,
  logical free space and TRIM status.
- **Catalog expansion to 637 tweaks** (+169 in the latest local batch,
  still version 2.1.0): input, shell/visual, Explorer navigation-pane
  cleanup, privacy, Edge/Office background controls, network, power
  settings (wake timers, display/sleep timeouts, CPU min/max state,
  cooling policy, lid close, disk/WLAN power), Auto HDR/VRR, 29 more
  services, 24 scheduled tasks, 22 Appx removals and 8 more locked
  Dangerous entries (60 total). Profiles: Safe 19,
  Balanced 137, Gaming 62,
  Lightweight 354; 190 tweaks are manual-only.
  Power-setting allowlist extended in engine and validator (values are
  percent, enum, or seconds). Prepared locally; not yet tested on real
  Windows and not yet pushed to GitHub.
- **Smart Scan** (`Get-AOSmartScan`): hardware-aware profile
  recommendation with reasons and suggested tweak ids; selects the
  profile for review, never auto-applies, never recommends Dangerous.
- **Cache report** (`Get-AOCacheReport`): read-only size report for
  temp, Windows Update, Delivery Optimization, thumbnail/icon,
  crash-dump and DirectX/NVIDIA/AMD/Intel shader caches.
- **Catalog expansion to 468 tweaks** (+188, still version 2.1.0): input
  latency, shell/visual, Explorer, privacy consent defaults, network,
  32 more services, 22 scheduled tasks, Edge/Office background controls,
  15 more Appx removals and 18 more locked Dangerous entries (52 total).
  Profiles: Safe 18, Balanced 109, Gaming 48, Lightweight 252; 152 tweaks
  are manual-only. Prepared locally; not yet tested on real Windows.
- **Already-applied detection** (`Get-AOTweakState`): Applied /
  PartiallyApplied / NotApplied / Unknown per tweak, shown as ✓ / ◐
  badges in the GUI after **Refresh state**.
- **Conflict detection:** catalog `conflicts` field (29 symmetric pairs),
  GUI warnings on selection, engine refuses conflicting applies and
  warns on dry-run. Gaming now selects Ultimate Performance only, and
  the Copilot/Cortana app removals are manual-only, so no profile
  contains a conflict pair (Safe 18, Balanced 109, Gaming 48, Lightweight 252).
- **Risk filter** (All/Low/Medium/High) combined with search.
- **Export/import selection** JSON from the GUI and CLI; unknown ids are
  skipped with a log line, imported Dangerous tweaks stay locked.
- **English/Vietnamese GUI toggle** (tweak names/descriptions remain
  English from the catalog).
- **Benchmark snapshots** (`Get-AOBenchmarkSnapshot` /
  `Save-AOBenchmarkSnapshot`) under
  `%ProgramData%\AutoOptimize\Benchmarks\` with delta vs. previous.
- **Startup manager** over Run keys + StartupApproved flags, reversible,
  restore point before changes.
- **DNS picker** with latency test (Cloudflare/Google/Quad9/current/
  gateway), manifest backup of previous DNS, reset to Automatic.
- **Restore Point manager** dialog (list/create/open System Restore).
- **Notify-only update checker** against GitHub Releases.
- **CLI mode** (`src/AutoOptimize.CLI.ps1`): profile/tweak selection,
  preview/apply, import/export, state listing, benchmark, update check;
  Dangerous tweaks require `-IUnderstandDangerous`.

## [2.0.0] - Unreleased

Version 2.0.0 is a clean-room rewrite. It was written from scratch based on
the publicly described behavior of version 1.0; no original code was copied.
See [docs/AUDIT-1.0.md](docs/AUDIT-1.0.md) for the full audit of which 1.0
tweak groups were kept, reworked, or removed, and why.

### Added

- **191-tweak catalog** (up from 65): more shell/Explorer/visual cleanup,
  input tuning, privacy and Edge toggles, 24 individually selectable
  services, 13 scheduled tasks and 37 per-app debloat entries.
  Profiles: Safe 15, Balanced 58, Gaming 25, Lightweight 97.
- **☠️ Dangerous (Advanced) category:** 34 high-risk, manual-only tweaks
  (timer/BCD, priority, power-setting, memory-management, update-deferral
  and feature-breaking service tweaks), collapsed and locked in the GUI
  until an explicit acknowledgement; unticking it clears the selection.
  The engine makes a verified restore point absolutely mandatory when
  any Dangerous tweak is selected, ignoring the no-restore-point override.
- **Richer GUI icons:** emoji for profiles, categories, risk levels and
  action buttons, keeping the author credit, copyright footer and
  dark/light mode toggle.
- **New allowlisted action types:** `powerSetting` (core parking, USB
  selective suspend, PCIe link state) and `bcdedit`
  (`disabledynamictick`, `useplatformclock` only), plus
  `disableMemoryCompression` and `disableReservedStorage` commands —
  all with before-state capture and manifest rollback.

- **Graphical interface** (WPF, English) launched by
  `Launch-Auto-Optimize.bat`, which self-elevates to administrator before
  starting the GUI.
- **Declarative tweak catalog** (`src/tweaks.json`) consumed by the engine
  (`src/AutoOptimize.psm1`); every tweak is data, not hard-coded script
  logic, so it can be reviewed, searched, and validated statically.
- **Profiles:** Safe, Balanced, Gaming, and Lightweight, as adjustable
  starting points rather than all-or-nothing scripts.
- **Tweak search** in the GUI to find individual tweaks by name or category.
- **Preview (dry-run) mode** that lists every planned change without
  modifying the system.
- **Mandatory System Restore Point** before applying changes; if creation
  fails, applying is aborted.
- **Backup manifest** per apply session under
  `%ProgramData%\AutoOptimize\Backups\<timestamp>\`, recording previous
  values for rollback.
- **Rollback** from a chosen backup manifest.
- **Session logging** of what was previewed, applied, skipped, or failed.
- **Optional maintenance actions** (SFC / DISM) as separate, explicit
  operations, never bundled into a profile apply.
- **Static tests and Windows CI:** catalog validation
  (`tests/validate_catalog.py`), Pester tests where present, and a GitHub
  Actions workflow (`.github/workflows/windows-ci.yml`) that parses the
  PowerShell sources and validates the JSON catalog on Windows. CI never
  applies tweaks. See [docs/TESTING.md](docs/TESTING.md).
- **Documentation:** README, this changelog, the 1.0 audit
  (`docs/AUDIT-1.0.md`), and testing notes (`docs/TESTING.md`).

### Changed

- Safe tweaks carried over in reworked, reversible form: Game Mode,
  background capture off, power plan selection, optional HAGS, visual
  effects, advertising / suggestions / basic telemetry toggles, Widgets and
  Search highlights off, Storage Sense, temporary-file cleanup limited to
  files older than 7 days, and DNS cache flush.
- Services are now **individual opt-ins** instead of bulk disabling.
- Appx debloat is now **per-app selection** instead of bulk removal.
- Hibernation disable is an explicit opt-in with a warning (it also removes
  Fast Startup and hibernate), never a default.
- Effects are described as machine-dependent.

### Removed

The following categories from 1.0 were deliberately **not** carried over.
Rationale for each is in [docs/AUDIT-1.0.md](docs/AUDIT-1.0.md).

- Disabling Windows Defender, the Windows Firewall, UAC, or Windows Update.
- Forced MTU values and bulk disabling of RSS. (HPET/dynamic-tick,
  IPv6-off and core-parking tweaks now exist only as locked,
  manual-only Dangerous entries with mandatory restore point.)
- Per-interface Nagle (`TcpAckFrequency` / `TCPNoDelay`) hacks.
- Deleting or disabling the pagefile.
- Registry cleaners and "RAM booster" / memory-trimming features.
- Nagle's algorithm and GPU-priority "placebo" registry tweaks.
- Any hard-coded password or embedded credential (none exists in 2.0.0).

### Security

- No hard-coded passwords or secrets anywhere in the codebase.
- Applying changes is impossible without a successful System Restore Point
  and a written backup manifest; for Dangerous tweaks the restore point
  cannot be overridden at all.
- Defender, the firewall and UAC are never disabled, and the pagefile is
  never deleted, in any category including Dangerous. Dangerous update
  deferral is the one deliberate security trade-off and is labelled as
  such.

# ⚡ Auto Optimize 2.1.0.1 🚀

<p align="center">
  <img alt="Windows 10" src="https://img.shields.io/badge/Windows-10-0078D6?logo=windows&logoColor=white">
  <img alt="Windows 11" src="https://img.shields.io/badge/Windows-11-0078D6?logo=windows11&logoColor=white">
  <img alt="PowerShell" src="https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white">
  <img alt="Version" src="https://img.shields.io/badge/version-2.1.0.1-2ea44f">
  <img alt="Restore Point" src="https://img.shields.io/badge/System%20Restore%20Point-mandatory-orange">
</p>

🪟 **Make Windows feel lighter.** 🎮 **Keep gaming smooth.** 🛡️ **Stay protected while you tweak.**

<p align="center"><sub>by <b>minh3197</b> · © minh3197</sub></p>


✨ A clean-room rewrite of the Auto Optimize tweak tool for Windows 10 and
Windows 11, with a graphical interface, reversible changes, and safety
guardrails first.

Auto Optimize applies **761 tweaks** from a declarative catalog
(`src/tweaks.json`): Game Mode and input latency, power plans, visual
effects, Explorer/shell cleanup, advertising and suggestion toggles,
privacy and telemetry controls, Edge background features, individually
selected services and scheduled tasks, per-app debloat (Appx), Storage
Sense, old temporary-file cleanup, and DNS cache flushing. Every change
can be previewed before it is applied and is recorded so it can be
rolled back. A separate locked **☠️ Dangerous (Advanced)** section holds
64 high-risk tweaks for advanced users only (see below).

> See the **Limitations** section below and
> [docs/AUDIT-1.0.md](docs/AUDIT-1.0.md) for what was deliberately left
> out of this rewrite, and why.

## 📋 Requirements

- Windows 10 or Windows 11 (64-bit recommended).
- Windows PowerShell 5.1 (included with Windows) or PowerShell 7.
- Administrator rights — the launcher requests elevation automatically.
  Applying system-wide settings, creating a restore point, and removing
  Appx packages all require an elevated session.
- System Restore enabled on the system drive (the app checks this before
  applying anything; see the **Safety model** section below).

No installer is required; the tool runs from the folder you extracted it to.

## ▶️ How to run

1. Extract / clone this folder somewhere you can keep it (for example
   `C:\Tools\AutoOptimize`).
2. Double-click **`Launch-Auto-Optimize.bat`**.
   - The launcher self-elevates to administrator (you will see the standard
     Windows UAC prompt) and then starts the PowerShell GUI.
   - If Windows SmartScreen or your antivirus warns about an unsigned
     script, review the source first — everything here is plain-text
     PowerShell and JSON you can read before running.
3. In the GUI:
   - Pick a **profile** (Safe / Balanced / Gaming / Lightweight), or search
     and tick individual tweaks.
   - Use **Preview (dry-run)** to see exactly what would change without
     changing anything.
   - Click **⚡ Apply selected**. A System Restore Point and a backup manifest are
     created first (mandatory — see below); only then are tweaks applied.
   - Use **Rollback** and select a previous backup to undo a session.
   - New in 2.1: **🔎 Refresh state** marks already-applied tweaks
     (✓ Applied / ◐ Partial), the risk filter (🟢/🟡/🔴) combines with
     search, conflicting tweaks are flagged with ⚔ and cannot be applied
     together, and the **🌐 VI** button switches the interface to
     100% Vietnamese — including all 761 tweak names/descriptions, categories, dialogs and main console logs; switch back for 100% English.
   - Optional maintenance tasks (SFC / DISM) are separate, explicit actions
     and are never run as part of applying a profile.

## 🌙 Overnight batch (on branch `upgrade/auto-optimize-2.0`)

> 🇻🇳 **Tóm tắt:** batch đêm có **761 tweak** (thêm 64 tweak mới,
> 761/761 có bản dịch tiếng Việt), thêm **Điểm sức khỏe** (chỉ đọc, chỉ số
> tham khảo) và **Dọn bộ nhớ đệm** (xem trước dung lượng, miễn trừ trách
> nhiệm và xác nhận trước khi xóa, chỉ cache của người dùng). Batch này
> đã được đẩy lên nhánh `upgrade/auto-optimize-2.0` ngày 14/12/2026
> (`main` chưa merge) và vẫn cần kiểm tra trên Windows thật. Phần nội
> dung GUI mới (Dashboard, khay tweak đã chọn, chi tiết thẻ, lưới công
> cụ, trang Cài đặt) vẫn ở local, chưa đẩy lên GitHub.

- 🔥 Catalog: **761 tweaks** (+64 quality batch, no version bump):
  Safe 24 · Balanced 162 · Gaming 72 · Lightweight 411 · manual-only 238;
  Dangerous (Advanced) still 64, locked at the bottom of Tweaks;
  53 conflict pairs; 100% English / 100% Vietnamese (761/761 translated)
- ❤️ **Health score** — read-only 0–100 reference indicator with an
  explainable deduction list (system-drive free space, free RAM, startup
  apps, Restore Point freshness, drive health/wear/temperature, uptime,
  measured caches, pending reboot)
- 🧹 **Cache cleanup** — size preview first, then disclaimer and
  confirmation; deletes only user temp/crash dumps older than 7 days,
  the DirectX shader cache and thumbnail/icon cache files. Locked files
  are skipped; system caches (Windows Update, Delivery Optimization,
  minidumps) are reported but never deleted here
- ⌨️ CLI: `-HealthScore` and `-CacheCleanupPreview` (preview only;
  deletion happens from the GUI after confirmation)

## ✨ What's new in 2.1.0.1

> 🇻🇳 **Tóm tắt:** bản 2.1.0.1 có **761 tweak**, giao diện tím kính mờ
> phong cách Sparkle, mục Dangerous nằm cuối Tweaks và bị khóa, cảnh báo
> miễn trừ trách nhiệm khi bấm Apply, thêm Smart Scan, Focus Session,
> Storage health, RAM analyzer, Ping test, System audit và Cache report.

### 🔥 Catalog: 761 tweaks

- 🛡️ **Safe 24** · ⚖️ **Balanced 162** · 🎮 **Gaming 72** ·
  🪶 **Lightweight 411** · manual-only 238
- ☠️ **Dangerous (Advanced) 64** high-risk tweaks at the **bottom of
  Tweaks**, locked, never in any profile, verified Restore Point mandatory
- ⚔️ **53 conflict pairs** detected; conflicting selections cannot be applied
- Categories: Gaming, Input, Visual/Shell, Explorer, Privacy, Network,
  Services, Scheduled tasks, Background/RAM apps, App removal, Power,
  System, Disk, Startup and Dangerous
- Every tweak states its benefit and trade-off; changes are previewed,
  backed up and undoable where supported

### 🎨 New interface

- Sparkle-style layout: sidebar (Dashboard, Tweaks, Utilities, Cleaner,
  Restore Points, DNS Manager, Apps, Settings), search, filter pills
  (All / General / Appearance / Performance / Privacy / Gaming / Network /
  GPU / Dangerous) and tweak **cards with toggle switches**
- Harmonized purple glass/blur theme in dark and light modes: deep plum
  surfaces, violet primary actions, lavender accents/borders, muted
  orchid/indigo glows, a violet-to-lavender progress gradient, and
  plum-softened warning/risk colors that stay easy to tell apart.
  Rounded buttons everywhere, one refined icon per item, animations for
  cards, toggles, sidebar and section changes
- Dark/light mode, 100% English / 100% Vietnamese language modes, emoji console at the bottom
  showing exactly what the app is doing, with timestamps
- ☀️ **Time-of-day greeting:** opening the app lands on the Dashboard with
  Good morning/midday/afternoon/evening/night (Chào buổi sáng/trưa/chiều/
  tối/đêm) by local time, a localized date line, and a greeting in the
  console.
- 🏠 **Real Dashboard:** Health Score visual, system cards (CPU/RAM/GPU/disk),
  selected/applied counts, profile cards with counts and descriptions,
  quick actions (Smart Scan, Preview, Restore Point) and recent activity
- 🧺 **Selected tray:** selection count by risk, conflict warning indicator,
  Clear / Preview / Apply shortcuts above the console
- 🃏 **Card details:** every tweak card expands to category, risk, restart,
  reversibility, profiles, conflicts and ID without cluttering the card
- 🛠️ **Utilities/Cleaner tool grid** and a 🎛️ **Settings view** (theme,
  language, animation toggle, console visibility and height)
- ⚠️ **Disclaimer on any Apply:** applying tweaks first shows a liability
  disclaimer; declining cancels the apply

### 🛠️ New tools

- 🧠 **Smart Scan** — hardware-aware profile recommendation with reasons;
  never auto-applies, never recommends Dangerous tweaks
- 🎯 **Focus Session** — temporary quiet mode (notifications, Widgets,
  Game Bar panel) with a verified Restore Point first and exact restore
  of your previous settings when you stop it
- 💾 **Storage health** — SSD/HDD type, health, wear, temperature,
  free space and TRIM, with console warnings
- 🔍 **System audit** — GPU branch (NVIDIA / AMD / Intel), display refresh
  rate warning, RAM, disk and Restore Point status
- 🧠 **RAM analyzer** — top 15 processes by memory, read-only
- 📶 **Ping test** — gateway, Cloudflare and Google ping/jitter/loss
- 🧹 **Cache report** — temp, Windows Update, thumbnail/icon, crash-dump
  and GPU shader cache sizes; deletes nothing
- ❤️ **Health score** and 🧹 **Cache cleanup** — see the overnight
  batch above

### 🧰 Also included from 2.1

- 🔎 Already-applied detection (✓ Applied / ◐ Partial), risk filter,
  export/import selection JSON
- 📊 Benchmark snapshots, 🚀 Startup manager, 🌐 DNS picker with latency
  test, ⏪ Restore Point manager, 🔄 update checker (notify-only)
- ⌨️ **CLI mode** — `src/AutoOptimize.CLI.ps1 -Profile Gaming -Preview`,
  `-Apply`, `-TweakIds`, `-ImportSelection`, `-ExportSelection`,
  `-ListState`, `-Benchmark`, `-CheckUpdate`, `-HealthScore`,
  `-CacheCleanupPreview`. Dangerous tweaks need
  `-IUnderstandDangerous` and always require a verified restore point

## 🎛️ Profiles

Profiles are starting points, not all-or-nothing scripts. You can always
adjust individual tweaks after choosing one, and the preview shows the final
selection before anything is applied.

| Profile | Intent |
| --- | --- |
| 🛡️ **Safe** (24 tweaks, default) | Low-risk settings only: Game Mode, background capture off, transparency off, faster menus, advertising ID / suggestions / activity history off, Search highlights off, Storage Sense, startup-delay removal, DNS flush. Suitable for most machines. |
| ⚖️ **Balanced** (162 tweaks) | Adds High Performance power plan, mouse-acceleration and keyboard-repeat tuning, Cortana/Widgets/Bing search off, Start recommendations off, basic telemetry minimum, Copilot/Recall off, Edge sidebar/shopping/background off, clipboard and typing-insight privacy, Delivery Optimization LAN-only, temp cleanup (>7 days), and clearly-described optional services. |
| 🎮 **Gaming** (72 tweaks) | Focused set: Game Mode, capture and Game Bar panel off, Ultimate Performance power plan, optional HAGS (restart required; can help, hurt, or do nothing depending on GPU/driver), mouse acceleration off, fast keyboard repeat, Sticky/Filter/Mouse Keys prompts off, foreground-lock removal, background apps off. |
| 🪶 **Lightweight** (411 tweaks) | Broadest set for reducing background load: visual-effects performance preset, background apps and OneDrive sync off, Store auto-updates off, many optional services and telemetry/maintenance scheduled tasks, selected per-app debloat, and optional hibernation disable (also disables Fast Startup). Review each item before applying — this profile removes several pre-installed apps. |

Individual categories available across profiles include:

- 🎮 **Gaming:** Game Mode on, background game capture off, optional HAGS.
- 🔋 **Power:** power plan selection; optional hibernation disable with warning.
- 🎨 **Visuals:** visual-effects preset.
- 🔒 **Privacy / noise:** advertising ID, suggestions, tips and basic telemetry
  toggles; Widgets and Search highlights off.
- 💾 **Storage:** Storage Sense configuration; delete temporary files older
  than 7 days only.
- 🌐 **Network:** flush the DNS resolver cache (no adapter, MTU, or TCP stack
  changes).
- ⚙️ **Services:** each service is an individual opt-in item — nothing is
  disabled in bulk.
- 🕒 **Scheduled tasks:** telemetry, feedback, diagnostics and maintenance
  tasks, each individually selectable.
- 🧹 **Debloat:** 86 Appx packages (Teams, Outlook, Copilot, Spotify,
  Disney+, Candy Crush, Xbox, Skype, Maps, Clipchamp, …), each selected
  individually; nothing is removed in bulk.
- ☠️ **Dangerous (Advanced):** 64 high-risk tweaks, locked by default
  (next section).

## ☠️ Dangerous (Advanced) tweaks

The **⚠️ Dangerous (Advanced)** category holds 64 high-risk tweaks:
fullscreen-optimizations and MPO off, network throttling /
SystemResponsiveness / Win32PrioritySeparation, MMCSS and csrss priority,
power throttling, core parking, USB selective suspend and PCIe link-state
power settings, dynamic-tick and HPET BCD changes, memory compression,
Prefetch, NTFS last-access/8.3 names, LargeSystemCache, paging executive,
page combining, Windows Update notify-only and update deferral, driver
updates via Windows Update, Delivery Optimization off, IPv6 off, GPU TDR
delay, automatic maintenance, Reserved Storage, the defrag/TRIM task,
BITS, Bluetooth, Print Spooler, Windows Search indexing, and removing the
Widgets platform package.

Rules enforced by the GUI **and** the engine:

- 🔒 **Locked by default.** The section is collapsed with a red warning
  border, and its checkboxes stay disabled until you tick
  *"I understand these tweaks can break features or destabilize Windows…"*.
  Unticking the acknowledgement clears any Dangerous selection.
- 🎛️ **Never in a profile.** Dangerous tweaks are manual-only; Safe,
  Balanced, Gaming and Lightweight can never select them.
- ⏪ **Restore point is absolutely mandatory.** If any Dangerous tweak is
  selected, the "apply without a restore point" override is ignored —
  applying stops unless a fresh restore point is created and verified.
- ⚠️ Every Dangerous description starts with a warning naming what can
  break. Read it, change one thing at a time, and benchmark before/after.

Some things are **not offered even here**, because they open security
holes or break networking without credible optimization benefit:
permanently disabling Windows Defender, the firewall or UAC, deleting
the pagefile, forced MTU values, per-interface Nagle (`TcpAckFrequency` /
`TCPNoDelay`) hacks, registry cleaners, "RAM boosters", and any
hard-coded password.

## 🛡️ Safety model

Safety is enforced by the engine, not left to the user interface:

1. 👀 **Dry-run first.** Preview mode lists every planned change (registry
   value, service, Appx package, file cleanup) without modifying the system.
2. ⏪ **Mandatory System Restore Point.** Before any change is applied, the
   tool creates a System Restore Point. If restore point creation fails —
   for example because System Restore is disabled — applying is aborted
   rather than proceeding unprotected.
3. 💾 **Backup manifest.** Each apply session writes a manifest and the prior
   state it captured to:

   ```text
   %ProgramData%\AutoOptimize\Backups\<timestamp>\
   ```

   The manifest records what was changed and what the previous values were,
   so rollback does not depend on guessing defaults.
4. ↩️ **Rollback from manifest.** Rollback reads a chosen backup manifest and
   restores the recorded previous state. Removed Appx packages are the one
   exception: they are reinstalled from the Microsoft Store (see
   Limitations).
5. 📝 **Logging.** Each session is logged so you can audit exactly what ran,
   in what order, and what succeeded or failed.
6. 🚫 **No silent extras.** Maintenance tools (SFC / DISM) are separate,
   explicitly invoked actions. They are not bundled into profile applies.
7. 🔑 **No hard-coded passwords or secrets.** The tool contains no embedded
   credentials of any kind.
8. ☠️ **Dangerous tweaks are gated twice:** locked in the GUI until an
   explicit acknowledgement, and the engine refuses to apply them
   without a verified restore point.

## ⚠️ Limitations

- **Appx removal is one-way from this tool.** A removed pre-installed app
  must be reinstalled from the Microsoft Store (or via `winget`) if you want
  it back; rollback restores settings, not removed packages.
- **Some tweaks need a reboot or sign-out** to take full effect (for example
  HAGS, some visual and shell settings, hibernation changes). The GUI notes
  this per tweak where it applies.
- **Hibernation off means no Fast Startup and no hibernate.** Only enable
  that option if you understand the trade-off; it is never part of the Safe
  profile.
- **Per-machine differences.** Settings that do not exist on your Windows
  build or hardware are skipped and reported in the log rather than forced.
- **Not a security tool.** Auto Optimize never disables Windows Defender,
  the firewall or UAC, and never deletes the pagefile. The Dangerous
  section can delay Windows Update / driver updates — that trades
  security for stability and is your responsibility to undo. Nothing here
  replaces keeping Windows and drivers up to date.

## 🗂️ Project structure

```text
auto-optimize-v2/
├── Launch-Auto-Optimize.bat      # Self-elevating launcher (admin + GUI)
├── README.md                     # This file
├── CHANGELOG.md                  # Release notes
├── docs/
│   ├── AUDIT-1.0.md              # Audit of 1.0 tweak groups: keep / rework / remove
│   └── TESTING.md                # How the project is tested, and its limits
├── src/
│   ├── AutoOptimize.psm1         # Engine: catalog loading, preview, apply, rollback, logging
│   ├── AutoOptimize.GUI.ps1      # WPF graphical interface (EN/VI)
│   ├── AutoOptimize.CLI.ps1      # Command-line mode (same engine)
│   └── tweaks.json               # Declarative tweak catalog
├── tests/                        # Static validation (catalog checks, Pester if present)
└── .github/
    └── workflows/
        └── windows-ci.yml        # Windows CI: parse PowerShell, validate JSON
```

## 📜 License note

This `auto-optimize-v2/` folder is a clean-room rewrite. It does not change,
replace, or relicense the original repository: whatever license applies to
the original project continues to apply to it exactly as before, and nothing
in this folder alters those terms. If you redistribute this rewrite, keep
this note and the audit document with it so the provenance stays clear.

---

*Ghi chú: Tài liệu chính viết bằng tiếng Anh; bản 2.1.0 là bản viết lại
clean-room, ưu tiên an toàn (restore point bắt buộc, xem trước, hoàn tác).*

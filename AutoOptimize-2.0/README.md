# ⚡ Auto Optimize 2.0.0 🚀

<p align="center">
  <img alt="Windows 10" src="https://img.shields.io/badge/Windows-10-0078D6?logo=windows&logoColor=white">
  <img alt="Windows 11" src="https://img.shields.io/badge/Windows-11-0078D6?logo=windows11&logoColor=white">
  <img alt="PowerShell" src="https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white">
  <img alt="Version" src="https://img.shields.io/badge/version-2.0.0-2ea44f">
  <img alt="Restore Point" src="https://img.shields.io/badge/System%20Restore%20Point-mandatory-orange">
</p>

🪟 **Make Windows feel lighter.** 🎮 **Keep gaming smooth.** 🛡️ **Stay protected while you tweak.**

<p align="center"><sub>by <b>minh3197</b> · © minh3197</sub></p>


✨ A clean-room rewrite of the Auto Optimize tweak tool for Windows 10 and
Windows 11, with a graphical interface, reversible changes, and safety
guardrails first.

Auto Optimize applies a curated set of well-understood Windows settings —
Game Mode, background capture, power plans, visual effects, advertising and
suggestion toggles, basic telemetry controls, Widgets / Search highlights,
Storage Sense, old temporary-file cleanup, DNS cache flushing, and
individually selected services and pre-installed apps (Appx). Every change
is described in a declarative catalog (`src/tweaks.json`), can be previewed
before it is applied, and is recorded so it can be rolled back.

> 💬 **Honest expectations:** Auto Optimize does **not** promise any quantified
> FPS or performance gain. Effects depend on your hardware, drivers, and
> workload, and some tweaks mainly reduce background noise or distractions
> rather than make the machine measurably faster. See
> the **Limitations** section below and [docs/AUDIT-1.0.md](docs/AUDIT-1.0.md) for
> what was deliberately left out of this rewrite, and why.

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
   - Click **Apply**. A System Restore Point and a backup manifest are
     created first (mandatory — see below); only then are tweaks applied.
   - Use **Rollback** and select a previous backup to undo a session.
   - Optional maintenance tasks (SFC / DISM) are separate, explicit actions
     and are never run as part of applying a profile.

## 🎛️ Profiles

Profiles are starting points, not all-or-nothing scripts. You can always
adjust individual tweaks after choosing one, and the preview shows the final
selection before anything is applied.

| Profile | Intent |
| --- | --- |
| 🛡️ **Safe** (15 tweaks, default) | Low-risk settings only: Game Mode, background capture off, transparency off, faster menus, advertising ID / suggestions / activity history off, Search highlights off, Storage Sense, startup-delay removal, DNS flush. Suitable for most machines. |
| ⚖️ **Balanced** (32 tweaks) | Adds High Performance power plan, mouse-acceleration off, Widgets/Bing search off, basic telemetry minimum, Copilot/Recall off, Edge background off, Delivery Optimization LAN-only, temp cleanup (>7 days), and a few clearly-described optional services. |
| 🎮 **Gaming** (17 tweaks) | Focused set: Game Mode, capture off, Ultimate/High Performance power plans, optional HAGS (restart required; can help, hurt, or do nothing depending on GPU/driver), mouse acceleration and Sticky Keys prompts off, background apps off. |
| 🪶 **Lightweight** (37 tweaks) | Broadest set for reducing background load: visual-effects performance preset, background apps off, more optional services and scheduled tasks, selected per-app debloat, and optional hibernation disable (also disables Fast Startup). Review each item before applying. |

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
- 🧹 **Debloat:** each Appx package is selected individually; nothing is
  removed in bulk.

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

## ⚠️ Limitations

- **No performance guarantee.** No FPS, latency, or benchmark improvement is
  promised or implied. Measure on your own machine if it matters to you.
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
  the firewall, UAC, or Windows Update, and it does not replace keeping
  Windows and drivers up to date.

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
│   ├── AutoOptimize.GUI.ps1      # WPF graphical interface (English)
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

*Ghi chú: Tài liệu chính viết bằng tiếng Anh; bản 2.0.0 là bản viết lại
clean-room, ưu tiên an toàn (restore point bắt buộc, xem trước, hoàn tác)
và không hứa hẹn tăng FPS.*

# 🗺️ Auto Optimize 2.1 Roadmap

> by **minh3197** · © minh3197
>
> Status: the 2.1.0 feature set below is implemented on the
> `upgrade/auto-optimize-2.0` branch (191 tweaks kept). P0 verification
> on real Windows is still outstanding.
>
> 2.0 shipped 191 tweaks, a locked Dangerous (Advanced) category, mandatory
> verified System Restore Points, backup manifests and undo. 2.1 is about
> **proving it works, making it easier to trust, and packaging it properly**
> — not just adding more tweaks.

## 🔴 P0 — Before any new feature

- [ ] **Real Windows test matrix:** Windows 10 and Windows 11 VMs with
      snapshots; every profile applied, rebooted, undone, and reverted.
      Dangerous tweaks tested one at a time.
- [ ] **Move CI to the repository root** (`.github/workflows/`) so the
      Windows parse/Pester/catalog checks run on every push and pull request.
- [ ] **Real screenshots** from a Windows machine replace the preview renders
      in the README (dark mode, light mode, Dangerous unlocked, undo picker).
- [ ] **Benchmark methodology:** before/after numbers on the same machine —
      boot time, idle RAM, process count, DPC latency (LatencyMon), and a
      repeatable game test (average FPS + 1% lows). No marketing numbers
      without a reproducible method.
- [ ] Merge `upgrade/auto-optimize-2.0` once the matrix passes, then tag
      `v2.0.0` and publish a GitHub Release (ZIP + SHA-256 checksum).

## 🟠 P1 — Trust and usability

- [x] **Already-applied detection:** read current values and mark tweaks that
      are already in the desired state, so users see what will actually change.
- [x] **Conflict detection:** warn when two selected tweaks fight each other
      (for example Delivery Optimization LAN-only vs. fully off).
- [x] **Filter by risk** (🟢 Low / 🟡 Medium / 🔴 High) in addition to search,
      plus a details pane per tweak: what it changes, downside, undo path.
- [x] **Restore Point manager:** list existing restore points, create one,
      open System Restore — all from one tab.
- [x] **Export/import profile** as JSON so users can share their selection.
- [x] **Update checker** against GitHub Releases (notify only, never
      auto-install).
- [x] **English / Vietnamese language toggle** in the GUI.
- [ ] DPI scaling and accessibility pass (keyboard navigation, screen
      reader labels, high-contrast mode).

## 🟡 P2 — New capability

- [x] **Benchmark snapshot:** one-click before/after snapshot (boot time, idle
      RAM/processes, disk free) stored with the backup manifest.
- [x] **Startup manager:** list startup apps with impact and enable/disable
      them reversibly.
- [x] **DNS picker with latency test:** ping Cloudflare / Google / Quad9 /
      ISP DNS and let the user pick, with one-click restore to automatic.
- [ ] **GPU vendor detection** (AMD / NVIDIA / Intel) with vendor-specific,
      documented tweaks only — no mystery registry values.
- [ ] **Laptop / Battery profile** and a **Creator / Workstation profile**
      alongside Safe / Balanced / Gaming / Lightweight.
- [x] **CLI mode:** `AutoOptimize.CLI.ps1 -Profile Gaming -Preview` for
      unattended, scriptable runs with the same restore-point rules.
- [ ] **Re-apply after Windows Update:** detect when a feature update reset
      settings and offer to re-apply the last profile.
- [ ] One-click **reinstall removed apps** via winget/Microsoft Store from
      the undo screen.

## 🟢 P3 — Packaging and release

- [ ] Portable single-file build (EXE) plus the plain-text PowerShell source
      for anyone who wants to audit it.
- [ ] Code signing so SmartScreen stops warning users.
- [ ] Signed tweak catalog (hash check at startup) so a tampered
      `tweaks.json` is detected.
- [ ] Release checklist: version bump, CHANGELOG, screenshots, checksums,
      VM matrix sign-off.

## 🚫 Still out of scope

Disabling Defender/Firewall/UAC permanently, deleting the pagefile, forced
MTU, per-interface Nagle hacks, registry cleaners, "RAM boosters", and any
tweak whose benefit cannot be explained or measured. Dangerous tweaks stay
manual-only, locked, and restore-point-mandatory.

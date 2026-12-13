# Audit of Auto Optimize 1.0 — what 2.0.0 keeps, reworks, or removes

## Scope and method

This audit reviews the tweak groups of Auto Optimize 1.0 **based on the
public description of that version** (its documented feature list and
categories). The 2.0.0 codebase is a **clean-room rewrite**: it was written
from scratch from that public description and from general knowledge of
documented Windows settings. **No original 1.0 code was copied**, and the
original implementation was not executed as part of this audit.

Each 1.0 tweak group is classified as:

- **Keep** — carried into 2.0.0 substantially as described, because the
  setting is documented, low-risk, and reversible.
- **Reworked** — the underlying goal is legitimate, but the 1.0 approach was
  too broad, too aggressive, or not reversible enough; 2.0.0 implements a
  narrower, opt-in, rollback-friendly version.
- **Removed** — not carried over, because the tweak is unsafe, unsupported,
  ineffective (placebo), or trades away security/stability for no credible
  benefit.

General principles applied throughout: prefer documented Windows settings
over undocumented registry values; never weaken security features; make
every change previewable (dry-run) and reversible (restore point + backup
manifest + rollback); select items individually instead of in bulk; and make
no quantified FPS or performance claims.

## Summary table

| 1.0 tweak group | Verdict | Rationale |
| --- | --- | --- |
| Network / TCP | **Removed** (except DNS flush, kept) | Forced MTU, Nagle's-algorithm tweaks, and bulk IPv6/RSS disabling are classic placebo-or-harmful changes: wrong MTU breaks connectivity, Nagle tweaks do not meaningfully change game latency on modern stacks, and disabling IPv6/RSS can break features and reduce throughput. The one safe, useful item — flushing the DNS resolver cache — is kept. |
| Gaming / input | **Reworked** | Game Mode on and background capture off are documented, reversible settings and are kept. Input-latency registry folklore (mouse/keyboard queue sizes, priority hacks) is dropped as unmeasurable placebo. |
| GPU | **Reworked** | Optional hardware-accelerated GPU scheduling (HAGS) is kept as an explicit opt-in, since its effect varies by GPU/driver and it needs a reboot. GPU "priority" registry values and similar undocumented tweaks are removed as placebo. |
| CPU / power | **Reworked** | Power plan selection is kept. CPU core unparking is removed: modern Windows power management already unparks cores under load, and forcing them parked-off wastes power/heat for no credible gain. |
| Memory / disk | **Removed** (except narrow cleanup, reworked) | Deleting/disabling the pagefile risks crashes and breaks crash dumps; "RAM booster" memory trimming just forces paging. Kept in reworked form: Storage Sense configuration and deleting temporary files **older than 7 days** only. |
| Responsiveness | **Removed** | Undocumented responsiveness values (e.g. `SystemResponsiveness`, menu/hover delays presented as performance tweaks, foreground priority hacks) are placebo or cosmetic. Cosmetic timing preferences are not sold as performance in 2.0.0. |
| Telemetry / privacy | **Reworked** | Advertising ID, suggestions/tips, and basic telemetry toggles exposed by Windows itself are kept. Aggressive telemetry blocking (hosts-file edits, disabling core diagnostic infrastructure wholesale, breaking update/feedback channels) is removed because it can break Windows Update and support diagnostics. |
| Services / background apps | **Reworked** | Bulk-disabling services is a common source of broken printing, search, updates, and Store apps. In 2.0.0 each service is an individual, described opt-in, recorded in the backup manifest so it can be re-enabled by rollback. Background-app toggles use documented settings only. |
| Device / driver | **Removed** | Disabling devices, forcing driver settings, or timer-related device tweaks (HPET) are fragile and hardware-specific. 2.0.0 does not touch devices or drivers; keeping drivers current is left to Windows Update and the vendor. |
| Visual / DWM | **Reworked** | A visual-effects preset using documented settings is kept. DWM registry hacks and disabling desktop composition features are removed: on modern Windows they tend to hurt smoothness and break shell features. |
| Notifications | **Reworked** | Turning off suggestions, tips, Widgets, and Search highlights via documented settings is kept. Blanket notification disabling is not imposed; notifications are the user's choice in Windows Settings. |
| Startup | **Reworked** | 2.0.0 does not bulk-disable startup entries (a frequent cause of "my app stopped working" reports). Startup management is left to Task Manager / Windows Settings, where each entry is visible and reversible. |
| App management | **Reworked** | Debloat is kept only as **per-app, individually selected** Appx removal, with the documented caveat that removed apps are reinstalled from the Microsoft Store. Bulk removal scripts that also strip Store/framework packages are removed. |
| AMD GPU | **Removed** | Vendor-specific registry tweaks are brittle across driver versions and duplicate settings that belong in the vendor's own control panel. 2.0.0 is vendor-neutral; GPU options are limited to documented Windows settings such as HAGS. |
| Hard-coded password | **Removed** | Embedding a password in a distributed script is a security flaw: it protects nothing (anyone can read it) while training users to type credentials into untrusted prompts. 2.0.0 contains **no hard-coded password or embedded credential of any kind**, and this document intentionally does not reproduce the 1.0 one. |

## Explicitly removed in 2.0.0

For the avoidance of doubt, the following 1.0-era behaviors are **not**
present in 2.0.0, in any profile, under any option:

- **Disabling Windows Defender, the Windows Firewall, UAC, or Windows
  Update.** These are core security mechanisms. No tweak tool should turn
  them off, and doing so is the single most harmful thing this category of
  tool commonly does.
- **HPET and dynamic-tick tweaks** (`useplatformclock`, `disabledynamictick`,
  and related `bcdedit` timer changes). On modern hardware these typically
  make timing worse, not better, and can cause stutter.
- **Other dangerous BCD changes** (boot configuration edits beyond what
  Windows itself exposes).
- **Forced MTU values.** A wrong MTU causes fragmentation or black-holed
  traffic; path MTU discovery already handles this.
- **Bulk disabling of IPv6 or RSS.** IPv6 is increasingly required, and RSS
  (Receive Side Scaling) improves network throughput on multi-core systems.
- **CPU core unparking.** Windows already manages core parking dynamically;
  forcing cores awake costs power and thermals without a credible benefit.
- **Deleting or disabling the pagefile.** Risks out-of-memory crashes and
  prevents crash-dump creation, making real problems undebuggable.
- **Registry cleaners.** There is no credible evidence they improve
  performance, and they are a well-known source of broken installations.
- **"RAM booster" / memory-trimming features.** Forcing working sets out of
  RAM just makes the next access page back in from disk — slower, not
  faster.
- **Nagle's-algorithm tweaks and GPU-priority registry values.** Placebo
  tweaks: widely copied, not supported by measurement on modern Windows.
- **Hard-coded passwords or any embedded credentials.** See the table
  above.

## What 2.0.0 does instead

The kept/reworked items form the 2.0.0 catalog (`src/tweaks.json`): Game
Mode, background capture off, power plan selection, optional HAGS, visual
effects preset, advertising/suggestions/basic-telemetry toggles, Widgets
and Search highlights off, Storage Sense, temporary files older than
7 days, DNS cache flush, individually selected services, per-app Appx
debloat, and optional hibernation disable with an explicit warning. Every
item is previewable in dry-run mode, applied only after a mandatory System
Restore Point and backup manifest are created, and reversible via rollback
(Appx removal excepted — reinstall from the Microsoft Store).

No FPS or performance improvement is quantified or promised. That is a
deliberate correction of 1.0-era marketing, not an oversight.

## Policy update — Dangerous (Advanced) category

At the author's request, some tweak groups originally classified
**Removed** above (HPET/dynamic-tick BCD values, IPv6 off, CPU core
parking, priority/responsiveness values, update deferral, feature-breaking
services such as Print Spooler / Windows Search / BITS / Bluetooth) are now
available in a separate **⚠️ Dangerous (Advanced)** category, under strict
conditions that did not exist in 1.0:

- Manual-only: never part of Safe/Balanced/Gaming/Lightweight.
- Locked in the GUI behind an explicit "I understand these tweaks can
  break features or destabilize Windows" acknowledgement; the section is
  collapsed with red warning styling, and unticking the acknowledgement
  clears the selection.
- A verified System Restore Point is absolutely mandatory — the engine
  ignores the no-restore-point override when any High-risk tweak is
  selected — and every change is captured in the backup manifest for
  rollback (BCD values and power settings included).
- Every description starts with `WARNING:` and names what can break;
  the catalog validator enforces all of the above statically.

Still excluded everywhere, including Dangerous, because they open
security holes or break networking without credible optimization benefit:
permanently disabling Windows Defender, the firewall or UAC; deleting the
pagefile; forced MTU; per-interface Nagle hacks; registry cleaners;
"RAM boosters"; and hard-coded passwords. The earlier sections of this
document describe the original 2.0.0 policy and are superseded by this
update where they conflict.

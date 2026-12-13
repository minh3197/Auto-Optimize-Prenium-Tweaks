# Testing Auto Optimize 2.1.0

## Philosophy

Auto Optimize modifies system settings, so its test strategy is deliberately
conservative: **automated tests are static** (they validate the catalog and
parse the code), and **behavioral verification is manual**, on disposable
Windows virtual machines with snapshots. Automated tests must never apply
tweaks to the machine running them.

## Static tests (safe to run anywhere)

### Catalog validation

Validates `src/tweaks.json`: JSON well-formedness, required fields per
tweak, unique tweak IDs, known categories/profiles, and that every tweak
declares how it is applied and rolled back.

```powershell
python tests/validate_catalog.py
```

Requirements: Python 3. No third-party packages are expected; if the script
ever gains a dependency, it will be declared alongside it in `tests/`.

### Pester tests (if present)

If Pester tests are present under `tests/` (for example `*.Tests.ps1`),
run them with:

```powershell
Invoke-Pester -Path .\tests
```

Pester tests cover engine logic that can be exercised without touching the
system: catalog loading, profile expansion, dry-run plan generation, and
manifest read/write round-trips against temporary folders. Any test that
would change real system state must mock the system-touching functions or
be skipped outside a disposable VM.

### PowerShell syntax check

Every `.ps1` / `.psm1` file must at minimum parse cleanly:

```powershell
$files = Get-ChildItem -Recurse -Include *.ps1, *.psm1
foreach ($file in $files) {
    $tokens = $null; $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile(
        $file.FullName, [ref]$tokens, [ref]$errors) | Out-Null
    if ($errors) { $errors | ForEach-Object { Write-Error "$($file.Name): $($_.Message)" } }
}
```

### JSON validation

```powershell
Get-Content .\src\tweaks.json -Raw | ConvertFrom-Json | Out-Null
```

## Continuous integration

`.github/workflows/windows-ci.yml` runs on a Windows runner and performs
only static checks:

1. Parse all PowerShell sources (`.ps1`, `.psm1`) for syntax errors.
2. Validate `src/tweaks.json` as JSON and run the catalog validator.
3. Run Pester tests if present.

**CI never applies tweaks.** It does not create restore points, change
registry values, stop services, remove Appx packages, or run SFC/DISM. A
green CI run means "the code parses and the catalog is internally
consistent" — nothing more.

## Limitations of current testing

Be explicit about what has **not** been verified:

- The tool has **not yet been verified on real Windows hardware** as part of
  this rewrite. Static validation and CI cannot prove that a registry value
  has the intended effect on a given Windows build, that the WPF GUI renders
  correctly at all DPI settings, or that rollback restores a real machine to
  its prior state.
- Windows 10 and Windows 11 differ across feature updates; a setting that
  exists on one build may be absent or renamed on another. The engine is
  designed to skip and log missing settings, but that behavior itself needs
  on-machine confirmation per build.
- HAGS, power plans, and visual effects interact with specific GPU/driver
  combinations that CI cannot cover.

## Required manual testing before release

Before any public release, complete the following on **virtual machines with
snapshots** (Hyper-V, VMware, or VirtualBox), never first on a daily-driver
machine:

1. **Matrix:** at least one Windows 10 VM and one Windows 11 VM, each
   snapshotted in a clean state.
2. **Dry-run:** for each profile (Safe / Balanced / Gaming / Lightweight),
   run preview and confirm the planned-change list matches the catalog and
   that nothing on the VM changed.
3. **Apply:** apply each profile; confirm a System Restore Point was
   created, a backup manifest appeared under
   `%ProgramData%\AutoOptimize\Backups\<timestamp>\`, and the log records
   every applied/skipped item.
4. **Restore-point failure path:** disable System Restore in the VM and
   confirm applying is aborted with a clear message, changing nothing.
5. **Rollback:** roll back each applied profile from its manifest and diff
   the resulting settings against the clean snapshot.
6. **Reboot behavior:** reboot after applying; confirm the machine boots
   normally, settings that require reboot took effect, and no service or
   shell breakage occurred (Start menu, Search, Widgets, Store, printing if
   relevant services were touched).
7. **Debloat:** remove a selected Appx package, then reinstall it from the
   Microsoft Store to confirm the documented recovery path works.
8. **Hibernation option:** toggle it in the VM and confirm the warning is
   shown and Fast Startup/hibernate behavior matches the warning.
9. **Maintenance actions:** run the optional SFC/DISM actions separately and
   confirm they are never triggered by a profile apply.
10. **Snapshot restore:** revert the VM snapshot between profiles so each
    profile is tested from the same clean baseline.

Only after this matrix passes should a build be offered to users, and the
release notes should state which Windows builds were actually tested.

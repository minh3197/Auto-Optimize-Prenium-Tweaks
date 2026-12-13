<#
.SYNOPSIS
    Auto Optimize 2.1.0.1 command-line mode (by minh3197).

.DESCRIPTION
    Scriptable front-end over the same engine as the GUI. The safety
    rules are identical: a verified System Restore point and a backup
    manifest come first, conflicting tweaks are refused, and High-risk
    (Dangerous) tweaks require -IUnderstandDangerous plus a mandatory
    restore point with no override.

.EXAMPLE
    .\AutoOptimize.CLI.ps1 -Profile Gaming -Preview
    .\AutoOptimize.CLI.ps1 -Profile Safe -Apply
    .\AutoOptimize.CLI.ps1 -TweakIds game-mode,flush-dns -Preview
    .\AutoOptimize.CLI.ps1 -ImportSelection .\my-selection.json -Preview
    .\AutoOptimize.CLI.ps1 -Profile Balanced -ExportSelection .\sel.json

    Copyright (c) minh3197. See the repository license for terms of use.
#>
[CmdletBinding()]
param(
    [ValidateSet('Safe','Balanced','Gaming','Lightweight')]
    [string]$Profile,
    [string[]]$TweakIds,
    [switch]$Preview,
    [switch]$Apply,
    [switch]$IUnderstandDangerous,
    [switch]$AllowNoRestorePoint,
    [string]$ExportSelection,
    [string]$ImportSelection,
    [switch]$ListState,
    [switch]$Benchmark,
    [switch]$CheckUpdate,
    [switch]$HealthScore,
    [switch]$CacheCleanupPreview
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$srcDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module (Join-Path $srcDir 'AutoOptimize.psm1') -Force
$catalog = Get-AOCatalog

Write-Host "⚡ Auto Optimize $(Get-AOVersion) CLI — by minh3197"
Write-Host "Catalog: $($catalog.tweaks.Count) tweaks."

if ($CheckUpdate) {
    $update = Test-AOUpdate
    Write-Host $update.Message
    if ($update.ReleaseUrl) { Write-Host "Release: $($update.ReleaseUrl)" }
    if (-not $Profile -and -not $TweakIds -and -not $ImportSelection -and
        -not $Benchmark -and -not $ListState) { return }
}

if ($HealthScore) {
    $health = Get-AOHealthScore
    foreach ($line in @($health.Lines)) { Write-Host $line }
    if (-not $Profile -and -not $TweakIds -and -not $ImportSelection -and
        -not $Benchmark -and -not $ListState -and -not $CacheCleanupPreview) { return }
}

if ($CacheCleanupPreview) {
    $totalFiles = 0; $totalMb = 0
    foreach ($item in @(Get-AOCacheCleanupPreview)) {
        $totalFiles += $item.FileCount; $totalMb += $item.SizeMB
        Write-Host ("{0}: {1} file(s), {2} MB" -f $item.Label, $item.FileCount, $item.SizeMB)
    }
    Write-Host ("Cache cleanup preview total: {0} file(s), {1} MB. Preview only; delete from the GUI Cache cleanup button after confirmation." -f $totalFiles, [math]::Round($totalMb, 1))
    if (-not $Profile -and -not $TweakIds -and -not $ImportSelection -and
        -not $Benchmark -and -not $ListState) { return }
}

if ($Benchmark) {
    $saved = Save-AOBenchmarkSnapshot
    $snap = $saved.Snapshot
    Write-Host ("Benchmark saved: {0}" -f $saved.Path)
    Write-Host ("RAM free {0}/{1} GB · processes {2} · running services {3} · disk free {4} GB · uptime {5} h" -f `
        $snap.ramFreeGB, $snap.ramTotalGB, $snap.processCount,
        $snap.runningServiceCount, $snap.diskFreeGB, $snap.uptimeHours)
    if ($saved.Previous) {
        $prev = $saved.Previous.Snapshot
        Write-Host ("Delta vs previous: RAM free {0:+0.00;-0.00} GB · processes {1:+0;-0} · disk free {2:+0.00;-0.00} GB" -f `
            ($snap.ramFreeGB - $prev.ramFreeGB),
            ($snap.processCount - $prev.processCount),
            ($snap.diskFreeGB - $prev.diskFreeGB))
    }
    if (-not $Profile -and -not $TweakIds -and -not $ImportSelection -and
        -not $ListState) { return }
}

# ------------------------------------------------------------- selection
$selectedIds = @()
if ($ImportSelection) {
    $imported = Import-AOSelection -Path $ImportSelection -Catalog $catalog
    $selectedIds = @($imported.TweakIds)
    Write-Host "Imported $($selectedIds.Count) tweak(s) from $ImportSelection."
    if ($imported.UnknownIds.Count -gt 0) {
        Write-Warning "Ignored unknown tweak id(s): $($imported.UnknownIds -join ', ')"
    }
}
if ($Profile) {
    $profileIds = @(Get-AOTweaksForProfile -Profile $Profile -Catalog $catalog |
        ForEach-Object { $_.id })
    $selectedIds = @($selectedIds + $profileIds | Select-Object -Unique)
    Write-Host "Profile '$Profile': $($profileIds.Count) tweak(s)."
}
if ($TweakIds) {
    # Accept both -TweakIds a,b and -TweakIds 'a,b'.
    $flat = @($TweakIds | ForEach-Object { $_ -split ',' } |
        ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $selectedIds = @($selectedIds + $flat | Select-Object -Unique)
}

if ($ListState) {
    $states = if ($selectedIds.Count -gt 0) {
        Get-AOTweakState -TweakIds $selectedIds -Catalog $catalog
    } else { Get-AOTweakState -Catalog $catalog }
    $states | Format-Table Id, State, AppliedActions, KnownActions, UnknownActions -AutoSize
    if (-not $Preview -and -not $Apply -and -not $ExportSelection) { return }
}

if ($selectedIds.Count -eq 0) {
    throw 'Nothing selected. Use -Profile, -TweakIds or -ImportSelection (see -? help).'
}

$byId = @{}
foreach ($t in $catalog.tweaks) { $byId[$t.id] = $t }
foreach ($id in $selectedIds) {
    if (-not $byId.ContainsKey($id)) { throw "Unknown tweak id: $id" }
}

if ($ExportSelection) {
    Export-AOSelection -Path $ExportSelection -TweakIds $selectedIds | Out-Null
    Write-Host "Selection exported to $ExportSelection ($($selectedIds.Count) tweak(s))."
    if (-not $Preview -and -not $Apply) { return }
}

# Conflicts are refused by the engine on apply and warned on preview;
# surface them early here too.
$conflicts = @(Get-AOTweakConflicts -TweakIds $selectedIds -Catalog $catalog)
foreach ($conflict in $conflicts) {
    Write-Warning ("Conflict: '{0}' vs '{1}' — pick one side." -f `
        $conflict.FirstName, $conflict.SecondName)
}

$dangerous = @($selectedIds | Where-Object { $byId[$_].risk -eq 'High' })
if ($dangerous.Count -gt 0 -and -not $IUnderstandDangerous) {
    throw ("Selection contains $($dangerous.Count) Dangerous (High risk) tweak(s): " +
        ($dangerous -join ', ') +
        '. Re-run with -IUnderstandDangerous only if you fully understand the risks. ' +
        'A verified restore point is mandatory for them.')
}
if ($dangerous.Count -gt 0 -and $AllowNoRestorePoint) {
    Write-Warning 'Ignoring -AllowNoRestorePoint: Dangerous tweaks always require a verified restore point.'
    $AllowNoRestorePoint = $false
}

if ($Preview -and $Apply) { throw 'Use either -Preview or -Apply, not both.' }
if (-not $Preview -and -not $Apply) {
    Write-Host 'No action requested; defaulting to -Preview (dry run).'
    $Preview = $true
}

$onLog = { param($line, $level) Write-Host $line }
if ($Preview) {
    $summary = Invoke-AOTweaks -TweakIds $selectedIds -WhatIf `
        -Catalog $catalog -OnLog $onLog
    Write-Host "Preview finished for $($summary.Succeeded.Count) tweak(s). No changes were made."
    if ($summary.Conflicts.Count -gt 0) {
        Write-Warning 'Conflicting tweaks are selected together; applying would be refused.'
    }
    return
}

$summary = Invoke-AOTweaks -TweakIds $selectedIds -Catalog $catalog `
    -OnLog $onLog -AllowNoRestorePoint:$AllowNoRestorePoint
Write-Host ("Done. Succeeded: {0}, failed: {1}." -f `
    $summary.Succeeded.Count, $summary.Failed.Count)
if ($summary.BackupDir) { Write-Host "Backup: $($summary.BackupDir)" }
if ($summary.NeedsReboot) { Write-Host 'A restart is recommended.' }
if ($summary.Failed.Count -gt 0) { exit 1 }

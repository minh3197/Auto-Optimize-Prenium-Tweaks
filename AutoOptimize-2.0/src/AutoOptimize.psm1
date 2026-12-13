<#
.SYNOPSIS
    Auto Optimize 2.1.0 engine (clean-room rewrite).

.DESCRIPTION
    Applies a curated catalog of reversible Windows 10/11 tweaks from
    tweaks.json. Safety model:
      * A System Restore point is created and verified before any change.
        If that fails, applying stops unless the caller explicitly passes
        -AllowNoRestorePoint (the GUI only does this after an explicit
        user confirmation checkbox).
      * The previous value of everything that is about to change is saved
        to a manifest.json backup, so changes can be undone exactly.
      * Every tweak is isolated: one failure never aborts the whole run.
      * -WhatIf (dry run) reports what would change and changes nothing.

    Dangerous (High risk) tweaks live in their own catalog category, are
    never part of a profile, and make the restore point absolutely
    mandatory: -AllowNoRestorePoint is ignored when any selected tweak
    is High risk. This module never disables Windows Defender, the
    firewall or UAC, never deletes the pagefile, and contains no
    registry-cleaner / RAM-booster features, in any category.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:ModuleRoot   = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:CatalogPath  = Join-Path $script:ModuleRoot 'tweaks.json'
$script:Version      = '2.1.0'
$script:BackupRoot   = Join-Path $env:ProgramData 'AutoOptimize\Backups'
$script:BenchmarkRoot = Join-Path $env:ProgramData 'AutoOptimize\Benchmarks'
$script:LogFile = $null
$script:SupportedCommands = @('flushDns', 'cleanTemp', 'disableHibernation',
    'disableMemoryCompression', 'disableReservedStorage')
# Allowlisted power settings (subgroup GUID -> setting GUIDs) and BCD
# elements. The catalog can only reference these; arbitrary commands,
# power settings or BCD elements from JSON are rejected.
$script:AllowedPowerSettings = @{
    # processor: core parking min cores, min/max state, cooling policy
    '54533251-82be-4824-96c1-47b60b740d00' = @('0cc5b647-c1df-4637-891a-dec35c318583','893dee8e-2bef-41e0-89c6-b55d0929964c','bc5038f7-23e0-4960-96da-33abaf5935ec','94d3a615-a899-4ac5-ae2b-e4d8f634367f')
    '2a737441-1930-4402-8d77-b2bebba308a3' = @('48e6b7a6-50f5-4782-a5dd-921323c3a57') # USB selective suspend
    '501a4d13-42af-4429-9fd1-a8218c268e20' = @('ee12f906-d277-404b-b6da-e5fa1a576df5') # PCIe link state
    # sleep: sleep timeout, wake timers
    '238c9fa8-0aad-41ed-83f4-97be242c8f20' = @('29f6c1db-86da-48c5-9fdb-f2b67b1f44da','bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d')
    '7516b95f-f776-4464-8c53-06167f40cc99' = @('3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e') # display timeout
    '4f971e89-eebd-4455-a8de-9e59040e7347' = @('5ca83367-6e45-459f-a27b-476b1d01c936') # lid close action
    '0012ee47-9041-4b5d-9b77-535fba8b1442' = @('6738e2c4-e8a5-4a42-b16a-e040e769756e') # hard disk timeout
    '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1' = @('12bbebe6-58d6-4636-95bb-3217ef867c1a') # WLAN power saving
}
$script:AllowedBcdElements = @('disabledynamictick', 'useplatformclock')
$script:PowerSchemes = @{
    HighPerformance     = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
    UltimatePerformance = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
}

# ---------------------------------------------------------------- helpers

function Write-AOLog {
    param(
        [Parameter(Mandatory)][string]$Message,
        [ValidateSet('Info','Success','Warning','Error')][string]$Level = 'Info',
        [scriptblock]$OnLog
    )
    $line = '[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Message
    if ($OnLog) { & $OnLog $line $Level }
    else { Write-Host $line }
    if ($script:LogFile) {
        try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 } catch { }
    }
}

function Test-AOAdmin {
    $identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-AOSystemInfo {
    $os   = Get-CimInstance Win32_OperatingSystem
    $cs   = Get-CimInstance Win32_ComputerSystem
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
    $build = [int]$os.BuildNumber
    [pscustomobject]@{
        OSName        = $os.Caption
        OSVersion     = $os.Version
        Build         = $build
        IsWindows11   = ($build -ge 22000)
        IsSupported   = ($build -ge 10240)   # Windows 10 1507 and newer; 11 included
        ComputerName  = $env:COMPUTERNAME
        Manufacturer  = $cs.Manufacturer
        Model         = $cs.Model
        CPU           = $cpu.Name.Trim()
        Cores         = $cpu.NumberOfCores
        LogicalCores  = $cpu.NumberOfLogicalProcessors
        RAMTotalGB    = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
        RAMFreeGB     = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
        SystemDrive   = $env:SystemDrive
        DiskFreeGB    = [math]::Round($disk.FreeSpace / 1GB, 1)
        DiskTotalGB   = [math]::Round($disk.Size / 1GB, 1)
        IsAdmin       = Test-AOAdmin
        PowerPlan     = Get-AOActivePowerPlan
    }
}

function Get-AOCatalog {
    param([string]$Path = $script:CatalogPath)
    if (-not (Test-Path -LiteralPath $Path)) { throw "Tweak catalog not found: $Path" }
    $catalog = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $catalog.tweaks) { throw "Tweak catalog is empty or invalid: $Path" }
    return $catalog
}

function Get-AOTweaksForProfile {
    param(
        [Parameter(Mandatory)][ValidateSet('Safe','Balanced','Gaming','Lightweight')][string]$Profile,
        $Catalog = (Get-AOCatalog)
    )
    @($Catalog.tweaks | Where-Object { $_.profiles -contains $Profile })
}

# ------------------------------------------------------- current-state reads

function Get-AORegistryState {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Name)
    # Returns @{ Exists; Value; ValueType } ; "(Default)" means the key's default value.
    $state = [ordered]@{ exists = $false; value = $null; valueType = $null }
    if (-not (Test-Path -LiteralPath $Path)) { return $state }
    $key = Get-Item -LiteralPath $Path
    $valueName = if ($Name -eq '(Default)') { '' } else { $Name }
    if ($key.GetValueNames() -contains $valueName) {
        $state.exists    = $true
        $state.value     = $key.GetValue($valueName, $null, 'DoNotExpandEnvironmentNames')
        $state.valueType = $key.GetValueKind($valueName).ToString()
    }
    return $state
}

function Get-AOServiceState {
    param([Parameter(Mandatory)][string]$Name)
    $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if (-not $svc) { return [ordered]@{ exists = $false; status = $null; startType = $null } }
    $cim = Get-CimInstance Win32_Service -Filter "Name='$Name'" -ErrorAction SilentlyContinue
    [ordered]@{
        exists    = $true
        status    = $svc.Status.ToString()
        startType = if ($cim) { $cim.StartMode } else { $svc.StartType.ToString() }
    }
}

function Get-AOActivePowerPlan {
    try {
        $out = & powercfg /getactivescheme 2>$null
        if ($out -match '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})') {
            return $Matches[1].ToLowerInvariant()
        }
    } catch { }
    return $null
}

function Get-AOTaskState {
    param([Parameter(Mandatory)][string]$TaskPath, [Parameter(Mandatory)][string]$TaskName)
    $task = Get-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction SilentlyContinue
    if (-not $task) { return [ordered]@{ exists = $false; state = $null } }
    [ordered]@{ exists = $true; state = $task.State.ToString() }
}

function Get-AOAppxState {
    param([Parameter(Mandatory)][string]$PackageName)
    $pkg = Get-AppxPackage -Name $PackageName -ErrorAction SilentlyContinue | Select-Object -First 1
    [ordered]@{ exists = [bool]$pkg; fullName = if ($pkg) { $pkg.PackageFullName } else { $null } }
}

function Get-AOHibernationState {
    # True if hibernation is currently available/enabled.
    try {
        $out = (& powercfg /a 2>$null) -join "`n"
        return [ordered]@{ exists = $true; enabled = ($out -match '(?im)^\s*Hibernate\s*$') }
    } catch { return [ordered]@{ exists = $false; enabled = $null } }
}

function Get-AOPowerSettingState {
    param([Parameter(Mandatory)]$Action)
    $state = [ordered]@{ exists = $false; acValue = $null; dcValue = $null }
    try {
        $out = (& powercfg /query scheme_current $Action.subgroup $Action.setting 2>$null) -join "`n"
        if ($out -match '(?im)Current AC Power Setting Index:\s*0x([0-9a-f]+)') {
            $state.acValue = [Convert]::ToInt64($Matches[1], 16); $state.exists = $true
        }
        if ($out -match '(?im)Current DC Power Setting Index:\s*0x([0-9a-f]+)') {
            $state.dcValue = [Convert]::ToInt64($Matches[1], 16); $state.exists = $true
        }
    } catch { }
    return $state
}

function Get-AOBcdState {
    param([Parameter(Mandatory)][string]$Element)
    $state = [ordered]@{ exists = $false; value = $null }
    try {
        $out = (& bcdedit /enum '{current}' 2>$null) -join "`n"
        if ($out -match ('(?im)^' + [regex]::Escape($Element) + '\s+(\S+)')) {
            $state.exists = $true; $state.value = $Matches[1]
        }
    } catch { }
    return $state
}

function Get-AOCommandBeforeState {
    param([Parameter(Mandatory)][string]$Command)
    switch ($Command) {
        'disableHibernation' { Get-AOHibernationState }
        'disableMemoryCompression' {
            try {
                $agent = Get-MMAgent -ErrorAction Stop
                [ordered]@{ exists = $true; enabled = [bool]$agent.MemoryCompression }
            } catch { [ordered]@{ exists = $false; enabled = $null } }
        }
        'disableReservedStorage' {
            try {
                $state = Get-WindowsReservedStorageState -ErrorAction Stop
                [ordered]@{ exists = $true; enabled = ($state.ReservedStorageState -eq 'Enabled') }
            } catch { [ordered]@{ exists = $false; enabled = $null } }
        }
        default { [ordered]@{ exists = $true; note = 'One-time action; nothing to restore.' } }
    }
}

function Get-AOActionBeforeState {
    param([Parameter(Mandatory)]$Action)
    switch ($Action.type) {
        'registry'      { Get-AORegistryState -Path $Action.path -Name $Action.name }
        'service'       { Get-AOServiceState -Name $Action.name }
        'scheduledTask' { Get-AOTaskState -TaskPath $Action.taskPath -TaskName $Action.taskName }
        'powerPlan'     { [ordered]@{ exists = $true; activeGuid = Get-AOActivePowerPlan } }
        'appx'          { Get-AOAppxState -PackageName $Action.packageName }
        'powerSetting'  { Get-AOPowerSettingState -Action $Action }
        'bcdedit'       { Get-AOBcdState -Element $Action.element }
        'command'       { Get-AOCommandBeforeState -Command $Action.command }
        default { throw "Unsupported action type: $($Action.type)" }
    }
}

function Format-AOAction {
    param([Parameter(Mandatory)]$Action)
    switch ($Action.type) {
        'registry'      { "Set $($Action.path) [$($Action.name)] = $($Action.value) ($($Action.valueType))" }
        'service'       { "Set service '$($Action.name)' startup type to $($Action.startupType)" }
        'scheduledTask' { "Disable scheduled task $($Action.taskPath)$($Action.taskName)" }
        'powerPlan'     { "Activate $($Action.scheme) power plan" }
        'appx'          { "Uninstall app package $($Action.packageName) (current user)" }
        'powerSetting'  { "Set power setting $($Action.setting) (subgroup $($Action.subgroup)) AC=$($Action.acValue) on the active scheme" }
        'bcdedit'       {
            if ($null -eq $Action.value) { "Delete BCD value $($Action.element) from {current} (restart required)" }
            else { "Set BCD $($Action.element)=$($Action.value) on {current} (restart required)" }
        }
        'command' {
            switch ($Action.command) {
                'flushDns'                 { 'Flush the DNS resolver cache' }
                'cleanTemp'                { 'Delete temporary files older than 7 days' }
                'disableHibernation'       { 'Disable hibernation (also disables Fast Startup)' }
                'disableMemoryCompression' { 'Disable memory compression (restart required)' }
                'disableReservedStorage'   { 'Disable Windows Reserved Storage' }
                default                    { "Run command $($Action.command)" }
            }
        }
        default { "Unknown action $($Action.type)" }
    }
}

function Get-AOTweakPreview {
    <# Returns one object per selected tweak describing planned actions and current values. #>
    param(
        [Parameter(Mandatory)][string[]]$TweakIds,
        $Catalog = (Get-AOCatalog)
    )
    foreach ($id in $TweakIds) {
        $tweak = $Catalog.tweaks | Where-Object id -eq $id | Select-Object -First 1
        if (-not $tweak) { throw "Unknown tweak id: $id" }
        $lines = foreach ($action in $tweak.actions) {
            $before = Get-AOActionBeforeState -Action $action
            $beforeText = switch ($action.type) {
                'registry' { if ($before.exists) { "current: $($before.value)" } else { 'current: (not set)' } }
                'service'  { if ($before.exists) { "current: $($before.startType)/$($before.status)" } else { 'current: (service not found)' } }
                'appx'     { if ($before.exists) { 'current: installed' } else { 'current: not installed' } }
                'powerSetting' { if ($before.exists) { "current: AC=$($before.acValue) DC=$($before.dcValue)" } else { 'current: (unknown)' } }
                'bcdedit'  { if ($before.exists) { "current: $($before.value)" } else { 'current: (not set)' } }
                default    { '' }
            }
            if ($beforeText) { "$(Format-AOAction $action)  [$beforeText]" } else { Format-AOAction $action }
        }
        [pscustomobject]@{
            Id = $tweak.id; Name = $tweak.name; Category = $tweak.category
            Risk = $tweak.risk; RequiresReboot = [bool]$tweak.requiresReboot
            Reversible = [bool]$tweak.reversible; Actions = @($lines)
        }
    }
}

# ------------------------------------------------------------ restore point

function Get-AOLatestRestorePoint {
    try {
        Get-ComputerRestorePoint -ErrorAction Stop |
            Sort-Object SequenceNumber -Descending | Select-Object -First 1
    } catch { $null }
}

function New-AORestorePoint {
    <#
    .SYNOPSIS
        Enables System Restore on the system drive (if needed), creates a
        restore point and verifies that it exists afterwards.
    .OUTPUTS
        Hashtable: @{ Success; Description; SequenceNumber; Message; LatestExisting }
    #>
    param(
        [string]$Description = ("Auto Optimize 2.1.0 - before tweaks - {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')),
        [scriptblock]$OnLog
    )
    $result = @{ Success = $false; Description = $Description; SequenceNumber = $null; Message = ''; LatestExisting = $null }

    if (-not (Test-AOAdmin)) {
        $result.Message = 'Administrator rights are required to create a restore point.'
        return $result
    }

    $latestBefore = Get-AOLatestRestorePoint
    if ($latestBefore) {
        $result.LatestExisting = $latestBefore
        Write-AOLog "Latest existing restore point: #$($latestBefore.SequenceNumber) '$($latestBefore.Description)'." -OnLog $OnLog
    }

    try {
        Write-AOLog "Enabling System Restore on $env:SystemDrive (if not already enabled)..." -OnLog $OnLog
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
    } catch {
        Write-AOLog "Enable-ComputerRestore reported: $($_.Exception.Message)" -Level Warning -OnLog $OnLog
        # Continue: protection may already be on, or policy may manage it.
    }

    try {
        Write-AOLog "Creating restore point '$Description'..." -OnLog $OnLog
        Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
    } catch {
        # Windows normally refuses a second restore point within 24 hours
        # (SystemRestorePointCreationFrequency). We do NOT change that
        # setting; we report it honestly and let the caller decide.
        $result.Message = "Checkpoint-Computer failed: $($_.Exception.Message) " +
            'A common cause is the Windows limit of one restore point per 24 hours.'
        Write-AOLog $result.Message -Level Error -OnLog $OnLog
        return $result
    }

    # Verify: a point with our description (or a newer sequence) must exist.
    $latestAfter = Get-AOLatestRestorePoint
    if ($latestAfter -and ($latestAfter.Description -eq $Description -or
        (-not $latestBefore) -or ($latestAfter.SequenceNumber -gt $latestBefore.SequenceNumber))) {
        $result.Success = $true
        $result.SequenceNumber = $latestAfter.SequenceNumber
        $result.Message = "Restore point #$($latestAfter.SequenceNumber) created and verified."
        Write-AOLog $result.Message -Level Success -OnLog $OnLog
    } else {
        $result.Message = 'Restore point creation could not be verified. ' +
            'Windows may have skipped it because another restore point was created within the last 24 hours.'
        Write-AOLog $result.Message -Level Error -OnLog $OnLog
    }
    return $result
}

# ------------------------------------------------------------------ actions

function Invoke-AORegistryAction {
    param([Parameter(Mandatory)]$Action)
    if (-not (Test-Path -LiteralPath $Action.path)) {
        New-Item -Path $Action.path -Force | Out-Null
    }
    $name = if ($Action.name -eq '(Default)') { '(Default)' } else { $Action.name }
    New-ItemProperty -LiteralPath $Action.path -Name $name -Value $Action.value `
        -PropertyType $Action.valueType -Force | Out-Null
}

function Invoke-AOServiceAction {
    param([Parameter(Mandatory)]$Action)
    $svc = Get-Service -Name $Action.name -ErrorAction SilentlyContinue
    if (-not $svc) { throw "Service '$($Action.name)' not found on this system." }
    Set-Service -Name $Action.name -StartupType $Action.startupType
    if ($Action.startupType -eq 'Disabled' -and $svc.Status -eq 'Running') {
        Stop-Service -Name $Action.name -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-AOTaskAction {
    param([Parameter(Mandatory)]$Action)
    $task = Get-ScheduledTask -TaskPath $Action.taskPath -TaskName $Action.taskName -ErrorAction SilentlyContinue
    if (-not $task) { throw "Scheduled task '$($Action.taskPath)$($Action.taskName)' not found." }
    Disable-ScheduledTask -TaskPath $Action.taskPath -TaskName $Action.taskName | Out-Null
}

function Invoke-AOPowerPlanAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    $guid = $script:PowerSchemes[$Action.scheme]
    if (-not $guid) { throw "Unknown power scheme: $($Action.scheme)" }
    # Ultimate Performance is hidden on many systems until duplicated.
    $listed = (& powercfg /list 2>$null) -join "`n"
    if ($listed -notmatch [regex]::Escape($guid)) {
        Write-AOLog "Power scheme $($Action.scheme) not present yet; duplicating it..." -OnLog $OnLog
        & powercfg /duplicatescheme $guid | Out-Null
    }
    & powercfg /setactive $guid
    if ($LASTEXITCODE -ne 0) { throw "powercfg /setactive failed with exit code $LASTEXITCODE." }
}

function Invoke-AOCommandAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    if ($script:SupportedCommands -notcontains $Action.command) {
        throw "Command '$($Action.command)' is not in the allowlist."
    }
    switch ($Action.command) {
        'flushDns' {
            Clear-DnsClientCache
            Write-AOLog 'DNS resolver cache flushed.' -Level Success -OnLog $OnLog
        }
        'cleanTemp' {
            $cutoff = (Get-Date).AddDays(-7)
            $folders = @($env:TEMP, (Join-Path $env:SystemRoot 'Temp')) | Select-Object -Unique
            $removed = 0; $bytes = 0
            foreach ($folder in $folders) {
                if (-not (Test-Path -LiteralPath $folder)) { continue }
                Get-ChildItem -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue |
                    Where-Object { -not $_.PSIsContainer -and $_.LastWriteTime -lt $cutoff } |
                    ForEach-Object {
                        try {
                            $bytes += $_.Length
                            Remove-Item -LiteralPath $_.FullName -Force -ErrorAction Stop
                            $removed++
                        } catch { }  # in use / no permission: skip silently
                    }
            }
            Write-AOLog ("Removed {0} old temp file(s), about {1} MB." -f $removed, [math]::Round($bytes / 1MB, 1)) -Level Success -OnLog $OnLog
        }
        'disableHibernation' {
            & powercfg /hibernate off
            if ($LASTEXITCODE -ne 0) { throw "powercfg /hibernate off failed with exit code $LASTEXITCODE." }
        }
        'disableMemoryCompression' {
            Disable-MMAgent -MemoryCompression -ErrorAction Stop
            Write-AOLog 'Memory compression disabled. Restart required.' -Level Warning -OnLog $OnLog
        }
        'disableReservedStorage' {
            Disable-WindowsReservedStorageState -ErrorAction Stop | Out-Null
            Write-AOLog 'Reserved Storage disabled.' -Level Success -OnLog $OnLog
        }
    }
}

function Invoke-AOPowerSettingAction {
    param([Parameter(Mandatory)]$Action)
    $allowed = $script:AllowedPowerSettings[$Action.subgroup]
    if (-not $allowed -or $allowed -notcontains $Action.setting) {
        throw "Power setting $($Action.subgroup)/$($Action.setting) is not in the allowlist."
    }
    & powercfg /setacvalueindex scheme_current $Action.subgroup $Action.setting $Action.acValue
    if ($LASTEXITCODE -ne 0) { throw "powercfg /setacvalueindex failed with exit code $LASTEXITCODE." }
    if ($null -ne $Action.PSObject.Properties['dcValue'] -and $null -ne $Action.dcValue) {
        & powercfg /setdcvalueindex scheme_current $Action.subgroup $Action.setting $Action.dcValue
        if ($LASTEXITCODE -ne 0) { throw "powercfg /setdcvalueindex failed with exit code $LASTEXITCODE." }
    }
    & powercfg /setactive scheme_current
    if ($LASTEXITCODE -ne 0) { throw "powercfg /setactive failed with exit code $LASTEXITCODE." }
}

function Invoke-AOBcdAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    if ($script:AllowedBcdElements -notcontains $Action.element) {
        throw "BCD element '$($Action.element)' is not in the allowlist."
    }
    if ($null -eq $Action.value) {
        & bcdedit /deletevalue '{current}' $Action.element 2>$null | Out-Null
        # Deleting a value that was never set is fine (already default).
        Write-AOLog "BCD value $($Action.element) deleted (or was not set). Restart required." -Level Warning -OnLog $OnLog
    } else {
        & bcdedit /set '{current}' $Action.element $Action.value | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "bcdedit /set $($Action.element) failed with exit code $LASTEXITCODE." }
        Write-AOLog "BCD $($Action.element)=$($Action.value) set. Restart required." -Level Warning -OnLog $OnLog
    }
}

function Invoke-AOAppxAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    $pkg = Get-AppxPackage -Name $Action.packageName -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $pkg) {
        Write-AOLog "App $($Action.packageName) is not installed; nothing to do." -OnLog $OnLog
        return
    }
    Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop
}

function Invoke-AOAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    switch ($Action.type) {
        'registry'      { Invoke-AORegistryAction -Action $Action }
        'service'       { Invoke-AOServiceAction -Action $Action }
        'scheduledTask' { Invoke-AOTaskAction -Action $Action }
        'powerPlan'     { Invoke-AOPowerPlanAction -Action $Action -OnLog $OnLog }
        'command'       { Invoke-AOCommandAction -Action $Action -OnLog $OnLog }
        'powerSetting'  { Invoke-AOPowerSettingAction -Action $Action }
        'bcdedit'       { Invoke-AOBcdAction -Action $Action -OnLog $OnLog }
        'appx'          { Invoke-AOAppxAction -Action $Action -OnLog $OnLog }
        default         { throw "Unsupported action type: $($Action.type)" }
    }
}

# ------------------------------------------------------------ apply / undo

function Invoke-AOTweaks {
    <#
    .SYNOPSIS
        Applies the selected tweaks with restore point + backup safety.
    .PARAMETER WhatIf
        Dry run: log the plan, change nothing, create no restore point.
    .PARAMETER AllowNoRestorePoint
        Continue even if the restore point could not be created/verified.
        The GUI sets this only after an explicit user confirmation.
    .OUTPUTS
        Summary object: Succeeded, Failed, Skipped, NeedsReboot, BackupDir, RestorePoint
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string[]]$TweakIds,
        [switch]$AllowNoRestorePoint,
        [scriptblock]$OnLog,
        [scriptblock]$OnProgress,   # called with (current, total, tweakName)
        $Catalog = (Get-AOCatalog)
    )

    $info = Get-AOSystemInfo
    if (-not $info.IsSupported) {
        throw "Unsupported Windows build $($info.Build). Auto Optimize 2.1.0 supports Windows 10 and 11."
    }
    $dryRun = [bool]$WhatIfPreference
    if (-not $dryRun -and -not $info.IsAdmin) {
        throw 'Administrator rights are required to apply tweaks. Run Launch-Auto-Optimize.bat, or use Preview (dry run).'
    }

    $selected = foreach ($id in $TweakIds) {
        $t = $Catalog.tweaks | Where-Object id -eq $id | Select-Object -First 1
        if (-not $t) { throw "Unknown tweak id: $id" }
        $t
    }

    $summary = [pscustomobject]@{
        DryRun = $dryRun; Succeeded = @(); Failed = @(); NeedsReboot = $false
        BackupDir = $null; RestorePoint = $null; Conflicts = @()
    }

    # Conflicting tweaks must never be applied together.
    $conflicts = @(Get-AOTweakConflicts -TweakIds $TweakIds -Catalog $Catalog)
    $summary.Conflicts = $conflicts
    if ($conflicts.Count -gt 0) {
        $pairs = ($conflicts | ForEach-Object {
            "'$($_.FirstName)' vs '$($_.SecondName)'" }) -join '; '
        if ($dryRun) {
            Write-AOLog "CONFLICT WARNING: conflicting tweaks selected together: $pairs. Applying would be refused; pick one side of each pair." -Level Warning -OnLog $OnLog
        } else {
            throw "Refusing to apply conflicting tweaks together: $pairs. Pick one side of each pair."
        }
    }

    if ($dryRun) {
        Write-AOLog '--- DRY RUN: no changes will be made ---' -Level Warning -OnLog $OnLog
        foreach ($t in $selected) {
            Write-AOLog "Would apply: $($t.name) [$($t.category), risk $($t.risk)]" -OnLog $OnLog
            foreach ($a in $t.actions) { Write-AOLog "    $(Format-AOAction $a)" -OnLog $OnLog }
        }
        $summary.Succeeded = @($selected | ForEach-Object id)
        return $summary
    }

    # 1) Restore point first. Stop if it cannot be verified.
    #    High-risk (Dangerous) tweaks make it absolutely mandatory:
    #    the explicit override is ignored for them.
    $dangerous = @($selected | Where-Object { $_.risk -eq 'High' })
    if ($dangerous.Count -gt 0) {
        Write-AOLog ("{0} Dangerous (High risk) tweak(s) selected: {1}. A verified restore point is mandatory; the no-restore-point override does not apply." -f `
            $dangerous.Count, (($dangerous | ForEach-Object name) -join '; ')) -Level Warning -OnLog $OnLog
        if ($AllowNoRestorePoint) {
            Write-AOLog 'Ignoring -AllowNoRestorePoint because Dangerous tweaks are selected.' -Level Warning -OnLog $OnLog
            $AllowNoRestorePoint = $false
        }
    }
    $rp = New-AORestorePoint -OnLog $OnLog
    $summary.RestorePoint = $rp
    if (-not $rp.Success) {
        if (-not $AllowNoRestorePoint) {
            throw "Stopped before making any change: $($rp.Message) " +
                  'Tick the explicit override in the GUI only if you accept applying without a fresh restore point.'
        }
        Write-AOLog 'WARNING: continuing WITHOUT a verified fresh restore point (explicit user override).' -Level Warning -OnLog $OnLog
    }

    # 2) Backup directory + manifest of previous values.
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backupDir = Join-Path $script:BackupRoot $stamp
    New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    $summary.BackupDir = $backupDir
    $script:LogFile = Join-Path $backupDir 'apply.log'

    $manifest = [ordered]@{
        app = 'Auto Optimize'; version = $script:Version; created = (Get-Date).ToString('o')
        computer = $env:COMPUTERNAME; osBuild = $info.Build
        restorePoint = @{ description = $rp.Description; sequenceNumber = $rp.SequenceNumber; verified = [bool]$rp.Success }
        entries = @()
    }
    foreach ($t in $selected) {
        foreach ($a in $t.actions) {
            $manifest.entries += [ordered]@{
                tweakId = $t.id; tweakName = $t.name; reversible = [bool]$t.reversible
                action = $a; before = (Get-AOActionBeforeState -Action $a)
            }
        }
    }
    $manifestPath = Join-Path $backupDir 'manifest.json'
    $manifest | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
    Write-AOLog "Backup manifest saved: $manifestPath" -Level Success -OnLog $OnLog

    # 3) Apply, isolating failures per tweak.
    $i = 0
    foreach ($t in $selected) {
        $i++
        if ($OnProgress) { & $OnProgress $i $selected.Count $t.name }
        try {
            foreach ($a in $t.actions) { Invoke-AOAction -Action $a -OnLog $OnLog }
            $summary.Succeeded += $t.id
            if ($t.requiresReboot) { $summary.NeedsReboot = $true }
            Write-AOLog "Applied: $($t.name)" -Level Success -OnLog $OnLog
        } catch {
            $summary.Failed += [pscustomobject]@{ Id = $t.id; Name = $t.name; Error = $_.Exception.Message }
            Write-AOLog "FAILED: $($t.name) - $($_.Exception.Message)" -Level Error -OnLog $OnLog
        }
    }

    Write-AOLog ("Done. Succeeded: {0}, failed: {1}.{2}" -f $summary.Succeeded.Count, $summary.Failed.Count,
        $(if ($summary.NeedsReboot) { ' A restart is recommended.' } else { '' })) -OnLog $OnLog
    $script:LogFile = $null
    return $summary
}

function Get-AOBackups {
    if (-not (Test-Path -LiteralPath $script:BackupRoot)) { return @() }
    Get-ChildItem -LiteralPath $script:BackupRoot -Directory |
        Where-Object { Test-Path (Join-Path $_.FullName 'manifest.json') } |
        Sort-Object Name -Descending |
        ForEach-Object {
            [pscustomobject]@{
                Name = $_.Name; Path = $_.FullName
                ManifestPath = Join-Path $_.FullName 'manifest.json'
                Created = $_.CreationTime
            }
        }
}

function Restore-AOBackup {
    <#
    .SYNOPSIS
        Undoes a previous apply run from its manifest.json, in reverse order.
        Registry values that did not exist before are removed again; services,
        tasks, power plan and hibernation return to their previous state.
        Removed apps and deleted temp files cannot be restored automatically
        and are reported as manual steps.
    #>
    param(
        [Parameter(Mandatory)][string]$ManifestPath,
        [scriptblock]$OnLog,
        [scriptblock]$OnProgress
    )
    if (-not (Test-AOAdmin)) { throw 'Administrator rights are required to undo changes.' }
    if (-not (Test-Path -LiteralPath $ManifestPath)) { throw "Manifest not found: $ManifestPath" }
    $manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

    $backupDir = Split-Path -Parent $ManifestPath
    $script:LogFile = Join-Path $backupDir 'undo.log'
    Write-AOLog "Undoing changes from $($manifest.created) on $($manifest.computer)..." -OnLog $OnLog

    $entries = @($manifest.entries)
    [array]::Reverse($entries)
    $restored = 0; $failed = @(); $manual = @(); $i = 0

    foreach ($entry in $entries) {
        $i++
        if ($OnProgress) { & $OnProgress $i $entries.Count $entry.tweakName }
        $a = $entry.action; $before = $entry.before
        try {
            switch ($a.type) {
                'registry' {
                    $name = if ($a.name -eq '(Default)') { '(Default)' } else { $a.name }
                    if ($before.exists) {
                        if (-not (Test-Path -LiteralPath $a.path)) { New-Item -Path $a.path -Force | Out-Null }
                        New-ItemProperty -LiteralPath $a.path -Name $name -Value $before.value `
                            -PropertyType $before.valueType -Force | Out-Null
                    } elseif (Test-Path -LiteralPath $a.path) {
                        Remove-ItemProperty -LiteralPath $a.path -Name $name -ErrorAction SilentlyContinue
                    }
                    $restored++
                }
                'service' {
                    if ($before.exists) {
                        $startType = switch ($before.startType) {
                            'Auto' { 'Automatic' } 'Automatic' { 'Automatic' }
                            'Manual' { 'Manual' } 'Disabled' { 'Disabled' }
                            default { 'Manual' }
                        }
                        Set-Service -Name $a.name -StartupType $startType
                        if ($before.status -eq 'Running') {
                            Start-Service -Name $a.name -ErrorAction SilentlyContinue
                        }
                        $restored++
                    } else { $manual += "Service $($a.name) did not exist before; nothing restored." }
                }
                'scheduledTask' {
                    if ($before.exists -and $before.state -ne 'Disabled') {
                        Enable-ScheduledTask -TaskPath $a.taskPath -TaskName $a.taskName | Out-Null
                    }
                    $restored++
                }
                'powerPlan' {
                    if ($before.activeGuid) {
                        & powercfg /setactive $before.activeGuid
                        if ($LASTEXITCODE -ne 0) { throw "powercfg /setactive $($before.activeGuid) failed." }
                    }
                    $restored++
                }
                'appx' {
                    if ($before.exists) {
                        $manual += "App $($a.packageName) was removed; reinstall it from the Microsoft Store if needed."
                    }
                }
                'powerSetting' {
                    if ($before.exists) {
                        if ($null -ne $before.acValue) {
                            & powercfg /setacvalueindex scheme_current $a.subgroup $a.setting $before.acValue
                            if ($LASTEXITCODE -ne 0) { throw 'powercfg /setacvalueindex (undo) failed.' }
                        }
                        if ($null -ne $before.dcValue) {
                            & powercfg /setdcvalueindex scheme_current $a.subgroup $a.setting $before.dcValue
                            if ($LASTEXITCODE -ne 0) { throw 'powercfg /setdcvalueindex (undo) failed.' }
                        }
                        & powercfg /setactive scheme_current | Out-Null
                        $restored++
                    } else { $manual += "Previous power setting $($a.setting) was unknown; check powercfg manually." }
                }
                'bcdedit' {
                    if ($before.exists) {
                        & bcdedit /set '{current}' $a.element $before.value | Out-Null
                        if ($LASTEXITCODE -ne 0) { throw "bcdedit /set $($a.element) (undo) failed." }
                    } else {
                        & bcdedit /deletevalue '{current}' $a.element 2>$null | Out-Null
                    }
                    Write-AOLog "BCD $($a.element) restored. Restart required." -Level Warning -OnLog $OnLog
                    $restored++
                }
                'command' {
                    if ($a.command -eq 'disableHibernation' -and $before.enabled) {
                        & powercfg /hibernate on
                        if ($LASTEXITCODE -ne 0) { throw 'powercfg /hibernate on failed.' }
                        $restored++
                    } elseif ($a.command -eq 'disableMemoryCompression' -and $before.enabled) {
                        Enable-MMAgent -MemoryCompression -ErrorAction Stop
                        Write-AOLog 'Memory compression re-enabled. Restart required.' -Level Warning -OnLog $OnLog
                        $restored++
                    } elseif ($a.command -eq 'disableReservedStorage' -and $before.enabled) {
                        Enable-WindowsReservedStorageState -ErrorAction Stop | Out-Null
                        $restored++
                    } elseif ($a.command -eq 'cleanTemp') {
                        $manual += 'Deleted temporary files cannot be restored (they were older than 7 days).'
                    }
                    # flushDns: nothing to undo.
                }
                default { $manual += "Unknown action type $($a.type) for $($entry.tweakName); skipped." }
            }
        } catch {
            $failed += [pscustomobject]@{ Tweak = $entry.tweakName; Error = $_.Exception.Message }
            Write-AOLog "Undo FAILED for $($entry.tweakName): $($_.Exception.Message)" -Level Error -OnLog $OnLog
        }
    }

    foreach ($m in $manual) { Write-AOLog "Manual step: $m" -Level Warning -OnLog $OnLog }
    Write-AOLog "Undo finished. Restored entries: $restored, failed: $($failed.Count), manual notes: $($manual.Count)." -OnLog $OnLog
    $script:LogFile = $null
    [pscustomobject]@{ Restored = $restored; Failed = $failed; Manual = $manual }
}

# ------------------------------------------------- 2.1.0 feature surface

function Get-AOVersion { return $script:Version }

function Test-AOActionApplied {
    <# Returns $true (already in desired state), $false (not applied)
       or $null (cannot be determined, e.g. one-time commands). #>
    param([Parameter(Mandatory)]$Action)
    try {
        $before = Get-AOActionBeforeState -Action $Action
        switch ($Action.type) {
            'registry' {
                if (-not $before.exists) { return $false }
                return ([string]$before.value -eq [string]$Action.value)
            }
            'service' {
                if (-not $before.exists) { return $null }
                $current = switch ($before.startType) {
                    'Auto' { 'Automatic' } 'Automatic' { 'Automatic' }
                    'Manual' { 'Manual' } 'Disabled' { 'Disabled' }
                    default { $before.startType }
                }
                return ($current -eq $Action.startupType)
            }
            'scheduledTask' {
                if (-not $before.exists) { return $null }
                return ($before.state -eq 'Disabled')
            }
            'appx' { return (-not $before.exists) }
            'powerPlan' {
                if (-not $before.activeGuid) { return $null }
                return ($before.activeGuid -eq $script:PowerSchemes[$Action.scheme])
            }
            'powerSetting' {
                if (-not $before.exists) { return $null }
                $acOk = ($before.acValue -eq $Action.acValue)
                $dcOk = $true
                if ($null -ne $Action.PSObject.Properties['dcValue'] -and $null -ne $Action.dcValue) {
                    $dcOk = ($before.dcValue -eq $Action.dcValue)
                }
                return ($acOk -and $dcOk)
            }
            'bcdedit' {
                if ($null -eq $Action.value) { return (-not $before.exists) }
                if (-not $before.exists) { return $false }
                return ([string]$before.value -eq [string]$Action.value)
            }
            'command' {
                switch ($Action.command) {
                    'disableHibernation'       { if ($before.exists) { return (-not $before.enabled) } }
                    'disableMemoryCompression' { if ($before.exists) { return (-not $before.enabled) } }
                    'disableReservedStorage'   { if ($before.exists) { return (-not $before.enabled) } }
                }
                return $null
            }
            default { return $null }
        }
    } catch { return $null }
}

function Get-AOTweakState {
    <#
    .SYNOPSIS
        Already-applied detection. Returns one object per tweak with
        State = Applied | PartiallyApplied | NotApplied | Unknown.
    #>
    param(
        [string[]]$TweakIds,
        $Catalog = (Get-AOCatalog)
    )
    $tweaks = if ($TweakIds) {
        foreach ($id in $TweakIds) {
            $t = $Catalog.tweaks | Where-Object id -eq $id | Select-Object -First 1
            if (-not $t) { throw "Unknown tweak id: $id" }
            $t
        }
    } else { @($Catalog.tweaks) }
    foreach ($t in $tweaks) {
        $applied = 0; $known = 0; $unknown = 0
        foreach ($a in $t.actions) {
            $r = Test-AOActionApplied -Action $a
            if ($null -eq $r) { $unknown++ }
            else { $known++; if ($r) { $applied++ } }
        }
        $state = if ($known -eq 0) { 'Unknown' }
            elseif ($applied -eq $known -and $unknown -eq 0) { 'Applied' }
            elseif ($applied -gt 0) { 'PartiallyApplied' }
            else { 'NotApplied' }
        [pscustomobject]@{
            Id = $t.id; Name = $t.name; State = $state
            AppliedActions = $applied; KnownActions = $known
            UnknownActions = $unknown; TotalActions = @($t.actions).Count
        }
    }
}

function Get-AOTweakConflicts {
    <# Returns conflict pairs among the selected tweak ids. #>
    param(
        [Parameter(Mandatory)][string[]]$TweakIds,
        $Catalog = (Get-AOCatalog)
    )
    $byId = @{}
    foreach ($t in $Catalog.tweaks) { $byId[$t.id] = $t }
    $selected = @{}
    foreach ($id in $TweakIds) { $selected[$id] = $true }
    $seen = @{}
    foreach ($id in $TweakIds) {
        $t = $byId[$id]
        if (-not $t) { continue }
        $conflicts = @()
        if ($null -ne $t.PSObject.Properties['conflicts'] -and $t.conflicts) {
            $conflicts = @($t.conflicts)
        }
        foreach ($otherId in $conflicts) {
            if (-not $selected.ContainsKey($otherId)) { continue }
            $key = (@($id, $otherId) | Sort-Object) -join '|'
            if ($seen.ContainsKey($key)) { continue }
            $seen[$key] = $true
            [pscustomobject]@{
                FirstId = $id; SecondId = $otherId
                FirstName = $t.name
                SecondName = if ($byId.ContainsKey($otherId)) { $byId[$otherId].name } else { $otherId }
            }
        }
    }
}

function Export-AOSelection {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string[]]$TweakIds
    )
    $payload = [ordered]@{
        app = 'Auto Optimize'; version = $script:Version
        exportedAt = (Get-Date).ToString('o'); tweakIds = @($TweakIds)
    }
    $payload | ConvertTo-Json -Depth 5 |
        Set-Content -LiteralPath $Path -Encoding UTF8
    return $Path
}

function Import-AOSelection {
    param(
        [Parameter(Mandatory)][string]$Path,
        $Catalog = (Get-AOCatalog)
    )
    if (-not (Test-Path -LiteralPath $Path)) { throw "Selection file not found: $Path" }
    $data = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    $ids = @()
    if ($null -ne $data.PSObject.Properties['tweakIds'] -and $data.tweakIds) {
        $ids = @($data.tweakIds | ForEach-Object { [string]$_ })
    }
    $known = @{}; $dangerousIds = @()
    foreach ($t in $Catalog.tweaks) {
        $known[$t.id] = $t
        if ($t.risk -eq 'High') { $dangerousIds += $t.id }
    }
    [pscustomobject]@{
        TweakIds = @($ids | Where-Object { $known.ContainsKey($_) })
        UnknownIds = @($ids | Where-Object { -not $known.ContainsKey($_) })
        DangerousIds = @($ids | Where-Object { $dangerousIds -contains $_ })
        SourceVersion = if ($null -ne $data.PSObject.Properties['version']) { $data.version } else { $null }
    }
}

function Get-AOBenchmarkSnapshot {
    <# Lightweight before/after snapshot. No FPS claims: RAM, processes,
       services, disk and uptime only. #>
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
    $boot = $os.LastBootUpTime
    [pscustomobject]@{
        app = 'Auto Optimize'; version = $script:Version
        takenAt = (Get-Date).ToString('o')
        computer = $env:COMPUTERNAME; osBuild = [int]$os.BuildNumber
        lastBootTime = if ($boot) { $boot.ToString('o') } else { $null }
        uptimeHours = if ($boot) { [math]::Round(((Get-Date) - $boot).TotalHours, 2) } else { $null }
        cpu = $cpu.Name.Trim(); cpuLoadPercent = $cpu.LoadPercentage
        ramTotalGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 2)
        ramFreeGB = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
        processCount = @(Get-Process -ErrorAction SilentlyContinue).Count
        runningServiceCount = @(Get-Service -ErrorAction SilentlyContinue |
            Where-Object { $_.Status -eq 'Running' }).Count
        systemDrive = $env:SystemDrive
        diskFreeGB = [math]::Round($disk.FreeSpace / 1GB, 2)
        diskTotalGB = [math]::Round($disk.Size / 1GB, 2)
    }
}

function Get-AOLatestBenchmarkSnapshot {
    param([string]$Directory = $script:BenchmarkRoot)
    if (-not (Test-Path -LiteralPath $Directory)) { return $null }
    $file = Get-ChildItem -LiteralPath $Directory -Filter 'benchmark-*.json' -File |
        Sort-Object Name -Descending | Select-Object -First 1
    if (-not $file) { return $null }
    try {
        $snapshot = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 |
            ConvertFrom-Json
        [pscustomobject]@{ Path = $file.FullName; Snapshot = $snapshot }
    } catch { return $null }
}

function Save-AOBenchmarkSnapshot {
    param(
        $Snapshot = (Get-AOBenchmarkSnapshot),
        [string]$Directory = $script:BenchmarkRoot
    )
    $previous = Get-AOLatestBenchmarkSnapshot -Directory $Directory
    if (-not (Test-Path -LiteralPath $Directory)) {
        New-Item -ItemType Directory -Path $Directory -Force | Out-Null
    }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $path = Join-Path $Directory "benchmark-$stamp.json"
    $Snapshot | ConvertTo-Json -Depth 5 |
        Set-Content -LiteralPath $path -Encoding UTF8
    [pscustomobject]@{ Path = $path; Snapshot = $Snapshot; Previous = $previous }
}

function Get-AOStartupApps {
    <# Startup entries from Run keys; enabled state from StartupApproved.
       Nothing is deleted: toggling only flips the approved flag. #>
    $locations = @(
        @{ Scope = 'CurrentUser'; RunPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
           ApprovedPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run' }
        @{ Scope = 'LocalMachine'; RunPath = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run'
           ApprovedPath = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run' }
        @{ Scope = 'LocalMachine32'; RunPath = 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
           ApprovedPath = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run32' }
    )
    foreach ($loc in $locations) {
        if (-not (Test-Path -LiteralPath $loc.RunPath)) { continue }
        $runKey = Get-Item -LiteralPath $loc.RunPath
        foreach ($name in $runKey.GetValueNames()) {
            if (-not $name) { continue }
            $enabled = $true
            if (Test-Path -LiteralPath $loc.ApprovedPath) {
                $approved = Get-AORegistryState -Path $loc.ApprovedPath -Name $name
                if ($approved.exists -and $approved.value -is [byte[]] -and
                    $approved.value.Length -gt 0) {
                    # Even first byte (2, 6, ...) = enabled; odd (3) = disabled.
                    $enabled = (($approved.value[0] -band 1) -eq 0)
                }
            }
            [pscustomobject]@{
                Name = $name; Scope = $loc.Scope; Enabled = $enabled
                Command = [string]$runKey.GetValue($name)
                RunPath = $loc.RunPath; ApprovedPath = $loc.ApprovedPath
            }
        }
    }
}

function Set-AOStartupAppEnabled {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][ValidateSet('CurrentUser','LocalMachine','LocalMachine32')][string]$Scope,
        [Parameter(Mandatory)][bool]$Enabled
    )
    if ($Scope -ne 'CurrentUser' -and -not (Test-AOAdmin)) {
        throw 'Administrator rights are required to change machine-wide startup apps.'
    }
    $app = Get-AOStartupApps | Where-Object {
        $_.Name -eq $Name -and $_.Scope -eq $Scope
    } | Select-Object -First 1
    if (-not $app) { throw "Startup app '$Name' ($Scope) not found." }
    if (-not (Test-Path -LiteralPath $app.ApprovedPath)) {
        New-Item -Path $app.ApprovedPath -Force | Out-Null
    }
    $bytes = [byte[]]::new(12)
    $existing = Get-AORegistryState -Path $app.ApprovedPath -Name $Name
    if ($existing.exists -and $existing.value -is [byte[]] -and
        $existing.value.Length -ge 12) {
        $bytes = [byte[]]$existing.value.Clone()
    }
    $bytes[0] = if ($Enabled) { 2 } else { 3 }
    New-ItemProperty -LiteralPath $app.ApprovedPath -Name $Name -Value $bytes `
        -PropertyType Binary -Force | Out-Null
    [pscustomobject]@{ Name = $Name; Scope = $Scope; Enabled = $Enabled }
}

function Get-AOActiveNetworkAdapters {
    @(Get-NetAdapter -ErrorAction SilentlyContinue |
        Where-Object { $_.Status -eq 'Up' } |
        ForEach-Object {
            [pscustomobject]@{
                InterfaceIndex = $_.InterfaceIndex; Name = $_.Name
                Description = $_.InterfaceDescription
            }
        })
}

function Test-AODnsLatency {
    <# Pings well-known DNS servers plus the current DNS/gateway.
       This measures ICMP round-trip to the server, not DNS query time. #>
    $targets = @(
        [pscustomobject]@{ Name = 'Cloudflare'; Address = '1.1.1.1' }
        [pscustomobject]@{ Name = 'Google'; Address = '8.8.8.8' }
        [pscustomobject]@{ Name = 'Quad9'; Address = '9.9.9.9' }
    )
    try {
        $current = @(Get-DnsClientServerAddress -AddressFamily IPv4 -ErrorAction Stop |
            ForEach-Object { $_.ServerAddresses } | Select-Object -Unique)
        foreach ($addr in $current) {
            if ($targets.Address -notcontains $addr) {
                $targets += [pscustomobject]@{ Name = 'Current DNS'; Address = $addr }
            }
        }
    } catch { }
    try {
        $gateway = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop |
            Sort-Object RouteMetric | Select-Object -First 1
        if ($gateway -and $gateway.NextHop -and $gateway.NextHop -ne '0.0.0.0' -and
            $targets.Address -notcontains $gateway.NextHop) {
            $targets += [pscustomobject]@{ Name = 'Gateway'; Address = $gateway.NextHop }
        }
    } catch { }
    foreach ($target in $targets) {
        $latency = $null; $reachable = $false
        $ping = New-Object System.Net.NetworkInformation.Ping
        try {
            $reply = $ping.Send($target.Address, 1000)
            if ($reply.Status -eq 'Success') {
                $reachable = $true; $latency = [int]$reply.RoundtripTime
            }
        } catch { } finally { $ping.Dispose() }
        [pscustomobject]@{
            Name = $target.Name; Address = $target.Address
            Reachable = $reachable; LatencyMs = $latency
        }
    }
}

function Set-AODnsServer {
    <# Sets DNS on active adapters after backing up the previous
       configuration to a manifest that Reset-AODnsServer can restore. #>
    param(
        [Parameter(Mandatory)][string[]]$ServerAddresses,
        [int[]]$InterfaceIndex
    )
    if (-not (Test-AOAdmin)) { throw 'Administrator rights are required to change DNS settings.' }
    $adapters = @(Get-AOActiveNetworkAdapters)
    if ($InterfaceIndex) {
        $adapters = @($adapters | Where-Object { $InterfaceIndex -contains $_.InterfaceIndex })
    }
    if ($adapters.Count -eq 0) { throw 'No active network adapter found.' }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backupDir = Join-Path $script:BackupRoot "Dns-$stamp"
    New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    $manifest = [ordered]@{
        app = 'Auto Optimize'; version = $script:Version
        created = (Get-Date).ToString('o'); adapters = @()
    }
    foreach ($adapter in $adapters) {
        $current = Get-DnsClientServerAddress -InterfaceIndex $adapter.InterfaceIndex `
            -AddressFamily IPv4 -ErrorAction SilentlyContinue
        $manifest.adapters += [ordered]@{
            interfaceIndex = $adapter.InterfaceIndex; name = $adapter.Name
            serverAddresses = if ($current) { @($current.ServerAddresses) } else { @() }
        }
    }
    $manifestPath = Join-Path $backupDir 'dns-manifest.json'
    $manifest | ConvertTo-Json -Depth 6 |
        Set-Content -LiteralPath $manifestPath -Encoding UTF8
    foreach ($adapter in $adapters) {
        Set-DnsClientServerAddress -InterfaceIndex $adapter.InterfaceIndex `
            -ServerAddresses $ServerAddresses -ErrorAction Stop
    }
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    [pscustomobject]@{
        ServerAddresses = @($ServerAddresses); Adapters = @($adapters)
        ManifestPath = $manifestPath
    }
}

function Reset-AODnsServer {
    <# With -ManifestPath restores the backed-up DNS; without it,
       resets active adapters to automatic (DHCP) DNS. #>
    param([string]$ManifestPath)
    if (-not (Test-AOAdmin)) { throw 'Administrator rights are required to change DNS settings.' }
    if ($ManifestPath) {
        if (-not (Test-Path -LiteralPath $ManifestPath)) {
            throw "DNS manifest not found: $ManifestPath"
        }
        $manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 |
            ConvertFrom-Json
        foreach ($adapter in @($manifest.adapters)) {
            $addresses = @($adapter.serverAddresses)
            if ($addresses.Count -gt 0) {
                Set-DnsClientServerAddress -InterfaceIndex $adapter.interfaceIndex `
                    -ServerAddresses $addresses -ErrorAction Stop
            } else {
                Set-DnsClientServerAddress -InterfaceIndex $adapter.interfaceIndex `
                    -ResetServerAddresses -ErrorAction Stop
            }
        }
    } else {
        foreach ($adapter in @(Get-AOActiveNetworkAdapters)) {
            Set-DnsClientServerAddress -InterfaceIndex $adapter.InterfaceIndex `
                -ResetServerAddresses -ErrorAction Stop
        }
    }
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    [pscustomobject]@{ Reset = $true; ManifestPath = $ManifestPath }
}

function Get-AORestorePoints {
    try {
        @(Get-ComputerRestorePoint -ErrorAction Stop |
            Sort-Object SequenceNumber -Descending |
            ForEach-Object {
                $created = $null
                try {
                    $created = [System.Management.ManagementDateTimeConverter]::ToDateTime($_.CreationTime)
                } catch { $created = $_.CreationTime }
                [pscustomobject]@{
                    SequenceNumber = $_.SequenceNumber
                    Description = $_.Description
                    CreationTime = $created
                    RestorePointType = $_.RestorePointType
                }
            })
    } catch { return @() }
}

function Test-AOUpdate {
    <# Notify-only update check against GitHub Releases. Never installs. #>
    param([string]$CurrentVersion = $script:Version)
    $result = [pscustomobject]@{
        CurrentVersion = $CurrentVersion; LatestVersion = $null
        UpdateAvailable = $false; ReleaseUrl = $null; Message = ''
    }
    try {
        $headers = @{ 'User-Agent' = "AutoOptimize/$CurrentVersion (by minh3197)" }
        $release = Invoke-RestMethod -Method Get -TimeoutSec 10 -Headers $headers `
            -Uri 'https://api.github.com/repos/minh3197/Auto-Optimize-Prenium-Tweaks/releases/latest'
        $tag = [string]$release.tag_name
        $latest = $tag.TrimStart('v','V')
        $result.LatestVersion = $latest
        $result.ReleaseUrl = [string]$release.html_url
        try {
            $result.UpdateAvailable = ([version]$latest -gt [version]$CurrentVersion)
        } catch { $result.UpdateAvailable = ($latest -ne $CurrentVersion) }
        $result.Message = if ($result.UpdateAvailable) {
            "Update available: $latest (you have $CurrentVersion)."
        } else { "You are on the latest release ($CurrentVersion)." }
    } catch {
        $result.Message = "Update check failed (offline or no release yet): $($_.Exception.Message)"
    }
    return $result
}

# --------------------------------------------------------------- maintenance

function Invoke-AOMaintenance {
    <# Optional, separate from tweaks: DISM RestoreHealth and/or SFC scan.
       Runs in the current console so progress is visible; can take a while. #>
    param(
        [ValidateSet('SFC','DISM','Both')][string]$Tool = 'Both',
        [scriptblock]$OnLog
    )
    if (-not (Test-AOAdmin)) { throw 'Administrator rights are required for SFC/DISM.' }
    if ($Tool -in 'DISM','Both') {
        Write-AOLog 'Running DISM /Online /Cleanup-Image /RestoreHealth ...' -OnLog $OnLog
        & "$env:SystemRoot\System32\Dism.exe" /Online /Cleanup-Image /RestoreHealth
        Write-AOLog "DISM finished with exit code $LASTEXITCODE." -OnLog $OnLog
    }
    if ($Tool -in 'SFC','Both') {
        Write-AOLog 'Running sfc /scannow ...' -OnLog $OnLog
        & "$env:SystemRoot\System32\sfc.exe" /scannow
        Write-AOLog "SFC finished with exit code $LASTEXITCODE." -OnLog $OnLog
    }
}

# --------------------------------------------------------------- system audit

function Get-AOSystemAudit {
    <# Read-only audit: display refresh rate, GPUs (vendor branch), RAM,
       disk free space and Restore Point status. Changes nothing. #>
    $lines = [System.Collections.Generic.List[string]]::new()
    try {
        foreach ($gpu in @(Get-CimInstance Win32_VideoController -ErrorAction Stop)) {
            $branch = if ($gpu.Name -match 'NVIDIA|GeForce|RTX|GTX|Quadro') { 'NVIDIA (discrete)' }
                      elseif ($gpu.Name -match 'AMD|Radeon') { 'AMD (integrated or discrete)' }
                      elseif ($gpu.Name -match 'Intel|Arc|Iris|UHD') { 'Intel (integrated or Arc)' }
                      else { 'Unknown / virtual (generic tweaks only)' }
            $lines.Add("🎮 GPU: $($gpu.Name) — branch: $branch; driver $($gpu.DriverVersion)")
            if ($gpu.CurrentRefreshRate) {
                $hz = [int]$gpu.CurrentRefreshRate
                $lines.Add("🖥️ Display: $($gpu.CurrentHorizontalResolution)x$($gpu.CurrentVerticalResolution) @ $hz Hz")
                if ($hz -le 60) {
                    $lines.Add('⚠️ Refresh rate is 60 Hz or lower. If your monitor supports 120/144/165/240 Hz, raise it in Windows Settings > System > Display > Advanced display.')
                }
            }
        }
    } catch { $lines.Add("🎮 GPU audit unavailable: $($_.Exception.Message)") }
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $totalGb = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        $freeGb = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
        $lines.Add("🧠 RAM: $freeGb / $totalGb GB free")
        if ($totalGb -le 8) { $lines.Add('⚠️ 8 GB RAM or less: prefer Safe/Balanced, keep background apps minimal, integrated GPU shares this RAM.') }
    } catch { }
    try {
        foreach ($disk in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop)) {
            $free = [math]::Round($disk.FreeSpace / 1GB); $size = [math]::Round($disk.Size / 1GB)
            $lines.Add("💾 Disk $($disk.DeviceID) $free / $size GB free")
            if ($size -gt 0 -and ($free / $size) -lt 0.1) { $lines.Add("⚠️ Disk $($disk.DeviceID) is over 90% full; Windows and games slow down when the system drive is nearly full.") }
        }
    } catch { }
    try {
        $rp = @(Get-AORestorePoints)
        $lines.Add("⏪ Restore Points available: $($rp.Count)")
        if ($rp.Count -eq 0) { $lines.Add('⚠️ No Restore Point exists yet. Create one before applying tweaks.') }
    } catch { $lines.Add('⏪ Restore Point status could not be read (admin rights may be needed).') }
    return $lines.ToArray()
}


# --------------------------------------------------------------- RAM + ping tools

function Get-AOTopMemoryProcesses {
    <# Read-only: top processes by working set, grouped by name. #>
    param([int]$Top = 15)
    Get-Process -ErrorAction SilentlyContinue |
        Group-Object ProcessName |
        ForEach-Object {
            [pscustomobject]@{
                Name = $_.Name
                Count = $_.Count
                MemoryMB = [math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB)
            }
        } |
        Sort-Object MemoryMB -Descending |
        Select-Object -First $Top
}

function Test-AOPing {
    <# Read-only ping/jitter check: gateway, Cloudflare, Google. #>
    param([int]$Count = 4)
    $targets = [System.Collections.Generic.List[string]]::new()
    try {
        $gw = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop |
            Sort-Object RouteMetric | Select-Object -First 1 -ExpandProperty NextHop
        if ($gw -and $gw -ne '0.0.0.0') { $targets.Add($gw) }
    } catch { }
    $targets.Add('1.1.1.1'); $targets.Add('8.8.8.8')
    $results = foreach ($target in $targets) {
        try {
            $replies = @(Test-Connection -ComputerName $target -Count $Count -ErrorAction Stop)
            $times = @($replies | ForEach-Object { $_.ResponseTime })
            $avg = [math]::Round(($times | Measure-Object -Average).Average, 1)
            $jitter = if ($times.Count -gt 1) {
                [math]::Round((($times | Measure-Object -Maximum).Maximum -
                               ($times | Measure-Object -Minimum).Minimum), 1)
            } else { 0 }
            [pscustomobject]@{ Target = $target; AverageMs = $avg; JitterMs = $jitter; Lost = ($Count - $times.Count) }
        } catch {
            [pscustomobject]@{ Target = $target; AverageMs = $null; JitterMs = $null; Lost = $Count }
        }
    }
    return $results
}


# --------------------------------------------------------------- cache report

function Get-AOFolderSizeMB {
    param([string]$Path, [string]$Filter = '*')
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return $null }
    try {
        $sum = (Get-ChildItem -LiteralPath $Path -Filter $Filter -File -Recurse -Force -ErrorAction SilentlyContinue |
            Measure-Object Length -Sum).Sum
        if ($null -eq $sum) { $sum = 0 }
        return [math]::Round($sum / 1MB, 1)
    } catch { return $null }
}

function Get-AOCacheReport {
    <# Read-only size report for well-known caches. Deletes nothing;
       the user decides what to clean (Storage Sense / Disk Cleanup). #>
    $items = @(
        @{ Label = '🗑️ User temp files';        Path = $env:TEMP }
        @{ Label = '🗑️ Windows temp files';     Path = "$env:SystemRoot\Temp" }
        @{ Label = '🔄 Windows Update download cache'; Path = "$env:SystemRoot\SoftwareDistribution\Download" }
        @{ Label = '📦 Delivery Optimization cache';   Path = "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache" }
        @{ Label = '🖼️ Thumbnail/icon caches';  Path = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"; Filter = '*cache*.db' }
        @{ Label = '💥 App crash dumps';        Path = "$env:LOCALAPPDATA\CrashDumps" }
        @{ Label = '💥 Windows minidumps';      Path = "$env:SystemRoot\Minidump" }
        @{ Label = '🎮 DirectX shader cache';   Path = "$env:LOCALAPPDATA\D3DSCache" }
        @{ Label = '🟢 NVIDIA DX shader cache'; Path = "$env:LOCALAPPDATA\NVIDIA\DXCache" }
        @{ Label = '🟢 NVIDIA GL shader cache'; Path = "$env:LOCALAPPDATA\NVIDIA\GLCache" }
        @{ Label = '🔴 AMD DX shader cache';    Path = "$env:LOCALAPPDATA\AMD\DxCache" }
        @{ Label = '🔴 AMD GL shader cache';    Path = "$env:LOCALAPPDATA\AMD\GLCache" }
        @{ Label = '🔵 Intel shader cache';     Path = "$env:LOCALAPPDATA\Intel\ShaderCache" }
    )
    $results = foreach ($item in $items) {
        $filter = if ($item.Filter) { $item.Filter } else { '*' }
        $size = Get-AOFolderSizeMB -Path $item.Path -Filter $filter
        [pscustomobject]@{ Label = $item.Label; Path = $item.Path; SizeMB = $size }
    }
    return $results
}

# --------------------------------------------------------------- smart scan

function Get-AOSmartScan {
    <# Hardware-aware recommendations with reasons. Read-only: never
       applies anything and never recommends Dangerous tweaks. #>
    $info = Get-AOSystemInfo
    $lines = [System.Collections.Generic.List[string]]::new()
    $suggested = [System.Collections.Generic.List[string]]::new()
    $profile = 'Balanced'

    $isLaptop = $false
    try { $isLaptop = [bool](Get-CimInstance Win32_Battery -ErrorAction Stop) } catch { }
    $diskType = 'Unknown'
    try {
        $physical = Get-PhysicalDisk -ErrorAction Stop | Select-Object -First 1
        if ($physical.MediaType) { $diskType = [string]$physical.MediaType }
    } catch { }
    $gpuNames = @()
    $refresh = 0
    try {
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction Stop)
        $gpuNames = @($gpus | ForEach-Object { $_.Name })
        $refresh = ($gpus | Measure-Object CurrentRefreshRate -Maximum).Maximum
    } catch { }
    $hasDiscreteGpu = [bool]($gpuNames -match 'NVIDIA|GeForce|RTX|GTX|Radeon RX|Arc')
    $startupEnabled = 0
    try { $startupEnabled = @(Get-AOStartupApps | Where-Object { $_.Enabled }).Count } catch { }
    $restorePoints = 0
    try { $restorePoints = @(Get-AORestorePoints).Count } catch { }

    $lines.Add("🧠 Smart Scan: $($info.OSName) build $($info.Build), $($info.CPU), RAM $($info.RAMFreeGB)/$($info.RAMTotalGB) GB free, disk $diskType $($info.DiskFreeGB)/$($info.DiskTotalGB) GB free.")
    if ($gpuNames.Count) { $lines.Add("🎮 GPU: $($gpuNames -join '; ') @ $refresh Hz") }
    if ($isLaptop) { $lines.Add('🔋 Laptop detected: battery-friendly choices preferred over Ultimate Performance.') }

    if ($info.RAMTotalGB -le 8) {
        $profile = 'Lightweight'
        $lines.Add('⚠️ 8 GB RAM or less: Lightweight profile recommended; background apps and Edge tabs hurt the most here.')
        foreach ($id in 'edge-sleeping-tabs-on','background-apps-off','widgets-off','copilot-off','transparency-off') { $suggested.Add($id) }
    } elseif ($hasDiscreteGpu -and $info.RAMTotalGB -ge 16 -and -not $isLaptop) {
        $profile = 'Gaming'
        $lines.Add('🎮 Discrete GPU + 16 GB+ RAM desktop: Gaming profile recommended.')
        foreach ($id in 'game-mode','game-bar-capture-off','mouse-acceleration-off','cooling-policy-active','wlan-power-max-performance') { $suggested.Add($id) }
    } else {
        $lines.Add('⚖️ Balanced profile recommended for this machine.')
        foreach ($id in 'game-mode','startup-delay-off','storage-sense-on','restore-point-frequency-anytime') { $suggested.Add($id) }
    }
    if ($diskType -match 'HDD') {
        $lines.Add('💾 Mechanical HDD detected: indexing/temp churn is expensive; consider an SSD upgrade above all else.')
        foreach ($id in 'svc-sysmain','thumbnail-cache-off','clean-temp-7d','storage-sense-on') {
            if (-not $suggested.Contains($id)) { $suggested.Add($id) }
        }
    }
    if ($isLaptop) {
        foreach ($id in 'processor-min-state-5','wake-timers-important-only','display-timeout-10min') {
            if (-not $suggested.Contains($id)) { $suggested.Add($id) }
        }
    }
    if ($refresh -and $refresh -le 60) {
        $lines.Add('🖥️ Display is at 60 Hz or lower. If the monitor supports more, raise it in Settings > System > Display > Advanced display before chasing FPS tweaks.')
    }
    if ($startupEnabled -gt 10) {
        $lines.Add("🚀 $startupEnabled startup apps are enabled. Open Startup manager and disable what you do not need at sign-in.")
    }
    if ($restorePoints -eq 0) {
        $lines.Add('⏪ No Restore Point exists yet. Create one before applying anything.')
        if (-not $suggested.Contains('restore-point-frequency-anytime')) { $suggested.Add('restore-point-frequency-anytime') }
    }
    if ($info.DiskTotalGB -gt 0 -and ($info.DiskFreeGB / $info.DiskTotalGB) -lt 0.1) {
        $lines.Add('💾 System drive is over 90% full. Run the Cache report tool and free space first; tweaks cannot fix a full disk.')
    }
    $lines.Add("🎛️ Recommended profile: $profile. Smart Scan only selects it for review - nothing is applied until you Preview and Apply yourself.")
    [pscustomobject]@{
        RecommendedProfile = $profile
        Lines = $lines.ToArray()
        SuggestedTweakIds = $suggested.ToArray()
    }
}

Export-ModuleMember -Function @(
    'Test-AOAdmin','Get-AOSystemInfo','Get-AOCatalog','Get-AOTweaksForProfile',
    'Get-AOTweakPreview','New-AORestorePoint','Get-AOLatestRestorePoint',
    'Invoke-AOTweaks','Get-AOBackups','Restore-AOBackup','Invoke-AOMaintenance',
    'Format-AOAction','Get-AOVersion','Get-AOTweakState','Get-AOTweakConflicts',
    'Export-AOSelection','Import-AOSelection','Get-AOBenchmarkSnapshot',
    'Save-AOBenchmarkSnapshot','Get-AOLatestBenchmarkSnapshot',
    'Get-AOStartupApps','Set-AOStartupAppEnabled','Get-AOActiveNetworkAdapters',
    'Test-AODnsLatency','Set-AODnsServer','Reset-AODnsServer',
    'Get-AORestorePoints','Test-AOUpdate','Get-AOSystemAudit','Get-AOTopMemoryProcesses','Test-AOPing',
    'Get-AOCacheReport','Get-AOSmartScan'
)

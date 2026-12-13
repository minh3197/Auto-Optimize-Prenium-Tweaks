<#
.SYNOPSIS
    Auto Optimize 2.1.0.1 engine (clean-room rewrite).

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
$script:Version      = '2.1.0.1'
$script:BackupRoot   = Join-Path $env:ProgramData 'AutoOptimize\Backups'
$script:BenchmarkRoot = Join-Path $env:ProgramData 'AutoOptimize\Benchmarks'
$script:LogFile = $null
$script:Language = 'EN'
function Set-AOEngineLanguage {
    param([ValidateSet('EN','VI')][string]$Language)
    $script:Language = $Language
}
function Get-AOEngineLanguage { return $script:Language }
function AOText {
    param([Parameter(Mandatory)][string]$English, [Parameter(Mandatory)][string]$Vietnamese)
    if ($script:Language -eq 'VI') { return $Vietnamese }
    return $English
}
function Get-AOTweakDisplayName {
    param([Parameter(Mandatory)]$Tweak)
    if ($script:Language -eq 'VI' -and $null -ne $Tweak.PSObject.Properties['nameVi'] -and $Tweak.nameVi) {
        return [string]$Tweak.nameVi
    }
    return [string]$Tweak.name
}
function Get-AOCategoryDisplayName {
    param([Parameter(Mandatory)][string]$Category)
    if ($script:Language -ne 'VI') { return $Category }
    switch ($Category) {
        'Gaming' { 'Chơi game' }
        'Power' { 'Nguồn điện' }
        'Visual' { 'Giao diện' }
        'Explorer' { 'File Explorer' }
        'Input' { 'Chuột và bàn phím' }
        'System' { 'Hệ thống' }
        'Privacy' { 'Quyền riêng tư' }
        'Shell' { 'Giao diện Windows' }
        'Background' { 'Chạy nền' }
        'Startup' { 'Khởi động' }
        'Network' { 'Mạng' }
        'Disk' { 'Ổ đĩa' }
        'Services' { 'Dịch vụ' }
        'Scheduled tasks' { 'Tác vụ hẹn giờ' }
        'App removal' { 'Gỡ ứng dụng' }
        '⚠️ Dangerous (Advanced)' { '⚠️ Nguy hiểm (Nâng cao)' }
        default { $Category }
    }
}
function Get-AORiskDisplayName {
    param([Parameter(Mandatory)][string]$Risk)
    if ($script:Language -ne 'VI') { return $Risk }
    switch ($Risk) { 'Low' { 'Thấp' } 'Medium' { 'Trung bình' } 'High' { 'Cao' } default { $Risk } }
}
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
    if (-not (Test-Path -LiteralPath $Path)) { throw (AOText "Tweak catalog not found: $Path" "Không tìm thấy danh mục tweak: $Path") }
    $catalog = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $catalog.tweaks) { throw (AOText "Tweak catalog is empty or invalid: $Path" "Danh mục tweak trống hoặc không hợp lệ: $Path") }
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
        default { [ordered]@{ exists = $true; note = (AOText 'One-time action; nothing to restore.' 'Thao tác một lần; không có gì để khôi phục.') } }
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
        default { throw (AOText "Unsupported action type: $($Action.type)" "Loại thao tác không được hỗ trợ: $($Action.type)") }
    }
}

function Format-AOAction {
    param([Parameter(Mandatory)]$Action)
    switch ($Action.type) {
        'registry'      { AOText "Set $($Action.path) [$($Action.name)] = $($Action.value) ($($Action.valueType))" "Đặt $($Action.path) [$($Action.name)] = $($Action.value) ($($Action.valueType))" }
        'service'       { AOText "Set service '$($Action.name)' startup type to $($Action.startupType)" "Đặt kiểu khởi động của dịch vụ '$($Action.name)' thành $($Action.startupType)" }
        'scheduledTask' { AOText "Disable scheduled task $($Action.taskPath)$($Action.taskName)" "Tắt tác vụ hẹn giờ $($Action.taskPath)$($Action.taskName)" }
        'powerPlan'     { AOText "Activate $($Action.scheme) power plan" "Kích hoạt gói nguồn $($Action.scheme)" }
        'appx'          { AOText "Uninstall app package $($Action.packageName) (current user)" "Gỡ gói ứng dụng $($Action.packageName) (người dùng hiện tại)" }
        'powerSetting'  { AOText "Set power setting $($Action.setting) (subgroup $($Action.subgroup)) AC=$($Action.acValue) on the active scheme" "Đặt cài đặt nguồn $($Action.setting) (nhóm $($Action.subgroup)) AC=$($Action.acValue) cho gói đang dùng" }
        'bcdedit'       {
            if ($null -eq $Action.value) { AOText "Delete BCD value $($Action.element) from {current} (restart required)" "Xóa giá trị BCD $($Action.element) khỏi {current} (cần khởi động lại)" }
            else { AOText "Set BCD $($Action.element)=$($Action.value) on {current} (restart required)" "Đặt BCD $($Action.element)=$($Action.value) cho {current} (cần khởi động lại)" }
        }
        'command' {
            switch ($Action.command) {
                'flushDns'                 { AOText 'Flush the DNS resolver cache' 'Xóa bộ nhớ đệm phân giải DNS' }
                'cleanTemp'                { AOText 'Delete temporary files older than 7 days' 'Xóa tệp tạm cũ hơn 7 ngày' }
                'disableHibernation'       { AOText 'Disable hibernation (also disables Fast Startup)' 'Tắt chế độ ngủ đông (đồng thời tắt Fast Startup)' }
                'disableMemoryCompression' { AOText 'Disable memory compression (restart required)' 'Tắt nén bộ nhớ (cần khởi động lại)' }
                'disableReservedStorage'   { AOText 'Disable Windows Reserved Storage' 'Tắt Windows Reserved Storage' }
                default                    { AOText "Run command $($Action.command)" "Chạy lệnh $($Action.command)" }
            }
        }
        default { AOText "Unknown action $($Action.type)" "Thao tác không xác định $($Action.type)" }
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
        if (-not $tweak) { throw (AOText "Unknown tweak id: $id" "Không biết mã tweak: $id") }
        $lines = foreach ($action in $tweak.actions) {
            $before = Get-AOActionBeforeState -Action $action
            $beforeText = switch ($action.type) {
                'registry' { if ($before.exists) { "current: $($before.value)" } else { (AOText 'current: (not set)' 'hiện tại: (chưa đặt)') } }
                'service'  { if ($before.exists) { "current: $($before.startType)/$($before.status)" } else { (AOText 'current: (service not found)' 'hiện tại: (không tìm thấy dịch vụ)') } }
                'appx'     { if ($before.exists) { (AOText 'current: installed' 'hiện tại: đã cài') } else { (AOText 'current: not installed' 'hiện tại: chưa cài') } }
                'powerSetting' { if ($before.exists) { "current: AC=$($before.acValue) DC=$($before.dcValue)" } else { (AOText 'current: (unknown)' 'hiện tại: (không rõ)') } }
                'bcdedit'  { if ($before.exists) { "current: $($before.value)" } else { (AOText 'current: (not set)' 'hiện tại: (chưa đặt)') } }
                default    { '' }
            }
            if ($beforeText) { "$(Format-AOAction $action)  [$beforeText]" } else { Format-AOAction $action }
        }
        [pscustomobject]@{
            Id = $tweak.id; Name = (Get-AOTweakDisplayName $tweak); Category = (Get-AOCategoryDisplayName $tweak.category)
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
        [string]$Description = ("Auto Optimize 2.1.0.1 - before tweaks - {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')),
        [scriptblock]$OnLog
    )
    $result = @{ Success = $false; Description = $Description; SequenceNumber = $null; Message = ''; LatestExisting = $null }

    if (-not (Test-AOAdmin)) {
        $result.Message = AOText 'Administrator rights are required to create a restore point.' 'Cần quyền quản trị để tạo điểm khôi phục.'
        return $result
    }

    $latestBefore = Get-AOLatestRestorePoint
    if ($latestBefore) {
        $result.LatestExisting = $latestBefore
        Write-AOLog (AOText "Latest existing restore point: #$($latestBefore.SequenceNumber) '$($latestBefore.Description)'." "Điểm khôi phục gần nhất hiện có: #$($latestBefore.SequenceNumber) '$($latestBefore.Description)'.") -OnLog $OnLog
    }

    try {
        Write-AOLog (AOText "Enabling System Restore on $env:SystemDrive (if not already enabled)..." "Đang bật System Restore trên $env:SystemDrive (nếu chưa bật)...") -OnLog $OnLog
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
    } catch {
        Write-AOLog (AOText "Enable-ComputerRestore reported: $($_.Exception.Message)" "Enable-ComputerRestore báo: $($_.Exception.Message)") -Level Warning -OnLog $OnLog
        # Continue: protection may already be on, or policy may manage it.
    }

    try {
        Write-AOLog (AOText "Creating restore point '$Description'..." "Đang tạo điểm khôi phục '$Description'...") -OnLog $OnLog
        Checkpoint-Computer -Description $Description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
    } catch {
        # Windows normally refuses a second restore point within 24 hours
        # (SystemRestorePointCreationFrequency). We do NOT change that
        # setting; we report it honestly and let the caller decide.
        $result.Message = (AOText "Checkpoint-Computer failed: $($_.Exception.Message) A common cause is the Windows limit of one restore point per 24 hours." "Checkpoint-Computer thất bại: $($_.Exception.Message) Nguyên nhân thường gặp là giới hạn của Windows: chỉ một điểm khôi phục trong 24 giờ.")
        Write-AOLog $result.Message -Level Error -OnLog $OnLog
        return $result
    }

    # Verify: a point with our description (or a newer sequence) must exist.
    $latestAfter = Get-AOLatestRestorePoint
    if ($latestAfter -and ($latestAfter.Description -eq $Description -or
        (-not $latestBefore) -or ($latestAfter.SequenceNumber -gt $latestBefore.SequenceNumber))) {
        $result.Success = $true
        $result.SequenceNumber = $latestAfter.SequenceNumber
        $result.Message = AOText "Restore point #$($latestAfter.SequenceNumber) created and verified." "Đã tạo và xác minh điểm khôi phục #$($latestAfter.SequenceNumber)."
        Write-AOLog $result.Message -Level Success -OnLog $OnLog
    } else {
        $result.Message = AOText 'Restore point creation could not be verified. Windows may have skipped it because another restore point was created within the last 24 hours.' 'Không xác minh được việc tạo điểm khôi phục. Windows có thể đã bỏ qua vì một điểm khôi phục khác đã được tạo trong 24 giờ qua.'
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
    if (-not $svc) { throw (AOText "Service '$($Action.name)' not found on this system." "Không tìm thấy dịch vụ '$($Action.name)' trên hệ thống này.") }
    Set-Service -Name $Action.name -StartupType $Action.startupType
    if ($Action.startupType -eq 'Disabled' -and $svc.Status -eq 'Running') {
        Stop-Service -Name $Action.name -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-AOTaskAction {
    param([Parameter(Mandatory)]$Action)
    $task = Get-ScheduledTask -TaskPath $Action.taskPath -TaskName $Action.taskName -ErrorAction SilentlyContinue
    if (-not $task) { throw (AOText "Scheduled task '$($Action.taskPath)$($Action.taskName)' not found." "Không tìm thấy tác vụ hẹn giờ '$($Action.taskPath)$($Action.taskName)'.") }
    Disable-ScheduledTask -TaskPath $Action.taskPath -TaskName $Action.taskName | Out-Null
}

function Invoke-AOPowerPlanAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    $guid = $script:PowerSchemes[$Action.scheme]
    if (-not $guid) { throw (AOText "Unknown power scheme: $($Action.scheme)" "Không biết gói nguồn: $($Action.scheme)") }
    # Ultimate Performance is hidden on many systems until duplicated.
    $listed = (& powercfg /list 2>$null) -join "`n"
    if ($listed -notmatch [regex]::Escape($guid)) {
        Write-AOLog (AOText "Power scheme $($Action.scheme) not present yet; duplicating it..." "Gói nguồn $($Action.scheme) chưa có; đang nhân bản...") -OnLog $OnLog
        & powercfg /duplicatescheme $guid | Out-Null
    }
    & powercfg /setactive $guid
    if ($LASTEXITCODE -ne 0) { throw (AOText "powercfg /setactive failed with exit code $LASTEXITCODE." "powercfg /setactive thất bại với mã thoát $LASTEXITCODE.") }
}

function Invoke-AOCommandAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    if ($script:SupportedCommands -notcontains $Action.command) {
        throw (AOText "Command '$($Action.command)' is not in the allowlist." "Lệnh '$($Action.command)' không nằm trong danh sách cho phép.")
    }
    switch ($Action.command) {
        'flushDns' {
            Clear-DnsClientCache
            Write-AOLog (AOText 'DNS resolver cache flushed.' 'Đã xóa bộ nhớ đệm phân giải DNS.') -Level Success -OnLog $OnLog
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
            Write-AOLog ((AOText "Removed {0} old temp file(s), about {1} MB." "Đã xóa {0} tệp tạm cũ, khoảng {1} MB.") -f $removed, [math]::Round($bytes / 1MB, 1)) -Level Success -OnLog $OnLog
        }
        'disableHibernation' {
            & powercfg /hibernate off
            if ($LASTEXITCODE -ne 0) { throw (AOText "powercfg /hibernate off failed with exit code $LASTEXITCODE." "powercfg /hibernate off thất bại với mã thoát $LASTEXITCODE.") }
        }
        'disableMemoryCompression' {
            Disable-MMAgent -MemoryCompression -ErrorAction Stop
            Write-AOLog (AOText 'Memory compression disabled. Restart required.' 'Đã tắt nén bộ nhớ. Cần khởi động lại.') -Level Warning -OnLog $OnLog
        }
        'disableReservedStorage' {
            Disable-WindowsReservedStorageState -ErrorAction Stop | Out-Null
            Write-AOLog (AOText 'Reserved Storage disabled.' 'Đã tắt Reserved Storage.') -Level Success -OnLog $OnLog
        }
    }
}

function Invoke-AOPowerSettingAction {
    param([Parameter(Mandatory)]$Action)
    $allowed = $script:AllowedPowerSettings[$Action.subgroup]
    if (-not $allowed -or $allowed -notcontains $Action.setting) {
        throw (AOText "Power setting $($Action.subgroup)/$($Action.setting) is not in the allowlist." "Cài đặt nguồn $($Action.subgroup)/$($Action.setting) không nằm trong danh sách cho phép.")
    }
    & powercfg /setacvalueindex scheme_current $Action.subgroup $Action.setting $Action.acValue
    if ($LASTEXITCODE -ne 0) { throw (AOText "powercfg /setacvalueindex failed with exit code $LASTEXITCODE." "powercfg /setacvalueindex thất bại với mã thoát $LASTEXITCODE.") }
    if ($null -ne $Action.PSObject.Properties['dcValue'] -and $null -ne $Action.dcValue) {
        & powercfg /setdcvalueindex scheme_current $Action.subgroup $Action.setting $Action.dcValue
        if ($LASTEXITCODE -ne 0) { throw (AOText "powercfg /setdcvalueindex failed with exit code $LASTEXITCODE." "powercfg /setdcvalueindex thất bại với mã thoát $LASTEXITCODE.") }
    }
    & powercfg /setactive scheme_current
    if ($LASTEXITCODE -ne 0) { throw (AOText "powercfg /setactive failed with exit code $LASTEXITCODE." "powercfg /setactive thất bại với mã thoát $LASTEXITCODE.") }
}

function Invoke-AOBcdAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    if ($script:AllowedBcdElements -notcontains $Action.element) {
        throw (AOText "BCD element '$($Action.element)' is not in the allowlist." "Phần tử BCD '$($Action.element)' không nằm trong danh sách cho phép.")
    }
    if ($null -eq $Action.value) {
        & bcdedit /deletevalue '{current}' $Action.element 2>$null | Out-Null
        # Deleting a value that was never set is fine (already default).
        Write-AOLog (AOText "BCD value $($Action.element) deleted (or was not set). Restart required." "Đã xóa giá trị BCD $($Action.element) (hoặc chưa từng được đặt). Cần khởi động lại.") -Level Warning -OnLog $OnLog
    } else {
        & bcdedit /set '{current}' $Action.element $Action.value | Out-Null
        if ($LASTEXITCODE -ne 0) { throw (AOText "bcdedit /set $($Action.element) failed with exit code $LASTEXITCODE." "bcdedit /set $($Action.element) thất bại với mã thoát $LASTEXITCODE.") }
        Write-AOLog (AOText "BCD $($Action.element)=$($Action.value) set. Restart required." "Đã đặt BCD $($Action.element)=$($Action.value). Cần khởi động lại.") -Level Warning -OnLog $OnLog
    }
}

function Invoke-AOAppxAction {
    param([Parameter(Mandatory)]$Action, [scriptblock]$OnLog)
    $pkg = Get-AppxPackage -Name $Action.packageName -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $pkg) {
        Write-AOLog (AOText "App $($Action.packageName) is not installed; nothing to do." "Ứng dụng $($Action.packageName) chưa được cài; không cần làm gì.") -OnLog $OnLog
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
        default         { throw (AOText "Unsupported action type: $($Action.type)" "Loại thao tác không được hỗ trợ: $($Action.type)") }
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
        throw (AOText "Unsupported Windows build $($info.Build). Auto Optimize 2.1.0.1 supports Windows 10 and 11." "Bản dựng Windows $($info.Build) không được hỗ trợ. Auto Optimize 2.1.0.1 hỗ trợ Windows 10 và 11.")
    }
    $dryRun = [bool]$WhatIfPreference
    if (-not $dryRun -and -not $info.IsAdmin) {
        throw (AOText 'Administrator rights are required to apply tweaks. Run Launch-Auto-Optimize.bat, or use Preview (dry run).' 'Cần quyền quản trị để áp dụng tweak. Hãy chạy Launch-Auto-Optimize.bat hoặc dùng Xem trước (chạy thử).')
    }

    $selected = foreach ($id in $TweakIds) {
        $t = $Catalog.tweaks | Where-Object id -eq $id | Select-Object -First 1
        if (-not $t) { throw (AOText "Unknown tweak id: $id" "Không biết mã tweak: $id") }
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
            $first = $Catalog.tweaks | Where-Object id -eq $_.FirstId | Select-Object -First 1
            $second = $Catalog.tweaks | Where-Object id -eq $_.SecondId | Select-Object -First 1
            "'$(Get-AOTweakDisplayName $first)' vs '$(Get-AOTweakDisplayName $second)'" }) -join '; '
        if ($dryRun) {
            Write-AOLog (AOText "CONFLICT WARNING: conflicting tweaks selected together: $pairs. Applying would be refused; pick one side of each pair." "CẢNH BÁO XUNG ĐỘT: đã chọn các tweak xung đột cùng nhau: $pairs. Việc áp dụng sẽ bị từ chối; hãy chọn một phía trong mỗi cặp.") -Level Warning -OnLog $OnLog
        } else {
            throw (AOText "Refusing to apply conflicting tweaks together: $pairs. Pick one side of each pair." "Từ chối áp dụng các tweak xung đột cùng nhau: $pairs. Hãy chọn một phía trong mỗi cặp.")
        }
    }

    if ($dryRun) {
        Write-AOLog (AOText '--- DRY RUN: no changes will be made ---' '--- CHẠY THỬ: sẽ không thay đổi gì ---') -Level Warning -OnLog $OnLog
        foreach ($t in $selected) {
            Write-AOLog (AOText "Would apply: $(Get-AOTweakDisplayName $t) [$(Get-AOCategoryDisplayName $t.category), risk $(Get-AORiskDisplayName $t.risk)]" "Sẽ áp dụng: $(Get-AOTweakDisplayName $t) [$(Get-AOCategoryDisplayName $t.category), rủi ro $(Get-AORiskDisplayName $t.risk)]") -OnLog $OnLog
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
        Write-AOLog ((AOText "{0} Dangerous (High risk) tweak(s) selected: {1}. A verified restore point is mandatory; the no-restore-point override does not apply." "Đã chọn {0} tweak Nguy hiểm (rủi ro cao): {1}. Bắt buộc có điểm khôi phục đã xác minh; tùy chọn bỏ qua điểm khôi phục không áp dụng.") -f `
            $dangerous.Count, (($dangerous | ForEach-Object { Get-AOTweakDisplayName $_ }) -join '; ')) -Level Warning -OnLog $OnLog
        if ($AllowNoRestorePoint) {
            Write-AOLog (AOText 'Ignoring -AllowNoRestorePoint because Dangerous tweaks are selected.' 'Bỏ qua -AllowNoRestorePoint vì đã chọn tweak Nguy hiểm.') -Level Warning -OnLog $OnLog
            $AllowNoRestorePoint = $false
        }
    }
    $rp = New-AORestorePoint -OnLog $OnLog
    $summary.RestorePoint = $rp
    if (-not $rp.Success) {
        if (-not $AllowNoRestorePoint) {
            throw (AOText "Stopped before making any change: $($rp.Message) Tick the explicit override in the GUI only if you accept applying without a fresh restore point." "Đã dừng trước khi thay đổi bất cứ điều gì: $($rp.Message) Chỉ tick tùy chọn ghi đè rõ ràng trong GUI nếu bạn chấp nhận áp dụng mà không có điểm khôi phục mới.")
        }
        Write-AOLog (AOText 'WARNING: continuing WITHOUT a verified fresh restore point (explicit user override).' 'CẢNH BÁO: tiếp tục mà KHÔNG có điểm khôi phục mới đã xác minh (người dùng đã ghi đè rõ ràng).') -Level Warning -OnLog $OnLog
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
    Write-AOLog (AOText "Backup manifest saved: $manifestPath" "Đã lưu tệp kê khai sao lưu: $manifestPath") -Level Success -OnLog $OnLog

    # 3) Apply, isolating failures per tweak.
    $i = 0
    foreach ($t in $selected) {
        $i++
        if ($OnProgress) { & $OnProgress $i $selected.Count (Get-AOTweakDisplayName $t) }
        try {
            foreach ($a in $t.actions) { Invoke-AOAction -Action $a -OnLog $OnLog }
            $summary.Succeeded += $t.id
            if ($t.requiresReboot) { $summary.NeedsReboot = $true }
            Write-AOLog (AOText "Applied: $(Get-AOTweakDisplayName $t)" "Đã áp dụng: $(Get-AOTweakDisplayName $t)") -Level Success -OnLog $OnLog
        } catch {
            $summary.Failed += [pscustomobject]@{ Id = $t.id; Name = $t.name; Error = $_.Exception.Message }
            Write-AOLog (AOText "FAILED: $(Get-AOTweakDisplayName $t) - $($_.Exception.Message)" "THẤT BẠI: $(Get-AOTweakDisplayName $t) - $($_.Exception.Message)") -Level Error -OnLog $OnLog
        }
    }

    Write-AOLog ((AOText "Done. Succeeded: {0}, failed: {1}.{2}" "Hoàn tất. Thành công: {0}, thất bại: {1}.{2}") -f $summary.Succeeded.Count, $summary.Failed.Count,
        $(if ($summary.NeedsReboot) { AOText ' A restart is recommended.' ' Nên khởi động lại.' } else { '' })) -OnLog $OnLog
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
    if (-not (Test-AOAdmin)) { throw (AOText 'Administrator rights are required to undo changes.' 'Cần quyền quản trị để hoàn tác thay đổi.') }
    if (-not (Test-Path -LiteralPath $ManifestPath)) { throw (AOText "Manifest not found: $ManifestPath" "Không tìm thấy tệp kê khai: $ManifestPath") }
    $manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

    $backupDir = Split-Path -Parent $ManifestPath
    $script:LogFile = Join-Path $backupDir 'undo.log'
    Write-AOLog (AOText "Undoing changes from $($manifest.created) on $($manifest.computer)..." "Đang hoàn tác thay đổi từ $($manifest.created) trên $($manifest.computer)...") -OnLog $OnLog

    $entries = @($manifest.entries)
    [array]::Reverse($entries)
    $restored = 0; $failed = @(); $manual = @(); $i = 0

    foreach ($entry in $entries) {
        $i++
        if ($OnProgress) {
            $undoTweak = $null
            try { $undoTweak = (Get-AOCatalog).tweaks | Where-Object id -eq $entry.tweakId | Select-Object -First 1 } catch { }
            & $OnProgress $i $entries.Count $(if ($undoTweak) { Get-AOTweakDisplayName $undoTweak } else { $entry.tweakName })
        }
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
                    } else { $manual += AOText "Service $($a.name) did not exist before; nothing restored." "Dịch vụ $($a.name) trước đây không tồn tại; không khôi phục gì." }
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
                        if ($LASTEXITCODE -ne 0) { throw (AOText "powercfg /setactive $($before.activeGuid) failed." "powercfg /setactive $($before.activeGuid) thất bại.") }
                    }
                    $restored++
                }
                'appx' {
                    if ($before.exists) {
                        $manual += AOText "App $($a.packageName) was removed; reinstall it from the Microsoft Store if needed." "Ứng dụng $($a.packageName) đã bị gỡ; hãy cài lại từ Microsoft Store nếu cần."
                    }
                }
                'powerSetting' {
                    if ($before.exists) {
                        if ($null -ne $before.acValue) {
                            & powercfg /setacvalueindex scheme_current $a.subgroup $a.setting $before.acValue
                            if ($LASTEXITCODE -ne 0) { throw (AOText 'powercfg /setacvalueindex (undo) failed.' 'powercfg /setacvalueindex (hoàn tác) thất bại.') }
                        }
                        if ($null -ne $before.dcValue) {
                            & powercfg /setdcvalueindex scheme_current $a.subgroup $a.setting $before.dcValue
                            if ($LASTEXITCODE -ne 0) { throw (AOText 'powercfg /setdcvalueindex (undo) failed.' 'powercfg /setdcvalueindex (hoàn tác) thất bại.') }
                        }
                        & powercfg /setactive scheme_current | Out-Null
                        $restored++
                    } else { $manual += AOText "Previous power setting $($a.setting) was unknown; check powercfg manually." "Không rõ cài đặt nguồn trước đây $($a.setting); hãy kiểm tra powercfg thủ công." }
                }
                'bcdedit' {
                    if ($before.exists) {
                        & bcdedit /set '{current}' $a.element $before.value | Out-Null
                        if ($LASTEXITCODE -ne 0) { throw (AOText "bcdedit /set $($a.element) (undo) failed." "bcdedit /set $($a.element) (hoàn tác) thất bại.") }
                    } else {
                        & bcdedit /deletevalue '{current}' $a.element 2>$null | Out-Null
                    }
                    Write-AOLog (AOText "BCD $($a.element) restored. Restart required." "Đã khôi phục BCD $($a.element). Cần khởi động lại.") -Level Warning -OnLog $OnLog
                    $restored++
                }
                'command' {
                    if ($a.command -eq 'disableHibernation' -and $before.enabled) {
                        & powercfg /hibernate on
                        if ($LASTEXITCODE -ne 0) { throw (AOText 'powercfg /hibernate on failed.' 'powercfg /hibernate on thất bại.') }
                        $restored++
                    } elseif ($a.command -eq 'disableMemoryCompression' -and $before.enabled) {
                        Enable-MMAgent -MemoryCompression -ErrorAction Stop
                        Write-AOLog (AOText 'Memory compression re-enabled. Restart required.' 'Đã bật lại nén bộ nhớ. Cần khởi động lại.') -Level Warning -OnLog $OnLog
                        $restored++
                    } elseif ($a.command -eq 'disableReservedStorage' -and $before.enabled) {
                        Enable-WindowsReservedStorageState -ErrorAction Stop | Out-Null
                        $restored++
                    } elseif ($a.command -eq 'cleanTemp') {
                        $manual += AOText 'Deleted temporary files cannot be restored (they were older than 7 days).' 'Không thể khôi phục tệp tạm đã xóa (chúng cũ hơn 7 ngày).'
                    }
                    # flushDns: nothing to undo.
                }
                default { $manual += AOText "Unknown action type $($a.type) for $($entry.tweakName); skipped." "Loại thao tác không xác định $($a.type) cho $($entry.tweakName); đã bỏ qua." }
            }
        } catch {
            $failed += [pscustomobject]@{ Tweak = $entry.tweakName; Error = $_.Exception.Message }
            Write-AOLog (AOText "Undo FAILED for $($entry.tweakName): $($_.Exception.Message)" "Hoàn tác THẤT BẠI cho $($entry.tweakName): $($_.Exception.Message)") -Level Error -OnLog $OnLog
        }
    }

    foreach ($m in $manual) { Write-AOLog (AOText "Manual step: $m" "Bước thủ công: $m") -Level Warning -OnLog $OnLog }
    Write-AOLog (AOText "Undo finished. Restored entries: $restored, failed: $($failed.Count), manual notes: $($manual.Count)." "Hoàn tác xong. Mục đã khôi phục: $restored, thất bại: $($failed.Count), ghi chú thủ công: $($manual.Count).") -OnLog $OnLog
    $script:LogFile = $null
    [pscustomobject]@{ Restored = $restored; Failed = $failed; Manual = $manual }
}

# ------------------------------------------------- 2.1.0.1 feature surface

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
            if (-not $t) { throw (AOText "Unknown tweak id: $id" "Không biết mã tweak: $id") }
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
            Id = $t.id; Name = (Get-AOTweakDisplayName $t); State = $state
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
                FirstName = (Get-AOTweakDisplayName $t)
                SecondName = if ($byId.ContainsKey($otherId)) { Get-AOTweakDisplayName $byId[$otherId] } else { $otherId }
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
    if (-not (Test-Path -LiteralPath $Path)) { throw (AOText "Selection file not found: $Path" "Không tìm thấy tệp lựa chọn: $Path") }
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
        throw (AOText 'Administrator rights are required to change machine-wide startup apps.' 'Cần quyền quản trị để thay đổi ứng dụng khởi động toàn máy.')
    }
    $app = Get-AOStartupApps | Where-Object {
        $_.Name -eq $Name -and $_.Scope -eq $Scope
    } | Select-Object -First 1
    if (-not $app) { throw (AOText "Startup app '$Name' ($Scope) not found." "Không tìm thấy ứng dụng khởi động '$Name' ($Scope).") }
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
                $targets += [pscustomobject]@{ Name = (AOText 'Current DNS' 'DNS hiện tại'); Address = $addr }
            }
        }
    } catch { }
    try {
        $gateway = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop |
            Sort-Object RouteMetric | Select-Object -First 1
        if ($gateway -and $gateway.NextHop -and $gateway.NextHop -ne '0.0.0.0' -and
            $targets.Address -notcontains $gateway.NextHop) {
            $targets += [pscustomobject]@{ Name = (AOText 'Gateway' 'Cổng mạng'); Address = $gateway.NextHop }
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
    if (-not (Test-AOAdmin)) { throw (AOText 'Administrator rights are required to change DNS settings.' 'Cần quyền quản trị để thay đổi cài đặt DNS.') }
    $adapters = @(Get-AOActiveNetworkAdapters)
    if ($InterfaceIndex) {
        $adapters = @($adapters | Where-Object { $InterfaceIndex -contains $_.InterfaceIndex })
    }
    if ($adapters.Count -eq 0) { throw (AOText 'No active network adapter found.' 'Không tìm thấy bộ điều hợp mạng đang hoạt động.') }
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
    if (-not (Test-AOAdmin)) { throw (AOText 'Administrator rights are required to change DNS settings.' 'Cần quyền quản trị để thay đổi cài đặt DNS.') }
    if ($ManifestPath) {
        if (-not (Test-Path -LiteralPath $ManifestPath)) {
            throw (AOText "DNS manifest not found: $ManifestPath" "Không tìm thấy tệp kê khai DNS: $ManifestPath")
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
            AOText "Update available: $latest (you have $CurrentVersion)." "Có bản cập nhật: $latest (bạn đang dùng $CurrentVersion)."
        } else { AOText "You are on the latest release ($CurrentVersion)." "Bạn đang dùng bản phát hành mới nhất ($CurrentVersion)." }
    } catch {
        $result.Message = AOText "Update check failed (offline or no release yet): $($_.Exception.Message)" "Kiểm tra cập nhật thất bại (ngoại tuyến hoặc chưa có bản phát hành): $($_.Exception.Message)"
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
    if (-not (Test-AOAdmin)) { throw (AOText 'Administrator rights are required for SFC/DISM.' 'Cần quyền quản trị cho SFC/DISM.') }
    if ($Tool -in 'DISM','Both') {
        Write-AOLog (AOText 'Running DISM /Online /Cleanup-Image /RestoreHealth ...' 'Đang chạy DISM /Online /Cleanup-Image /RestoreHealth ...') -OnLog $OnLog
        & "$env:SystemRoot\System32\Dism.exe" /Online /Cleanup-Image /RestoreHealth
        Write-AOLog (AOText "DISM finished with exit code $LASTEXITCODE." "DISM hoàn tất với mã thoát $LASTEXITCODE.") -OnLog $OnLog
    }
    if ($Tool -in 'SFC','Both') {
        Write-AOLog (AOText 'Running sfc /scannow ...' 'Đang chạy sfc /scannow ...') -OnLog $OnLog
        & "$env:SystemRoot\System32\sfc.exe" /scannow
        Write-AOLog (AOText "SFC finished with exit code $LASTEXITCODE." "SFC hoàn tất với mã thoát $LASTEXITCODE.") -OnLog $OnLog
    }
}

# --------------------------------------------------------------- system audit

function Get-AOSystemAudit {
    <# Read-only audit: display refresh rate, GPUs (vendor branch), RAM,
       disk free space and Restore Point status. Changes nothing. #>
    $lines = [System.Collections.Generic.List[string]]::new()
    try {
        foreach ($gpu in @(Get-CimInstance Win32_VideoController -ErrorAction Stop)) {
            $branch = if ($gpu.Name -match 'NVIDIA|GeForce|RTX|GTX|Quadro') { AOText 'NVIDIA (discrete)' 'NVIDIA (rời)' }
                      elseif ($gpu.Name -match 'AMD|Radeon') { AOText 'AMD (integrated or discrete)' 'AMD (tích hợp hoặc rời)' }
                      elseif ($gpu.Name -match 'Intel|Arc|Iris|UHD') { AOText 'Intel (integrated or Arc)' 'Intel (tích hợp hoặc Arc)' }
                      else { AOText 'Unknown / virtual (generic tweaks only)' 'Không rõ / ảo (chỉ tweak chung)' }
            $lines.Add((AOText "🎮 GPU: $($gpu.Name) — branch: $branch; driver $($gpu.DriverVersion)" "🎮 GPU: $($gpu.Name) — nhánh: $branch; trình điều khiển $($gpu.DriverVersion)"))
            if ($gpu.CurrentRefreshRate) {
                $hz = [int]$gpu.CurrentRefreshRate
                $lines.Add((AOText "🖥️ Display: $($gpu.CurrentHorizontalResolution)x$($gpu.CurrentVerticalResolution) @ $hz Hz" "🖥️ Màn hình: $($gpu.CurrentHorizontalResolution)x$($gpu.CurrentVerticalResolution) @ $hz Hz"))
                if ($hz -le 60) {
                    $lines.Add((AOText '⚠️ Refresh rate is 60 Hz or lower. If your monitor supports 120/144/165/240 Hz, raise it in Windows Settings > System > Display > Advanced display.' '⚠️ Tần số quét từ 60 Hz trở xuống. Nếu màn hình hỗ trợ 120/144/165/240 Hz, hãy tăng trong Cài đặt Windows > Hệ thống > Màn hình > Màn hình nâng cao.'))
                }
            }
        }
    } catch { $lines.Add((AOText "🎮 GPU audit unavailable: $($_.Exception.Message)" "🎮 Không kiểm tra được GPU: $($_.Exception.Message)")) }
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $totalGb = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        $freeGb = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
        $lines.Add((AOText "🧠 RAM: $freeGb / $totalGb GB free" "🧠 RAM: trống $freeGb / $totalGb GB"))
        if ($totalGb -le 8) { $lines.Add((AOText '⚠️ 8 GB RAM or less: prefer Safe/Balanced, keep background apps minimal, integrated GPU shares this RAM.' '⚠️ RAM từ 8 GB trở xuống: nên dùng An toàn/Cân bằng, hạn chế ứng dụng chạy nền, GPU tích hợp dùng chung RAM này.')) }
    } catch { }
    try {
        foreach ($disk in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop)) {
            $free = [math]::Round($disk.FreeSpace / 1GB); $size = [math]::Round($disk.Size / 1GB)
            $lines.Add((AOText "💾 Disk $($disk.DeviceID) $free / $size GB free" "💾 Ổ $($disk.DeviceID) trống $free / $size GB"))
            if ($size -gt 0 -and ($free / $size) -lt 0.1) { $lines.Add((AOText "⚠️ Disk $($disk.DeviceID) is over 90% full; Windows and games slow down when the system drive is nearly full." "⚠️ Ổ $($disk.DeviceID) đã đầy hơn 90%; Windows và game sẽ chậm khi ổ hệ thống gần đầy.")) }
        }
    } catch { }
    try {
        $rp = @(Get-AORestorePoints)
        $lines.Add((AOText "⏪ Restore Points available: $($rp.Count)" "⏪ Số điểm khôi phục hiện có: $($rp.Count)"))
        if ($rp.Count -eq 0) { $lines.Add((AOText '⚠️ No Restore Point exists yet. Create one before applying tweaks.' '⚠️ Chưa có điểm khôi phục nào. Hãy tạo một điểm trước khi áp dụng tweak.')) }
    } catch { $lines.Add((AOText '⏪ Restore Point status could not be read (admin rights may be needed).' '⏪ Không đọc được trạng thái điểm khôi phục (có thể cần quyền quản trị).')) }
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
        @{ Label = '🗑️ User temp files'; LabelVi = 'Tệp tạm của người dùng';        Path = $env:TEMP }
        @{ Label = '🗑️ Windows temp files'; LabelVi = 'Tệp tạm của Windows';     Path = "$env:SystemRoot\Temp" }
        @{ Label = '🔄 Windows Update download cache'; LabelVi = 'Bộ nhớ đệm tải Windows Update'; Path = "$env:SystemRoot\SoftwareDistribution\Download" }
        @{ Label = '📦 Delivery Optimization cache'; LabelVi = 'Bộ nhớ đệm Delivery Optimization';   Path = "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache" }
        @{ Label = '🖼️ Thumbnail/icon caches'; LabelVi = 'Bộ nhớ đệm hình thu nhỏ/biểu tượng';  Path = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"; Filter = '*cache*.db' }
        @{ Label = '💥 App crash dumps'; LabelVi = 'Tệp kết xuất sự cố ứng dụng';        Path = "$env:LOCALAPPDATA\CrashDumps" }
        @{ Label = '💥 Windows minidumps'; LabelVi = 'Tệp minidump của Windows';      Path = "$env:SystemRoot\Minidump" }
        @{ Label = '🎮 DirectX shader cache'; LabelVi = 'Bộ nhớ đệm shader DirectX';   Path = "$env:LOCALAPPDATA\D3DSCache" }
        @{ Label = '🟢 NVIDIA DX shader cache'; LabelVi = 'Bộ nhớ đệm shader DX của NVIDIA'; Path = "$env:LOCALAPPDATA\NVIDIA\DXCache" }
        @{ Label = '🟢 NVIDIA GL shader cache'; LabelVi = 'Bộ nhớ đệm shader GL của NVIDIA'; Path = "$env:LOCALAPPDATA\NVIDIA\GLCache" }
        @{ Label = '🔴 AMD DX shader cache'; LabelVi = 'Bộ nhớ đệm shader DX của AMD';    Path = "$env:LOCALAPPDATA\AMD\DxCache" }
        @{ Label = '🔴 AMD GL shader cache'; LabelVi = 'Bộ nhớ đệm shader GL của AMD';    Path = "$env:LOCALAPPDATA\AMD\GLCache" }
        @{ Label = '🔵 Intel shader cache'; LabelVi = 'Bộ nhớ đệm shader của Intel';     Path = "$env:LOCALAPPDATA\Intel\ShaderCache" }
    )
    $results = foreach ($item in $items) {
        $filter = if ($item.Filter) { $item.Filter } else { '*' }
        $size = Get-AOFolderSizeMB -Path $item.Path -Filter $filter
        [pscustomobject]@{ Label = $(if ($script:Language -eq 'VI' -and $item.LabelVi) { $item.LabelVi } else { $item.Label }); Path = $item.Path; SizeMB = $size }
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

    $lines.Add((AOText "🧠 Smart Scan: $($info.OSName) build $($info.Build), $($info.CPU), RAM $($info.RAMFreeGB)/$($info.RAMTotalGB) GB free, disk $diskType $($info.DiskFreeGB)/$($info.DiskTotalGB) GB free." "🧠 Quét thông minh: $($info.OSName) bản dựng $($info.Build), $($info.CPU), RAM trống $($info.RAMFreeGB)/$($info.RAMTotalGB) GB, ổ $diskType trống $($info.DiskFreeGB)/$($info.DiskTotalGB) GB."))
    if ($gpuNames.Count) { $lines.Add("🎮 GPU: $($gpuNames -join '; ') @ $refresh Hz") }
    if ($isLaptop) { $lines.Add((AOText '🔋 Laptop detected: battery-friendly choices preferred over Ultimate Performance.' '🔋 Phát hiện máy tính xách tay: nên chọn phương án thân thiện với pin thay vì Hiệu năng tối đa.')) }

    if ($info.RAMTotalGB -le 8) {
        $profile = 'Lightweight'
        $lines.Add((AOText '⚠️ 8 GB RAM or less: Lightweight profile recommended; background apps and Edge tabs hurt the most here.' '⚠️ RAM từ 8 GB trở xuống: nên dùng hồ sơ Nhẹ; ứng dụng chạy nền và tab Edge gây ảnh hưởng nhiều nhất.'))
        foreach ($id in 'edge-sleeping-tabs-on','background-apps-off','widgets-off','copilot-off','transparency-off') { $suggested.Add($id) }
    } elseif ($hasDiscreteGpu -and $info.RAMTotalGB -ge 16 -and -not $isLaptop) {
        $profile = 'Gaming'
        $lines.Add((AOText '🎮 Discrete GPU + 16 GB+ RAM desktop: Gaming profile recommended.' '🎮 Máy để bàn có GPU rời và RAM từ 16 GB: nên dùng hồ sơ Chơi game.'))
        foreach ($id in 'game-mode','game-bar-capture-off','mouse-acceleration-off','cooling-policy-active','wlan-power-max-performance') { $suggested.Add($id) }
    } else {
        $lines.Add((AOText '⚖️ Balanced profile recommended for this machine.' '⚖️ Máy này nên dùng hồ sơ Cân bằng.'))
        foreach ($id in 'game-mode','startup-delay-off','storage-sense-on','restore-point-frequency-anytime') { $suggested.Add($id) }
    }
    if ($diskType -match 'HDD') {
        $lines.Add((AOText '💾 Mechanical HDD detected: indexing/temp churn is expensive; consider an SSD upgrade above all else.' '💾 Phát hiện ổ HDD cơ học: lập chỉ mục và tệp tạm gây tốn tài nguyên; nên ưu tiên nâng cấp SSD hơn mọi thứ khác.'))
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
        $lines.Add((AOText '🖥️ Display is at 60 Hz or lower. If the monitor supports more, raise it in Settings > System > Display > Advanced display before chasing FPS tweaks.' '🖥️ Màn hình đang ở mức 60 Hz hoặc thấp hơn. Nếu màn hình hỗ trợ cao hơn, hãy tăng trong Cài đặt > Hệ thống > Màn hình > Màn hình nâng cao trước khi tìm tweak FPS.'))
    }
    if ($startupEnabled -gt 10) {
        $lines.Add((AOText "🚀 $startupEnabled startup apps are enabled. Open Startup manager and disable what you do not need at sign-in." "🚀 Có $startupEnabled ứng dụng khởi động đang bật. Hãy mở Quản lý khởi động và tắt những ứng dụng không cần khi đăng nhập."))
    }
    if ($restorePoints -eq 0) {
        $lines.Add((AOText '⏪ No Restore Point exists yet. Create one before applying anything.' '⏪ Chưa có điểm khôi phục nào. Hãy tạo một điểm trước khi áp dụng bất cứ điều gì.'))
        if (-not $suggested.Contains('restore-point-frequency-anytime')) { $suggested.Add('restore-point-frequency-anytime') }
    }
    if ($info.DiskTotalGB -gt 0 -and ($info.DiskFreeGB / $info.DiskTotalGB) -lt 0.1) {
        $lines.Add((AOText '💾 System drive is over 90% full. Run the Cache report tool and free space first; tweaks cannot fix a full disk.' '💾 Ổ hệ thống đã đầy hơn 90%. Hãy chạy công cụ Báo cáo bộ nhớ đệm và giải phóng dung lượng trước; tweak không sửa được ổ đĩa đầy.'))
    }
    $profileLabel = if ($script:Language -eq 'VI') { switch ($profile) { 'Safe' { 'An toàn' } 'Balanced' { 'Cân bằng' } 'Gaming' { 'Chơi game' } 'Lightweight' { 'Nhẹ' } default { $profile } } } else { $profile }
    $lines.Add((AOText "🎛️ Recommended profile: $profileLabel. Smart Scan only selects it for review - nothing is applied until you Preview and Apply yourself." "🎛️ Hồ sơ đề xuất: $profileLabel. Quét thông minh chỉ chọn để bạn xem lại — chưa áp dụng gì cho đến khi bạn tự Xem trước và Áp dụng."))
    [pscustomobject]@{
        RecommendedProfile = $profile
        Lines = $lines.ToArray()
        SuggestedTweakIds = $suggested.ToArray()
    }
}

# --------------------------------------------------------------- focus session

$script:FocusSessionPath = Join-Path $env:ProgramData 'AutoOptimize\FocusSession.json'
$script:FocusSettings = @(
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications'; Name = 'ToastEnabled'; Value = 0 }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings'; Name = 'NOC_GLOBAL_SETTING_ALLOW_NOTIFICATION_SOUND'; Value = 0 }
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarDa'; Value = 0 }
    @{ Path = 'HKCU:\Software\Microsoft\GameBar'; Name = 'ShowStartupPanel'; Value = 0 }
)

function Get-AOFocusSessionState {
    <# Reports whether a Focus Session is active (state file present). #>
    [pscustomobject]@{
        Active = (Test-Path -LiteralPath $script:FocusSessionPath)
        StatePath = $script:FocusSessionPath
    }
}

function Start-AOFocusSession {
    <# Temporary quiet mode: notifications, Widgets and Game Bar startup
       panel off. Prior values (including "value did not exist") are saved
       to a session file so Stop-AOFocusSession restores them exactly.
       A verified Restore Point is required before enabling. #>
    param([scriptblock]$OnLog)
    if (Test-Path -LiteralPath $script:FocusSessionPath) {
        throw (AOText 'A Focus Session is already active. Stop it before starting another.' 'Một phiên Tập trung đang hoạt động. Hãy dừng phiên đó trước khi bắt đầu phiên khác.')
    }
    if (-not (Test-AOAdmin)) { throw (AOText 'Administrator rights are required to create the Restore Point for Focus Session.' 'Cần quyền quản trị để tạo điểm khôi phục cho phiên Tập trung.') }
    $rp = New-AORestorePoint -Description ("Auto Optimize Focus Session - {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) -OnLog $OnLog
    if (-not $rp.Success) { throw (AOText "Focus Session stopped: Restore Point could not be verified. $($rp.Message)" "Đã dừng phiên Tập trung: không xác minh được điểm khôi phục. $($rp.Message)") }

    $saved = foreach ($setting in $script:FocusSettings) {
        $exists = $false; $value = $null; $kind = 'DWord'
        try {
            $key = Get-Item -LiteralPath $setting.Path -ErrorAction Stop
            if ($key.GetValueNames() -contains $setting.Name) {
                $exists = $true
                $value = $key.GetValue($setting.Name)
                $kind = [string]$key.GetValueKind($setting.Name)
            }
        } catch { }
        [pscustomobject]@{ Path = $setting.Path; Name = $setting.Name; Existed = $exists; Value = $value; Kind = $kind }
    }
    $dir = Split-Path -Parent $script:FocusSessionPath
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [pscustomobject]@{
        StartedAt = (Get-Date).ToString('o')
        RestorePointSequence = $rp.SequenceNumber
        Settings = @($saved)
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $script:FocusSessionPath -Encoding UTF8

    foreach ($setting in $script:FocusSettings) {
        if (-not (Test-Path -LiteralPath $setting.Path)) { New-Item -Path $setting.Path -Force | Out-Null }
        New-ItemProperty -LiteralPath $setting.Path -Name $setting.Name -Value $setting.Value -PropertyType DWord -Force | Out-Null
        Write-AOLog (AOText "🎯 Focus: $($setting.Name) quieted." "🎯 Tập trung: đã làm yên $($setting.Name).") -OnLog $OnLog
    }
    Write-AOLog (AOText '🎯 Focus Session started. Stop it from the same button to restore your exact previous settings.' '🎯 Đã bắt đầu phiên Tập trung. Dừng bằng cùng nút đó để khôi phục đúng cài đặt trước đây.') -Level Success -OnLog $OnLog
    return (Get-AOFocusSessionState)
}

function Stop-AOFocusSession {
    <# Restores the exact values saved by Start-AOFocusSession, removing
       values that did not exist before. Deletes the session file only
       after every setting is restored. #>
    param([scriptblock]$OnLog)
    if (-not (Test-Path -LiteralPath $script:FocusSessionPath)) {
        throw (AOText 'No Focus Session is active.' 'Không có phiên Tập trung nào đang hoạt động.')
    }
    $session = Get-Content -LiteralPath $script:FocusSessionPath -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($setting in @($session.Settings)) {
        if ($setting.Existed) {
            if (-not (Test-Path -LiteralPath $setting.Path)) { New-Item -Path $setting.Path -Force | Out-Null }
            $kind = if ($setting.Kind) { [string]$setting.Kind } else { 'DWord' }
            New-ItemProperty -LiteralPath $setting.Path -Name $setting.Name -Value $setting.Value -PropertyType $kind -Force | Out-Null
        } else {
            Remove-ItemProperty -LiteralPath $setting.Path -Name $setting.Name -ErrorAction SilentlyContinue
        }
        Write-AOLog (AOText "🎯 Focus: $($setting.Name) restored." "🎯 Tập trung: đã khôi phục $($setting.Name).") -OnLog $OnLog
    }
    Remove-Item -LiteralPath $script:FocusSessionPath -Force
    Write-AOLog (AOText '🎯 Focus Session stopped. Previous settings restored exactly.' '🎯 Đã dừng phiên Tập trung. Đã khôi phục đúng cài đặt trước đây.') -Level Success -OnLog $OnLog
    return (Get-AOFocusSessionState)
}

# --------------------------------------------------------------- storage health

function Get-AOStorageHealth {
    <# Read-only storage report: physical disk health/media/bus, wear and
       temperature when the drive exposes them, logical free space and
       TRIM status. Changes nothing. #>
    $lines = [System.Collections.Generic.List[string]]::new()
    try {
        foreach ($disk in @(Get-PhysicalDisk -ErrorAction Stop)) {
            $sizeGb = [math]::Round($disk.Size / 1GB)
            $lines.Add((AOText "💾 $($disk.FriendlyName): $($disk.MediaType), $($disk.BusType), $sizeGb GB, health $($disk.HealthStatus), status $($disk.OperationalStatus -join ',')" "💾 $($disk.FriendlyName): $($disk.MediaType), $($disk.BusType), $sizeGb GB, sức khỏe $($disk.HealthStatus), trạng thái $($disk.OperationalStatus -join ',')"))
            if ([string]$disk.HealthStatus -ne 'Healthy') {
                $lines.Add((AOText '⚠️ This drive does not report Healthy. Back up important data now and check the vendor diagnostic tool.' '⚠️ Ổ đĩa này không báo trạng thái Tốt. Hãy sao lưu dữ liệu quan trọng ngay và kiểm tra bằng công cụ chẩn đoán của nhà sản xuất.'))
            }
            try {
                $counter = $disk | Get-StorageReliabilityCounter -ErrorAction Stop
                if ($null -ne $counter.Wear) { $lines.Add((AOText "📉 SSD wear level: $($counter.Wear)% used" "📉 Mức mòn SSD: đã dùng $($counter.Wear)%")) }
                if ($null -ne $counter.Temperature) { $lines.Add((AOText "🌡️ Drive temperature: $($counter.Temperature) °C" "🌡️ Nhiệt độ ổ đĩa: $($counter.Temperature) °C")) }
                if ($null -ne $counter.PowerOnHours) { $lines.Add((AOText "⏰ Power-on hours: $($counter.PowerOnHours)" "⏰ Số giờ đã bật nguồn: $($counter.PowerOnHours)")) }
            } catch { }
        }
    } catch { $lines.Add((AOText "💾 Physical disk health unavailable: $($_.Exception.Message)" "💾 Không xem được sức khỏe ổ đĩa vật lý: $($_.Exception.Message)")) }
    try {
        foreach ($vol in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop)) {
            $free = [math]::Round($vol.FreeSpace / 1GB, 1); $size = [math]::Round($vol.Size / 1GB, 1)
            $pct = if ($size -gt 0) { [math]::Round(100 * $free / $size) } else { 0 }
            $lines.Add((AOText "🗂️ Drive $($vol.DeviceID) $free / $size GB free ($pct%)" "🗂️ Ổ $($vol.DeviceID) trống $free / $size GB ($pct%)"))
            if ($pct -lt 10) { $lines.Add((AOText "⚠️ Drive $($vol.DeviceID) is over 90% full. Free space before tweaking; a full system drive slows Windows and games." "⚠️ Ổ $($vol.DeviceID) đã đầy hơn 90%. Hãy giải phóng dung lượng trước khi tinh chỉnh; ổ hệ thống đầy làm chậm Windows và game.")) }
        }
    } catch { }
    try {
        $trim = & "$env:SystemRoot\System32\fsutil.exe" behavior query DisableDeleteNotify 2>$null
        if ($trim -match 'DisableDeleteNotify\s*=\s*0') { $lines.Add((AOText '✂️ TRIM is enabled for NTFS (good for SSDs).' '✂️ TRIM đã bật cho NTFS (tốt cho SSD).')) }
        elseif ($trim -match 'DisableDeleteNotify\s*=\s*1') { $lines.Add((AOText '⚠️ TRIM appears disabled for NTFS. SSD performance and lifespan can suffer; re-enable TRIM unless you have a specific reason.' '⚠️ TRIM có vẻ đã tắt cho NTFS. Hiệu năng và tuổi thọ SSD có thể giảm; hãy bật lại TRIM trừ khi có lý do cụ thể.')) }
    } catch { }
    return $lines.ToArray()
}

# --------------------------------------------------------------- health score

function Get-AOHealthScore {
    <# Read-only reference indicator (0-100), clearly not a benchmark.
       Starts at 100 and deducts for concrete, explainable problems:
       nearly-full system drive, low free RAM, many startup apps, no or
       stale Restore Point, unhealthy/worn/hot drive, very long uptime,
       large measured caches and a pending reboot. Changes nothing. #>
    $score = 100
    $lines = [System.Collections.Generic.List[string]]::new()
    $deductions = [System.Collections.Generic.List[object]]::new()
    $deduct = {
        param([int]$Points, [string]$English, [string]$Vietnamese)
        $script:__aoHealthScore -= $Points
        $lines.Add((AOText "➖ -$Points $English" "➖ -$Points $Vietnamese"))
        $deductions.Add([pscustomobject]@{ Points = $Points; Reason = (AOText $English $Vietnamese) })
    }
    $script:__aoHealthScore = 100
    try {
        $info = Get-AOSystemInfo
        if ($info.DiskTotalGB -gt 0) {
            $freePct = [math]::Round(100 * $info.DiskFreeGB / $info.DiskTotalGB)
            if ($freePct -lt 10) { & $deduct 25 "system drive only $freePct% free ($($info.DiskFreeGB)/$($info.DiskTotalGB) GB); a nearly-full system drive slows Windows and games." "ổ hệ thống chỉ trống $freePct% ($($info.DiskFreeGB)/$($info.DiskTotalGB) GB); ổ hệ thống gần đầy làm chậm Windows và game." }
            elseif ($freePct -lt 15) { & $deduct 15 "system drive $freePct% free ($($info.DiskFreeGB)/$($info.DiskTotalGB) GB); free space is getting tight." "ổ hệ thống trống $freePct% ($($info.DiskFreeGB)/$($info.DiskTotalGB) GB); dung lượng trống đang ít dần." }
            elseif ($freePct -lt 25) { & $deduct 8 "system drive $freePct% free ($($info.DiskFreeGB)/$($info.DiskTotalGB) GB)." "ổ hệ thống trống $freePct% ($($info.DiskFreeGB)/$($info.DiskTotalGB) GB)." }
            else { $lines.Add((AOText "✅ System drive $freePct% free ($($info.DiskFreeGB)/$($info.DiskTotalGB) GB)." "✅ Ổ hệ thống trống $freePct% ($($info.DiskFreeGB)/$($info.DiskTotalGB) GB).")) }
        }
        if ($info.RAMTotalGB -gt 0) {
            $ramFreePct = [math]::Round(100 * $info.RAMFreeGB / $info.RAMTotalGB)
            if ($ramFreePct -lt 10) { & $deduct 15 "only $ramFreePct% RAM free ($($info.RAMFreeGB)/$($info.RAMTotalGB) GB) right now." "hiện chỉ trống $ramFreePct% RAM ($($info.RAMFreeGB)/$($info.RAMTotalGB) GB)." }
            elseif ($ramFreePct -lt 20) { & $deduct 8 "$ramFreePct% RAM free ($($info.RAMFreeGB)/$($info.RAMTotalGB) GB) right now." "hiện trống $ramFreePct% RAM ($($info.RAMFreeGB)/$($info.RAMTotalGB) GB)." }
            else { $lines.Add((AOText "✅ RAM $ramFreePct% free ($($info.RAMFreeGB)/$($info.RAMTotalGB) GB) right now." "✅ Hiện trống $ramFreePct% RAM ($($info.RAMFreeGB)/$($info.RAMTotalGB) GB).")) }
        }
    } catch { $lines.Add((AOText "ℹ️ System information could not be read: $($_.Exception.Message)" "ℹ️ Không đọc được thông tin hệ thống: $($_.Exception.Message)")) }
    try {
        $startupEnabled = @(Get-AOStartupApps | Where-Object { $_.Enabled }).Count
        if ($startupEnabled -gt 15) { & $deduct 12 "$startupEnabled startup apps enabled; sign-in and idle RAM suffer." "có $startupEnabled ứng dụng khởi động đang bật; đăng nhập và RAM lúc rảnh bị ảnh hưởng." }
        elseif ($startupEnabled -gt 10) { & $deduct 8 "$startupEnabled startup apps enabled." "có $startupEnabled ứng dụng khởi động đang bật." }
        elseif ($startupEnabled -gt 5) { & $deduct 4 "$startupEnabled startup apps enabled." "có $startupEnabled ứng dụng khởi động đang bật." }
        else { $lines.Add((AOText "✅ $startupEnabled startup app(s) enabled." "✅ Có $startupEnabled ứng dụng khởi động đang bật.")) }
    } catch { }
    try {
        $restorePoints = @(Get-AORestorePoints)
        if ($restorePoints.Count -eq 0) { & $deduct 15 'no System Restore Point exists; create one before tweaking.' 'chưa có điểm khôi phục hệ thống nào; hãy tạo một điểm trước khi tinh chỉnh.' }
        else {
            $latest = $restorePoints[0].CreationTime
            $ageDays = $null
            if ($latest -is [datetime]) { $ageDays = [math]::Floor(((Get-Date) - $latest).TotalDays) }
            if ($null -ne $ageDays -and $ageDays -gt 30) { & $deduct 8 "newest Restore Point is $ageDays day(s) old." "điểm khôi phục mới nhất đã $ageDays ngày tuổi." }
            elseif ($null -ne $ageDays -and $ageDays -gt 14) { & $deduct 4 "newest Restore Point is $ageDays day(s) old." "điểm khôi phục mới nhất đã $ageDays ngày tuổi." }
            else { $lines.Add((AOText "✅ $($restorePoints.Count) Restore Point(s) available." "✅ Có $($restorePoints.Count) điểm khôi phục.")) }
        }
    } catch { }
    try {
        $unhealthy = $false; $worn = $false; $hot = $false
        foreach ($disk in @(Get-PhysicalDisk -ErrorAction Stop)) {
            if ([string]$disk.HealthStatus -ne 'Healthy') { $unhealthy = $true }
            try {
                $counter = $disk | Get-StorageReliabilityCounter -ErrorAction Stop
                if ($null -ne $counter.Wear -and $counter.Wear -gt 80) { $worn = $true }
                if ($null -ne $counter.Temperature -and $counter.Temperature -gt 60) { $hot = $true }
            } catch { }
        }
        if ($unhealthy) { & $deduct 25 'a physical drive does not report Healthy; back up important data now.' 'một ổ đĩa vật lý không báo trạng thái Tốt; hãy sao lưu dữ liệu quan trọng ngay.' }
        if ($worn) { & $deduct 10 'SSD wear level is over 80% used.' 'mức mòn SSD đã dùng hơn 80%.' }
        if ($hot) { & $deduct 8 'a drive is hotter than 60 °C.' 'một ổ đĩa nóng hơn 60 °C.' }
        if (-not $unhealthy -and -not $worn -and -not $hot) { $lines.Add((AOText '✅ Physical drive health looks OK.' '✅ Sức khỏe ổ đĩa vật lý trông ổn.')) }
    } catch { }
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        if ($os.LastBootUpTime) {
            $uptimeDays = [math]::Floor(((Get-Date) - $os.LastBootUpTime).TotalDays)
            if ($uptimeDays -gt 14) { & $deduct 5 "uptime is $uptimeDays day(s); a restart clears pending updates and stale state." "thời gian hoạt động là $uptimeDays ngày; khởi động lại sẽ xử lý cập nhật đang chờ và trạng thái cũ." }
            elseif ($uptimeDays -gt 7) { & $deduct 3 "uptime is $uptimeDays day(s)." "thời gian hoạt động là $uptimeDays ngày." }
        }
    } catch { }
    try {
        $cacheMb = 0
        foreach ($item in @(Get-AOCacheReport)) { if ($null -ne $item.SizeMB) { $cacheMb += $item.SizeMB } }
        $cacheMb = [math]::Round($cacheMb, 1)
        if ($cacheMb -gt 10240) { & $deduct 8 "measured caches total $cacheMb MB; see Cache report / Cache cleanup." "tổng bộ nhớ đệm đo được là $cacheMb MB; xem Báo cáo bộ nhớ đệm / Dọn bộ nhớ đệm." }
        elseif ($cacheMb -gt 2048) { & $deduct 4 "measured caches total $cacheMb MB." "tổng bộ nhớ đệm đo được là $cacheMb MB." }
        else { $lines.Add((AOText "✅ Measured caches total $cacheMb MB." "✅ Tổng bộ nhớ đệm đo được là $cacheMb MB.")) }
    } catch { }
    try {
        $pendingReboot = (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
            (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
        if ($pendingReboot) { & $deduct 5 'a reboot is pending (Windows Update / component servicing).' 'đang chờ khởi động lại (Windows Update / dịch vụ thành phần).' }
    } catch { }
    $score = [math]::Max(0, [math]::Min(100, $script:__aoHealthScore))
    Remove-Variable -Name __aoHealthScore -Scope Script -ErrorAction SilentlyContinue
    $grade = if ($score -ge 85) { AOText 'good' 'tốt' }
             elseif ($score -ge 70) { AOText 'fair' 'khá' }
             elseif ($score -ge 50) { AOText 'needs attention' 'cần chú ý' }
             else { AOText 'poor' 'kém' }
    $lines.Add((AOText "❤️ Health score: $score/100 ($grade). Reference indicator only — not a benchmark and not an FPS promise." "❤️ Điểm sức khỏe: $score/100 ($grade). Chỉ là chỉ số tham khảo — không phải đo hiệu năng và không hứa hẹn FPS."))
    [pscustomobject]@{ Score = $score; Grade = $grade; Lines = $lines.ToArray(); Deductions = $deductions.ToArray() }
}

# --------------------------------------------------------------- cache cleanup

function Get-AOCacheCleanupTargets {
    <# Allowlist of user-scoped caches only. System caches (Windows
       Update, Delivery Optimization, minidumps) are reported by
       Get-AOCacheReport but never deleted here. #>
    @(
        @{ Key = 'userTemp';    Label = '🗑️ User temp files older than 7 days'; LabelVi = '🗑️ Tệp tạm của người dùng cũ hơn 7 ngày'; Path = $env:TEMP; Filter = '*'; OlderThanDays = 7 }
        @{ Key = 'crashDumps';  Label = '💥 App crash dumps older than 7 days'; LabelVi = '💥 Tệp kết xuất sự cố ứng dụng cũ hơn 7 ngày'; Path = "$env:LOCALAPPDATA\CrashDumps"; Filter = '*'; OlderThanDays = 7 }
        @{ Key = 'directXShader'; Label = '🎮 DirectX shader cache (rebuilds; first-run stutter possible)'; LabelVi = '🎮 Bộ nhớ đệm shader DirectX (sẽ tạo lại; có thể giật lần chạy đầu)'; Path = "$env:LOCALAPPDATA\D3DSCache"; Filter = '*'; OlderThanDays = 0 }
        @{ Key = 'thumbnailIcon'; Label = '🖼️ Thumbnail/icon cache files (locked files are skipped)'; LabelVi = '🖼️ Tệp bộ nhớ đệm hình thu nhỏ/biểu tượng (tệp đang khóa sẽ bị bỏ qua)'; Path = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"; Filter = '*cache*.db'; OlderThanDays = 0 }
    )
}

function Get-AOCacheCleanupFiles {
    param([Parameter(Mandatory)]$Target)
    if (-not $Target.Path -or -not (Test-Path -LiteralPath $Target.Path)) { return @() }
    $cutoff = (Get-Date).AddDays(-[int]$Target.OlderThanDays)
    $root = [System.IO.Path]::GetFullPath($Target.Path).TrimEnd('\')
    @(Get-ChildItem -LiteralPath $Target.Path -Filter $Target.Filter -File -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object {
            $_.LastWriteTime -lt $cutoff -and
            -not ($_.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -and
            [System.IO.Path]::GetFullPath($_.FullName).StartsWith($root + '\', [System.StringComparison]::OrdinalIgnoreCase)
        })
}

function Get-AOCacheCleanupPreview {
    <# Read-only size preview for Invoke-AOCacheCleanup. Deletes nothing. #>
    $results = foreach ($target in @(Get-AOCacheCleanupTargets)) {
        $files = @(Get-AOCacheCleanupFiles -Target $target)
        $size = ($files | Measure-Object Length -Sum).Sum
        if ($null -eq $size) { $size = 0 }
        [pscustomobject]@{
            Key = $target.Key
            Label = $(if ($script:Language -eq 'VI') { $target.LabelVi } else { $target.Label })
            Path = $target.Path
            FileCount = $files.Count
            SizeMB = [math]::Round($size / 1MB, 1)
        }
    }
    return $results
}

function Invoke-AOCacheCleanup {
    <# Deletes only the allowlisted user-scoped cache files from
       Get-AOCacheCleanupPreview. Requires -Confirmed (the GUI shows the
       size preview, the liability disclaimer and a confirmation dialog
       first). Locked files are skipped and counted, never forced.
       Directories themselves are never removed. #>
    param([switch]$Confirmed, [scriptblock]$OnLog)
    if (-not $Confirmed) {
        throw (AOText 'Cache cleanup requires explicit confirmation after the size preview.' 'Dọn bộ nhớ đệm cần xác nhận rõ ràng sau khi xem trước dung lượng.')
    }
    $deleted = 0; $skipped = 0; $freedBytes = 0
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($target in @(Get-AOCacheCleanupTargets)) {
        $label = if ($script:Language -eq 'VI') { $target.LabelVi } else { $target.Label }
        $targetDeleted = 0; $targetSkipped = 0; $targetBytes = 0
        foreach ($file in @(Get-AOCacheCleanupFiles -Target $target)) {
            try {
                $length = $file.Length
                Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
                $targetDeleted++; $targetBytes += $length
            } catch { $targetSkipped++ }
        }
        $deleted += $targetDeleted; $skipped += $targetSkipped; $freedBytes += $targetBytes
        $line = AOText "🧹 $label — deleted $targetDeleted file(s), skipped $targetSkipped locked/unavailable, freed $([math]::Round($targetBytes / 1MB, 1)) MB." "🧹 $label — đã xóa $targetDeleted tệp, bỏ qua $targetSkipped tệp đang khóa/không dùng được, giải phóng $([math]::Round($targetBytes / 1MB, 1)) MB."
        $lines.Add($line)
        Write-AOLog $line -OnLog $OnLog
    }
    $freedMb = [math]::Round($freedBytes / 1MB, 1)
    $summary = AOText "🧹 Cache cleanup finished: deleted $deleted file(s), skipped $skipped, freed $freedMb MB. Shader/thumbnail caches rebuild automatically." "🧹 Dọn bộ nhớ đệm xong: đã xóa $deleted tệp, bỏ qua $skipped, giải phóng $freedMb MB. Bộ nhớ đệm shader/hình thu nhỏ sẽ tự tạo lại."
    $lines.Add($summary)
    Write-AOLog $summary -Level Success -OnLog $OnLog
    [pscustomobject]@{ DeletedCount = $deleted; SkippedCount = $skipped; FreedMB = $freedMb; Lines = $lines.ToArray() }
}


Export-ModuleMember -Function @(
    'Test-AOAdmin','Set-AOEngineLanguage','Get-AOEngineLanguage','Get-AOSystemInfo','Get-AOCatalog','Get-AOTweaksForProfile',
    'Get-AOTweakPreview','New-AORestorePoint','Get-AOLatestRestorePoint',
    'Invoke-AOTweaks','Get-AOBackups','Restore-AOBackup','Invoke-AOMaintenance',
    'Format-AOAction','Get-AOVersion','Get-AOTweakState','Get-AOTweakConflicts',
    'Export-AOSelection','Import-AOSelection','Get-AOBenchmarkSnapshot',
    'Save-AOBenchmarkSnapshot','Get-AOLatestBenchmarkSnapshot',
    'Get-AOStartupApps','Set-AOStartupAppEnabled','Get-AOActiveNetworkAdapters',
    'Test-AODnsLatency','Set-AODnsServer','Reset-AODnsServer',
    'Get-AORestorePoints','Test-AOUpdate','Get-AOSystemAudit','Get-AOTopMemoryProcesses','Test-AOPing',
    'Get-AOCacheReport','Get-AOSmartScan','Get-AOFocusSessionState','Start-AOFocusSession','Stop-AOFocusSession','Get-AOStorageHealth',
    'Get-AOHealthScore','Get-AOCacheCleanupPreview','Invoke-AOCacheCleanup'
)

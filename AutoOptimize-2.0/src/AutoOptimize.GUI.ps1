<#
.SYNOPSIS
    Auto Optimize 2.0.0 - WPF GUI (English).
.DESCRIPTION
    Clean-room rewrite. Shows system info, tweak profiles
    (Safe / Balanced / Gaming / Lightweight), search, per-tweak checkboxes,
    preview (dry run), restore-point creation, apply with backup, undo from
    backup, and optional SFC/DISM maintenance. High-risk tweaks live in a
    locked "Dangerous (Advanced)" section that only unlocks after an
    explicit acknowledgement. All logic lives in
    AutoOptimize.psm1; this file is presentation only.

    Author: minh3197
    Copyright (c) minh3197. See the repository license for terms of use.
#>
[CmdletBinding()]
param([switch]$PreviewOnly)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

$script:SrcDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module (Join-Path $script:SrcDir 'AutoOptimize.psm1') -Force

$catalog = Get-AOCatalog
$info    = Get-AOSystemInfo

# ------------------------------------------------------------ theme (system)
$script:LightTheme = $true
try {
    $v = Get-ItemPropertyValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' `
        -Name 'AppsUseLightTheme' -ErrorAction Stop
    $script:LightTheme = ($v -eq 1)
} catch { }
if ($script:LightTheme) {
    $bg = '#F3F3F3'; $surface = '#FFFFFF'; $fg = '#1B1B1B'; $muted = '#5D5D5D'; $border = '#D9D9D9'; $accent = '#0067C0'
} else {
    $bg = '#202020'; $surface = '#2B2B2B'; $fg = '#F3F3F3'; $muted = '#A8A8A8'; $border = '#3D3D3D'; $accent = '#4CC2FF'
}

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="⚡ Auto Optimize 2.0.0" Width="1080" Height="760" MinWidth="860" MinHeight="600"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource BgBrush}" Foreground="{DynamicResource FgBrush}"
        FontFamily="Segoe UI" FontSize="13">
  <Window.Resources>
    <SolidColorBrush x:Key="BgBrush" Color="$bg"/>
    <SolidColorBrush x:Key="SurfaceBrush" Color="$surface"/>
    <SolidColorBrush x:Key="FgBrush" Color="$fg"/>
    <SolidColorBrush x:Key="MutedBrush" Color="$muted"/>
    <SolidColorBrush x:Key="BorderBrush" Color="$border"/>
    <SolidColorBrush x:Key="AccentBrush" Color="$accent"/>
    <Style TargetType="Button">
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="Margin" Value="0,0,8,0"/>
      <Setter Property="Background" Value="{DynamicResource SurfaceBrush}"/>
      <Setter Property="Foreground" Value="{DynamicResource FgBrush}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource BorderBrush}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Cursor" Value="Hand"/>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="{DynamicResource SurfaceBrush}"/>
      <Setter Property="Foreground" Value="{DynamicResource FgBrush}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource BorderBrush}"/>
      <Setter Property="Padding" Value="8,6"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="{DynamicResource FgBrush}"/>
      <Setter Property="Margin" Value="4,3"/>
    </Style>
    <Style TargetType="Expander">
      <Setter Property="Foreground" Value="{DynamicResource FgBrush}"/>
      <Setter Property="Margin" Value="0,0,0,6"/>
      <Setter Property="Background" Value="{DynamicResource SurfaceBrush}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource BorderBrush}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="8,4"/>
    </Style>
  </Window.Resources>
  <Grid Margin="16">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="140"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <Grid Grid.Row="0">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="*"/>
        <ColumnDefinition Width="Auto"/>
      </Grid.ColumnDefinitions>
      <StackPanel Grid.Column="0">
      <TextBlock Text="⚡ Auto Optimize 2.0.0" FontSize="24" FontWeight="SemiBold"/>
      <TextBlock Text="👤 by minh3197" Foreground="{DynamicResource MutedBrush}" FontSize="13" Margin="0,1,0,0"/>
      <TextBlock x:Name="SystemInfoText" Foreground="{DynamicResource MutedBrush}" Margin="0,2,0,0" TextWrapping="Wrap"/>
      <TextBlock x:Name="AdminWarning" Foreground="#D83B01" FontWeight="SemiBold" Margin="0,4,0,0"
                 Text="Not running as administrator: Preview works, but applying tweaks needs admin rights (use Launch-Auto-Optimize.bat)."
                 Visibility="Collapsed"/>
      </StackPanel>
      <Button x:Name="ThemeButton" Grid.Column="1" VerticalAlignment="Top" Margin="12,4,0,0"
              Content="🌙 Dark mode" ToolTip="Switch between light and dark mode"/>
    </Grid>

    <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,12,0,0">
      <TextBlock Text="🎛️ Profile:" VerticalAlignment="Center" Margin="0,0,8,0" FontWeight="SemiBold"/>
      <Button x:Name="ProfileSafe" Content="🛡️ Safe"/>
      <Button x:Name="ProfileBalanced" Content="⚖️ Balanced"/>
      <Button x:Name="ProfileGaming" Content="🎮 Gaming"/>
      <Button x:Name="ProfileLightweight" Content="🪶 Lightweight"/>
      <Button x:Name="SelectNone" Content="✖ Select none"/>
      <TextBlock x:Name="SelectedCount" VerticalAlignment="Center" Foreground="{DynamicResource MutedBrush}" Margin="8,0,0,0"/>
    </StackPanel>

    <Grid Grid.Row="2" Margin="0,10,0,10">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="*"/>
        <ColumnDefinition Width="Auto"/>
      </Grid.ColumnDefinitions>
      <TextBox x:Name="SearchBox" Grid.Column="0" ToolTip="Search tweaks by name, category or description"/>
      <TextBlock Grid.Column="1" Text="  🔍 Search tweaks" VerticalAlignment="Center" Foreground="{DynamicResource MutedBrush}"/>
    </Grid>

    <ScrollViewer Grid.Row="3" VerticalScrollBarVisibility="Auto" BorderBrush="{DynamicResource BorderBrush}" BorderThickness="1" Background="{DynamicResource SurfaceBrush}">
      <StackPanel x:Name="TweakPanel" Margin="10"/>
    </ScrollViewer>

    <StackPanel Grid.Row="4" Margin="0,12,0,0">
      <CheckBox x:Name="UnlockDangerous" Foreground="#D83B01" FontWeight="SemiBold"
                Content="🔓 I understand these tweaks can break features or destabilize Windows — unlock ⚠️ Dangerous (Advanced) tweaks (advanced users only)"/>
      <CheckBox x:Name="AllowNoRestorePoint"
                Content="I understand: apply even if a fresh restore point cannot be created (not recommended)"/>
      <StackPanel Orientation="Horizontal" Margin="0,8,0,0">
        <Button x:Name="PreviewButton" Content="👀 Preview changes (dry run)"/>
        <Button x:Name="RestorePointButton" Content="⏪ Create restore point"/>
        <Button x:Name="ApplyButton" Content="⚡ Apply selected" FontWeight="SemiBold"/>
        <Button x:Name="UndoButton" Content="↩️ Undo from backup..."/>
        <Button x:Name="SystemRestoreButton" Content="🕘 Open System Restore"/>
        <Button x:Name="MaintenanceButton" Content="🛠️ Maintenance (DISM + SFC)..."/>
      </StackPanel>
      <ProgressBar x:Name="Progress" Height="8" Margin="0,10,0,0" Minimum="0" Maximum="100" Value="0"
                   Foreground="{DynamicResource AccentBrush}" Background="{DynamicResource SurfaceBrush}" BorderBrush="{DynamicResource BorderBrush}"/>
      <TextBlock x:Name="ProgressText" Foreground="{DynamicResource MutedBrush}" Margin="0,4,0,0"/>
    </StackPanel>

    <TextBox x:Name="LogBox" Grid.Row="5" Margin="0,10,0,0" IsReadOnly="True"
             VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"
             FontFamily="Consolas" FontSize="12"/>

    <TextBlock x:Name="CopyrightText" Grid.Row="6" Margin="0,10,0,0" FontSize="11"
               HorizontalAlignment="Center" Foreground="{DynamicResource MutedBrush}"
               Text="© minh3197 — Auto Optimize 2.0.0"/>
  </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

function Get-Control([string]$Name) { $window.FindName($Name) }

$logBox       = Get-Control 'LogBox'
$progress     = Get-Control 'Progress'
$progressText = Get-Control 'ProgressText'
$searchBox    = Get-Control 'SearchBox'
$tweakPanel   = Get-Control 'TweakPanel'
$selectedText = Get-Control 'SelectedCount'

(Get-Control 'CopyrightText').Text =
    "© $((Get-Date).Year) minh3197 — Auto Optimize 2.0.0"

function Set-AOTheme {
    param([bool]$Light)
    $script:LightTheme = $Light
    if ($Light) {
        $palette = @{ BgBrush='#F3F3F3'; SurfaceBrush='#FFFFFF'; FgBrush='#1B1B1B'
                      MutedBrush='#5D5D5D'; BorderBrush='#D9D9D9'; AccentBrush='#0067C0' }
    } else {
        $palette = @{ BgBrush='#202020'; SurfaceBrush='#2B2B2B'; FgBrush='#F3F3F3'
                      MutedBrush='#A8A8A8'; BorderBrush='#3D3D3D'; AccentBrush='#4CC2FF' }
    }
    foreach ($key in $palette.Keys) {
        $window.Resources[$key].Color =
            [System.Windows.Media.ColorConverter]::ConvertFromString($palette[$key])
    }
    (Get-Control 'ThemeButton').Content = if ($Light) { '🌙 Dark mode' } else { '☀️ Light mode' }
}
Set-AOTheme -Light $script:LightTheme
(Get-Control 'ThemeButton').Add_Click({ Set-AOTheme -Light (-not $script:LightTheme) })

function Add-Log {
    param([string]$Line, [string]$Level = 'Info')
    $logBox.AppendText("$Line`r`n")
    $logBox.ScrollToEnd()
    # Pump the dispatcher so the log/progress repaint during long operations.
    $frame = New-Object System.Windows.Threading.DispatcherFrame
    [System.Windows.Threading.Dispatcher]::CurrentDispatcher.BeginInvoke(
        [System.Windows.Threading.DispatcherPriority]::Background,
        [System.Action]{ $frame.Continue = $false }) | Out-Null
    [System.Windows.Threading.Dispatcher]::PushFrame($frame)
}
$script:OnLog = { param($line, $level) Add-Log $line $level }
$script:OnProgress = {
    param($current, $total, $name)
    $progress.Value = if ($total -gt 0) { [math]::Round(100 * $current / $total) } else { 0 }
    $progressText.Text = "$current / $total - $name"
    Add-Log "[$current/$total] $name"
}

(Get-Control 'SystemInfoText').Text =
    "$($info.OSName) (build $($info.Build))  |  $($info.CPU)  |  RAM $($info.RAMFreeGB) / $($info.RAMTotalGB) GB free  |  " +
    "$($info.SystemDrive) $($info.DiskFreeGB) / $($info.DiskTotalGB) GB free  |  $($info.ComputerName)"
if (-not $info.IsAdmin) { (Get-Control 'AdminWarning').Visibility = 'Visible' }
if (-not $info.IsSupported) {
    [System.Windows.MessageBox]::Show(
        "This Windows build ($($info.Build)) is not supported. Auto Optimize 2.0.0 supports Windows 10 and 11.",
        'Auto Optimize', 'OK', 'Error') | Out-Null
}

# ------------------------------------------------------------- tweak list UI
$script:CheckBoxes = @{}   # tweak id -> CheckBox (currently visible)
$script:CheckedState = @{} # tweak id -> bool (persists across search filtering)
$script:DangerousUnlocked = $false
$script:DangerousCategory = '⚠️ Dangerous (Advanced)'
$script:CategoryIcons = @{
    'Gaming' = '🎮'; 'Power' = '🔋'; 'Visual' = '🎨'; 'Explorer' = '📁'
    'Input' = '⌨️'; 'System' = '🖥️'; 'Privacy' = '🔒'; 'Shell' = '🐚'
    'Background' = '🌙'; 'Startup' = '🚀'; 'Network' = '🌐'; 'Disk' = '💾'
    'Services' = '⚙️'; 'Scheduled tasks' = '🕒'; 'App removal' = '🧹'
    '⚠️ Dangerous (Advanced)' = '☠️'
}
$script:RiskIcons = @{ 'Low' = '🟢'; 'Medium' = '🟡'; 'High' = '🔴' }

function Sync-DangerousLock {
    # Locked: every Dangerous checkbox is disabled and forced unchecked.
    foreach ($t in $catalog.tweaks) {
        if ($t.category -eq $script:DangerousCategory -and -not $script:DangerousUnlocked) {
            $script:CheckedState[$t.id] = $false
        }
    }
    foreach ($id in $script:CheckBoxes.Keys) {
        $tweak = $catalog.tweaks | Where-Object id -eq $id | Select-Object -First 1
        if ($tweak -and $tweak.category -eq $script:DangerousCategory) {
            $script:CheckBoxes[$id].IsEnabled = $script:DangerousUnlocked
            if (-not $script:DangerousUnlocked) { $script:CheckBoxes[$id].IsChecked = $false }
        }
    }
    Update-SelectedCount
}

function Update-SelectedCount {
    foreach ($id in $script:CheckBoxes.Keys) { $script:CheckedState[$id] = [bool]$script:CheckBoxes[$id].IsChecked }
    $count = @($script:CheckedState.Values | Where-Object { $_ }).Count
    $selectedText.Text = "$count tweak(s) selected"
}

function Build-TweakList {
    param([string]$Filter = '')
    foreach ($id in $script:CheckBoxes.Keys) { $script:CheckedState[$id] = [bool]$script:CheckBoxes[$id].IsChecked }
    $checkedBefore = $script:CheckedState
    $tweakPanel.Children.Clear()
    $script:CheckBoxes = @{}

    $visible = @($catalog.tweaks | Where-Object {
        -not $Filter -or $_.name -like "*$Filter*" -or $_.category -like "*$Filter*" -or $_.description -like "*$Filter*"
    })
    # Dangerous always renders last, collapsed and in warning colors.
    $groups = @($visible | Group-Object category |
        Sort-Object { if ($_.Name -eq $script:DangerousCategory) { 1 } else { 0 } })
    foreach ($group in $groups) {
        $isDangerous = ($group.Name -eq $script:DangerousCategory)
        $icon = $script:CategoryIcons[$group.Name]
        if (-not $icon) { $icon = '•' }
        $expander = New-Object System.Windows.Controls.Expander
        $expander.Header = "$icon $($group.Name) ($($group.Count))"
        $expander.IsExpanded = -not $isDangerous
        $stack = New-Object System.Windows.Controls.StackPanel
        if ($isDangerous) {
            $red = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#D83B01')
            $expander.BorderBrush = $red
            $expander.BorderThickness = '2'
            $expander.Foreground = $red
            $warn = New-Object System.Windows.Controls.TextBlock
            $warn.Text = '☠️ Advanced users only. These tweaks can break features, ' +
                'delay security updates or destabilize Windows. They are never part of a ' +
                'profile, stay locked until you tick the unlock acknowledgement below, ' +
                'and always require a verified System Restore point.'
            $warn.TextWrapping = 'Wrap'
            $warn.Margin = '4,4,8,8'
            $warn.FontWeight = 'SemiBold'
            $warn.Foreground = $red
            $stack.Children.Add($warn) | Out-Null
        }
        foreach ($tweak in $group.Group) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $badges = @("$($script:RiskIcons[$tweak.risk]) risk: $($tweak.risk)")
            if ($tweak.requiresReboot) { $badges += 'restart recommended' }
            if (-not $tweak.reversible) { $badges += 'not auto-reversible' }
            $cb.Content = "$($tweak.name)  [$($badges -join ', ')]"
            $cb.ToolTip = $tweak.description
            $cb.Tag = $tweak.id
            if ($tweak.category -eq $script:DangerousCategory) {
                $cb.IsEnabled = $script:DangerousUnlocked
                if (-not $script:DangerousUnlocked) { $cb.IsChecked = $false }
                elseif ($checkedBefore.ContainsKey($tweak.id)) { $cb.IsChecked = $checkedBefore[$tweak.id] }
            } elseif ($checkedBefore.ContainsKey($tweak.id)) { $cb.IsChecked = $checkedBefore[$tweak.id] }
            $cb.Add_Checked({ Update-SelectedCount })
            $cb.Add_Unchecked({ Update-SelectedCount })
            $desc = New-Object System.Windows.Controls.TextBlock
            $desc.Text = $tweak.description
            $desc.TextWrapping = 'Wrap'
            $desc.Margin = '24,0,8,6'
            $desc.Foreground = $window.Resources['MutedBrush']
            $desc.FontSize = 12
            $stack.Children.Add($cb) | Out-Null
            $stack.Children.Add($desc) | Out-Null
            $script:CheckBoxes[$tweak.id] = $cb
        }
        $expander.Content = $stack
        $tweakPanel.Children.Add($expander) | Out-Null
    }
    if ($visible.Count -eq 0) {
        $none = New-Object System.Windows.Controls.TextBlock
        $none.Text = 'No tweaks match your search.'
        $tweakPanel.Children.Add($none) | Out-Null
    }
    Update-SelectedCount
}

function Set-Profile {
    param([string]$Profile)
    $ids = @(Get-AOTweaksForProfile -Profile $Profile -Catalog $catalog |
        Where-Object { $_.risk -ne 'High' } | ForEach-Object id)
    foreach ($t in $catalog.tweaks) { $script:CheckedState[$t.id] = ($ids -contains $t.id) }
    foreach ($id in $script:CheckBoxes.Keys) {
        $script:CheckBoxes[$id].IsChecked = [bool]$script:CheckedState[$id]
    }
    Add-Log "Profile '$Profile' selected: $($ids.Count) tweak(s). Review the list before applying."
    Update-SelectedCount
}

function Get-SelectedIds {
    foreach ($id in $script:CheckBoxes.Keys) { $script:CheckedState[$id] = [bool]$script:CheckBoxes[$id].IsChecked }
    @($script:CheckedState.GetEnumerator() | Where-Object { $_.Value } | ForEach-Object Key)
}

Build-TweakList
Set-Profile 'Safe'   # Safe is the default; nothing riskier is pre-selected.
Add-Log "⚡ Auto Optimize 2.0.0 ready — $($catalog.tweaks.Count) tweaks loaded. Default profile: 🛡️ Safe. Use 👀 Preview to see exactly what would change."
Add-Log '⏪ Applying always creates a verified System Restore point and a backup manifest first.'
Add-Log '☠️ Dangerous tweaks are locked. Tick the unlock acknowledgement only if you understand the risks.' 'Warning'

# ------------------------------------------------------------------- events
(Get-Control 'ProfileSafe').Add_Click({ Set-Profile 'Safe' })
(Get-Control 'ProfileBalanced').Add_Click({ Set-Profile 'Balanced' })
(Get-Control 'ProfileGaming').Add_Click({ Set-Profile 'Gaming' })
(Get-Control 'ProfileLightweight').Add_Click({ Set-Profile 'Lightweight' })
(Get-Control 'SelectNone').Add_Click({
    foreach ($t in $catalog.tweaks) { $script:CheckedState[$t.id] = $false }
    foreach ($cb in $script:CheckBoxes.Values) { $cb.IsChecked = $false }
    Update-SelectedCount
})
$searchBox.Add_TextChanged({ Build-TweakList -Filter $searchBox.Text.Trim() })
(Get-Control 'UnlockDangerous').Add_Checked({
    $script:DangerousUnlocked = $true
    Add-Log '☠️ Dangerous tweaks unlocked. They always require a verified restore point.' 'Warning'
    Sync-DangerousLock
})
(Get-Control 'UnlockDangerous').Add_Unchecked({
    $script:DangerousUnlocked = $false
    Add-Log '🔒 Dangerous tweaks locked again; any Dangerous selection was cleared.' 'Warning'
    Sync-DangerousLock
})

function Set-Busy {
    param([bool]$Busy)
    foreach ($name in 'PreviewButton','RestorePointButton','ApplyButton','UndoButton',
                      'SystemRestoreButton','MaintenanceButton','ProfileSafe','ProfileBalanced',
                      'ProfileGaming','ProfileLightweight','SelectNone','UnlockDangerous') {
        (Get-Control $name).IsEnabled = -not $Busy
    }
    $window.Cursor = if ($Busy) { [System.Windows.Input.Cursors]::Wait } else { $null }
}

(Get-Control 'PreviewButton').Add_Click({
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { Add-Log 'Nothing selected to preview.' 'Warning'; return }
    Set-Busy $true
    try {
        $progress.Value = 0
        Invoke-AOTweaks -TweakIds $ids -WhatIf -Catalog $catalog -OnLog $script:OnLog | Out-Null
        Add-Log 'Preview finished. No changes were made.' 'Success'
    } catch { Add-Log "Preview failed: $($_.Exception.Message)" 'Error' }
    finally { Set-Busy $false; $progressText.Text = '' }
})

(Get-Control 'RestorePointButton').Add_Click({
    Set-Busy $true
    try {
        $rp = New-AORestorePoint -OnLog $script:OnLog
        if ($rp.Success) {
            [System.Windows.MessageBox]::Show($rp.Message, 'Auto Optimize', 'OK', 'Information') | Out-Null
        } else {
            [System.Windows.MessageBox]::Show($rp.Message, 'Auto Optimize', 'OK', 'Warning') | Out-Null
        }
    } catch { Add-Log "Restore point failed: $($_.Exception.Message)" 'Error' }
    finally { Set-Busy $false }
})

(Get-Control 'ApplyButton').Add_Click({
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { Add-Log 'Nothing selected to apply.' 'Warning'; return }
    $dangerous = @($catalog.tweaks | Where-Object { $ids -contains $_.id -and $_.risk -eq 'High' })
    $risky = @($catalog.tweaks | Where-Object { $ids -contains $_.id -and $_.risk -eq 'Medium' })
    $irreversible = @($catalog.tweaks | Where-Object { $ids -contains $_.id -and -not $_.reversible })
    $msg = "Apply $($ids.Count) tweak(s)?`r`n`r`n" +
           "A System Restore point will be created and verified first, and previous values " +
           "will be backed up so you can undo from this app.`r`n"
    if ($dangerous.Count) {
        $msg += "`r`n☠️ DANGEROUS: $($dangerous.Count) High-risk tweak(s) selected:`r`n  - " +
                (($dangerous | ForEach-Object name) -join "`r`n  - ") +
                "`r`nThese can break features or destabilize Windows. A verified restore " +
                "point is mandatory for them; the no-restore-point override is ignored.`r`n"
    }
    if ($risky.Count) { $msg += "`r`n🟡 $($risky.Count) selected tweak(s) are medium risk - check their descriptions.`r`n" }
    if ($irreversible.Count) {
        $msg += "`r`nNot automatically reversible: " +
                (($irreversible | ForEach-Object name) -join '; ') +
                ". Removed apps can be reinstalled from the Microsoft Store.`r`n"
    }
    $answer = [System.Windows.MessageBox]::Show($msg, 'Apply tweaks?', 'YesNo', 'Question')
    if ($answer -ne 'Yes') { Add-Log 'Apply cancelled by user.'; return }

    Set-Busy $true
    try {
        $progress.Value = 0
        $allowNoRp = [bool](Get-Control 'AllowNoRestorePoint').IsChecked
        if ($dangerous.Count -gt 0) { $allowNoRp = $false }  # engine enforces this too
        $summary = Invoke-AOTweaks -TweakIds $ids -Catalog $catalog -OnLog $script:OnLog `
            -OnProgress $script:OnProgress -AllowNoRestorePoint:$allowNoRp
        $done = "Succeeded: $($summary.Succeeded.Count). Failed: $($summary.Failed.Count)."
        if ($summary.BackupDir) { $done += "`r`nBackup: $($summary.BackupDir)" }
        if ($summary.NeedsReboot) { $done += "`r`nA restart is recommended for some tweaks to take effect." }
        [System.Windows.MessageBox]::Show($done, 'Auto Optimize', 'OK', 'Information') | Out-Null
    } catch {
        Add-Log "Apply stopped: $($_.Exception.Message)" 'Error'
        [System.Windows.MessageBox]::Show($_.Exception.Message, 'Auto Optimize', 'OK', 'Error') | Out-Null
    } finally { Set-Busy $false; $progressText.Text = '' }
})

(Get-Control 'UndoButton').Add_Click({
    $backups = @(Get-AOBackups)
    if ($backups.Count -eq 0) {
        [System.Windows.MessageBox]::Show(
            'No backups found yet. Backups are created automatically before tweaks are applied.',
            'Auto Optimize', 'OK', 'Information') | Out-Null
        return
    }
    # Simple picker: list backups in a dialog window.
    $picker = New-Object System.Windows.Window
    $picker.Title = 'Undo from backup'
    $picker.Width = 520; $picker.Height = 360
    $picker.WindowStartupLocation = 'CenterOwner'
    $picker.Owner = $window
    $picker.Background = $window.Resources['BgBrush']
    $picker.Foreground = $window.Resources['FgBrush']
    $grid = New-Object System.Windows.Controls.Grid
    $grid.Margin = '14'
    $grid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition -Property @{ Height = 'Auto' }))
    $grid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition -Property @{ Height = '*' }))
    $grid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition -Property @{ Height = 'Auto' }))
    $label = New-Object System.Windows.Controls.TextBlock
    $label.Text = 'Choose a backup to undo. Previous values from its manifest will be restored.'
    $label.TextWrapping = 'Wrap'
    [System.Windows.Controls.Grid]::SetRow($label, 0)
    $list = New-Object System.Windows.Controls.ListBox
    $list.Margin = '0,10,0,10'
    foreach ($b in $backups) { $list.Items.Add("$($b.Name)  ($($b.Created))") | Out-Null }
    $list.SelectedIndex = 0
    [System.Windows.Controls.Grid]::SetRow($list, 1)
    $buttons = New-Object System.Windows.Controls.StackPanel
    $buttons.Orientation = 'Horizontal'
    $buttons.HorizontalAlignment = 'Right'
    $undoBtn = New-Object System.Windows.Controls.Button
    $undoBtn.Content = 'Undo this backup'; $undoBtn.Padding = '14,7'; $undoBtn.Margin = '0,0,8,0'
    $cancelBtn = New-Object System.Windows.Controls.Button
    $cancelBtn.Content = 'Cancel'; $cancelBtn.Padding = '14,7'
    $buttons.Children.Add($undoBtn) | Out-Null
    $buttons.Children.Add($cancelBtn) | Out-Null
    [System.Windows.Controls.Grid]::SetRow($buttons, 2)
    $grid.Children.Add($label) | Out-Null
    $grid.Children.Add($list) | Out-Null
    $grid.Children.Add($buttons) | Out-Null
    $picker.Content = $grid
    $script:PickedBackup = $null
    $undoBtn.Add_Click({
        if ($list.SelectedIndex -ge 0) { $script:PickedBackup = $backups[$list.SelectedIndex] }
        $picker.Close()
    })
    $cancelBtn.Add_Click({ $picker.Close() })
    $picker.ShowDialog() | Out-Null

    if (-not $script:PickedBackup) { Add-Log 'Undo cancelled.'; return }
    $answer = [System.Windows.MessageBox]::Show(
        "Undo changes from backup '$($script:PickedBackup.Name)'?",
        'Undo from backup?', 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return }
    Set-Busy $true
    try {
        $progress.Value = 0
        $result = Restore-AOBackup -ManifestPath $script:PickedBackup.ManifestPath `
            -OnLog $script:OnLog -OnProgress $script:OnProgress
        [System.Windows.MessageBox]::Show(
            "Undo finished. Restored entries: $($result.Restored). Failed: $($result.Failed.Count). " +
            "Manual notes: $($result.Manual.Count) (see log). A restart may be needed.",
            'Auto Optimize', 'OK', 'Information') | Out-Null
    } catch {
        Add-Log "Undo failed: $($_.Exception.Message)" 'Error'
        [System.Windows.MessageBox]::Show($_.Exception.Message, 'Auto Optimize', 'OK', 'Error') | Out-Null
    } finally { Set-Busy $false; $progressText.Text = '' }
})

(Get-Control 'SystemRestoreButton').Add_Click({
    try { Start-Process "$env:SystemRoot\System32\rstrui.exe" }
    catch { Add-Log "Could not open System Restore: $($_.Exception.Message)" 'Error' }
})

(Get-Control 'MaintenanceButton').Add_Click({
    $answer = [System.Windows.MessageBox]::Show(
        "Run DISM RestoreHealth and then SFC /scannow?`r`n`r`n" +
        "This repairs Windows component store and system files. It can take 10-30 minutes " +
        "and needs an internet connection for DISM. Output appears in a console window.",
        'Maintenance', 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return }
    try {
        $modulePath = Join-Path $script:SrcDir 'AutoOptimize.psm1'
        $cmd = "Import-Module '$modulePath' -Force; Invoke-AOMaintenance -Tool Both; " +
               "Write-Host ''; Write-Host 'Finished. Press Enter to close.'; Read-Host"
        Start-Process powershell.exe -ArgumentList @(
            '-NoProfile','-ExecutionPolicy','Bypass','-Command',$cmd) -Verb RunAs
        Add-Log 'Maintenance started in a separate console window.'
    } catch { Add-Log "Could not start maintenance: $($_.Exception.Message)" 'Error' }
})

if ($PreviewOnly) {
    Add-Log 'Preview-only mode: Apply is disabled for this session.'
    (Get-Control 'ApplyButton').IsEnabled = $false
}

$window.ShowDialog() | Out-Null

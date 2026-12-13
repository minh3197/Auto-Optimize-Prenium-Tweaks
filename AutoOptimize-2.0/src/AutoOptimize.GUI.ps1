<#
.SYNOPSIS
    Auto Optimize 2.1.0 - WPF GUI (English / Vietnamese).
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
    $bg = '#F5F0FF'; $surface = '#FFFFFF'; $fg = '#241433'; $muted = '#6D5A85'; $border = '#DDD0F5'; $accent = '#7C3AED'
} else {
    $bg = '#17111F'; $surface = '#241A33'; $fg = '#F3EEFF'; $muted = '#B8A6D9'; $border = '#3D2A5C'; $accent = '#A855F7'
}

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="⚡ Auto Optimize 2.1.0" Width="1180" Height="760" MinWidth="960" MinHeight="600"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource BgBrush}" Foreground="{DynamicResource FgBrush}"
        FontFamily="Segoe UI" FontSize="13" Opacity="0">
  <Window.Triggers>
    <EventTrigger RoutedEvent="Window.Loaded">
      <BeginStoryboard>
        <Storyboard>
          <DoubleAnimation Storyboard.TargetProperty="Opacity" From="0" To="1" Duration="0:0:0.35"/>
        </Storyboard>
      </BeginStoryboard>
    </EventTrigger>
  </Window.Triggers>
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
      <Setter Property="RenderTransformOrigin" Value="0.5,0.5"/>
      <Setter Property="RenderTransform">
        <Setter.Value><ScaleTransform ScaleX="1" ScaleY="1"/></Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Trigger.EnterActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.ScaleX" To="1.04" Duration="0:0:0.12"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.ScaleY" To="1.04" Duration="0:0:0.12"/>
          </Storyboard></BeginStoryboard></Trigger.EnterActions>
          <Trigger.ExitActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.ScaleX" To="1" Duration="0:0:0.12"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.ScaleY" To="1" Duration="0:0:0.12"/>
          </Storyboard></BeginStoryboard></Trigger.ExitActions>
        </Trigger>
        <Trigger Property="IsPressed" Value="True">
          <Trigger.EnterActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.ScaleX" To="0.97" Duration="0:0:0.08"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.ScaleY" To="0.97" Duration="0:0:0.08"/>
          </Storyboard></BeginStoryboard></Trigger.EnterActions>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="{DynamicResource SurfaceBrush}"/>
      <Setter Property="Foreground" Value="{DynamicResource FgBrush}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource BorderBrush}"/>
      <Setter Property="Padding" Value="8,6"/>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Background" Value="{DynamicResource SurfaceBrush}"/>
      <Setter Property="Foreground" Value="{DynamicResource FgBrush}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource BorderBrush}"/>
      <Setter Property="Padding" Value="8,5"/>
      <Setter Property="Margin" Value="8,0,0,0"/>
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
  <Grid>
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="224"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <Border Grid.Column="0" Background="#2A1545">
      <Grid Margin="18,20,18,16">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <StackPanel Grid.Row="0">
          <TextBlock Text="⚡ Auto Optimize" FontSize="20" FontWeight="Bold" Foreground="White"/>
          <TextBlock Text="by minh3197" Foreground="#C4B5FD" Margin="0,2,0,22"/>
          <Button x:Name="NavOverview" Content="🏠  Overview" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#7C3AED" Foreground="White" BorderBrush="#7C3AED"/>
          <Button x:Name="NavSystem" Content="🖥️  System config" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavTweaks" Content="⚙️  Tweaks" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavTools" Content="🛠️  Tools" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavDangerous" Content="⚠️  Dangerous" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#4A1630" Foreground="#FCA5A5" BorderBrush="#7F1D3A"/>
          <Button x:Name="NavRestore" Content="⏪  Restore" HorizontalContentAlignment="Left" Margin="0,14,0,0" Background="#A855F7" Foreground="White" BorderBrush="#A855F7" FontWeight="SemiBold"/>
        </StackPanel>
        <TextBlock Grid.Row="2" Text="© minh3197" Foreground="#A78BFA" FontSize="11" HorizontalAlignment="Center"/>
      </Grid>
    </Border>
  <Grid Grid.Column="1" Margin="16">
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
      <TextBlock Text="⚡ Auto Optimize 2.1.0" FontSize="24" FontWeight="SemiBold"/>
      <TextBlock Text="👤 by minh3197" Foreground="{DynamicResource MutedBrush}" FontSize="13" Margin="0,1,0,0"/>
      <TextBlock x:Name="SystemInfoText" Foreground="{DynamicResource MutedBrush}" Margin="0,2,0,0" TextWrapping="Wrap"/>
      <TextBlock x:Name="AdminWarning" Foreground="#D83B01" FontWeight="SemiBold" Margin="0,4,0,0"
                 Text="Not running as administrator: Preview works, but applying tweaks needs admin rights (use Launch-Auto-Optimize.bat)."
                 Visibility="Collapsed"/>
      </StackPanel>
      <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Top" Margin="12,4,0,0">
        <Button x:Name="LanguageButton" Content="🌐 VI" ToolTip="Switch language / Chuyển ngôn ngữ"/>
        <Button x:Name="ThemeButton" Content="🌙 Dark mode" ToolTip="Switch between light and dark mode"/>
      </StackPanel>
    </Grid>

    <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,12,0,0">
      <TextBlock x:Name="ProfileLabel" Text="🎛️ Profile:" VerticalAlignment="Center" Margin="0,0,8,0" FontWeight="SemiBold"/>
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
        <ColumnDefinition Width="Auto"/>
        <ColumnDefinition Width="Auto"/>
      </Grid.ColumnDefinitions>
      <TextBox x:Name="SearchBox" Grid.Column="0" ToolTip="Search tweaks by name, category or description"/>
      <ComboBox x:Name="RiskFilter" Grid.Column="1" Width="150" SelectedIndex="0"
                ToolTip="Filter by risk level"/>
      <Button x:Name="RefreshStateButton" Grid.Column="2" Margin="8,0,0,0"
              Content="🔎 Refresh state" ToolTip="Check which tweaks are already applied"/>
      <TextBlock x:Name="SearchLabel" Grid.Column="3" Text="  🔍 Search tweaks" VerticalAlignment="Center" Foreground="{DynamicResource MutedBrush}"/>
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
        <Button x:Name="ApplyButton" Content="⚡ Apply selected" FontWeight="SemiBold" Background="#7C3AED" Foreground="White" BorderBrush="#A855F7"/>
        <Button x:Name="UndoButton" Content="↩️ Undo from backup..."/>
        <Button x:Name="SystemRestoreButton" Content="🕘 Open System Restore"/>
        <Button x:Name="MaintenanceButton" Content="🛠️ Maintenance (DISM + SFC)..."/>
      </StackPanel>
      <WrapPanel Margin="0,8,0,0">
        <Button x:Name="ExportButton" Content="💾 Export selection"/>
        <Button x:Name="ImportButton" Content="📂 Import selection"/>
        <Button x:Name="BenchmarkButton" Content="📊 Benchmark"/>
        <Button x:Name="StartupButton" Content="🚀 Startup manager"/>
        <Button x:Name="DnsButton" Content="🌐 DNS picker"/>
        <Button x:Name="RestorePointsButton" Content="⏪ Restore points"/>
        <Button x:Name="UpdateButton" Content="🔄 Check update"/>
      </WrapPanel>
      <ProgressBar x:Name="Progress" Height="8" Margin="0,10,0,0" Minimum="0" Maximum="100" Value="0"
                   Foreground="{DynamicResource AccentBrush}" Background="{DynamicResource SurfaceBrush}" BorderBrush="{DynamicResource BorderBrush}"/>
      <TextBlock x:Name="ProgressText" Foreground="{DynamicResource MutedBrush}" Margin="0,4,0,0"/>
      <TextBlock Text="🖥️ Console — what the app is doing right now" FontWeight="SemiBold"
                 Foreground="{DynamicResource AccentBrush}" Margin="0,10,0,0"/>
    </StackPanel>

    <TextBox x:Name="LogBox" Grid.Row="5" Margin="0,10,0,0" IsReadOnly="True"
             VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"
             FontFamily="Consolas" FontSize="12"/>

    <TextBlock x:Name="CopyrightText" Grid.Row="6" Margin="0,10,0,0" FontSize="11"
               HorizontalAlignment="Center" Foreground="{DynamicResource MutedBrush}"
               Text="© minh3197 — Auto Optimize 2.1.0"/>
  </Grid>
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

# Sidebar navigation (Bel's sketch): filter the tweak list per section.
function Set-AONavFilter {
    param([string]$Filter, [string]$Label, [string]$ButtonName = 'NavOverview')
    foreach ($navName in @('NavOverview','NavSystem','NavTweaks','NavTools','NavDangerous')) {
        $navBtn = Get-Control $navName
        if ($navName -eq 'NavDangerous') {
            $navBtn.Background = [System.Windows.Media.Brushes]::Transparent
            $navBtn.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString('#4A1630'))
        } elseif ($navName -eq $ButtonName) {
            $navBtn.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString('#7C3AED'))
        } else {
            $navBtn.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString('#3B2163'))
        }
    }
    $searchBox.Text = $Filter
    Invoke-AOFadeIn -Element $tweakPanel
    Add-Log "🧭 Section opened: $Label"
}
(Get-Control 'NavOverview').Add_Click({ Set-AONavFilter '' '🏠 Overview' 'NavOverview' })
(Get-Control 'NavSystem').Add_Click({ Set-AONavFilter 'System' '🖥️ System config' 'NavSystem' })
(Get-Control 'NavTweaks').Add_Click({ Set-AONavFilter '' '⚙️ Tweaks' 'NavTweaks' })
(Get-Control 'NavTools').Add_Click({ Set-AONavFilter '' '🛠️ Tools (see tool buttons below)' 'NavTools' })
function Show-AODangerousDisclaimer {
    $text = @"
☠️ DANGEROUS (ADVANCED) TWEAKS

I, minh3197, am NOT responsible for any damage, data loss, broken features, or system instability caused by using the tweaks in this section. You use them entirely at your own risk.

Tôi, minh3197, KHÔNG chịu trách nhiệm về bất kỳ hư hỏng, mất dữ liệu, lỗi tính năng hay sự mất ổn định hệ thống nào do việc sử dụng các tweak trong mục này gây ra. Bạn tự chịu hoàn toàn rủi ro khi sử dụng.

A verified System Restore Point is always required before applying these tweaks, and they are never included in any profile.

Continue to the Dangerous section?
"@
    $answer = [System.Windows.MessageBox]::Show($text, '⚠️ Dangerous — use at your own risk / tự chịu rủi ro',
        [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
    return ($answer -eq 'Yes')
}
(Get-Control 'NavDangerous').Add_Click({
    if (Show-AODangerousDisclaimer) {
        Set-AONavFilter 'Dangerous' '⚠️ Dangerous (Advanced)' 'NavDangerous'
        Add-Log '☠️ Dangerous section opened. Author minh3197 is not responsible for damage caused by these tweaks — use at your own risk.' 'Warning'
    } else {
        Add-Log '☠️ Dangerous section not opened (disclaimer declined).' 'Warning'
    }
})
(Get-Control 'NavRestore').Add_Click({
    try {
        $peer = New-Object System.Windows.Automation.Peers.ButtonAutomationPeer((Get-Control 'RestorePointsButton'))
        $peer.Invoke()
    } catch { Add-Log 'Use the Restore points button below.' 'Warning' }
})

# ------------------------------------------------------------- i18n (EN/VI)
# Interface chrome is translated; tweak names/descriptions stay in
# English from the catalog so they match docs and search terms.
$script:Language = 'EN'
$script:Strings = @{
    EN = @{
        DarkMode = '🌙 Dark mode'; LightMode = '☀️ Light mode'
        Profile = '🎛️ Profile:'; SelectNone = '✖ Select none'
        Search = '  🔍 Search tweaks'
        SearchTip = 'Search tweaks by name, category or description'
        RiskAll = 'All risks'; RefreshState = '🔎 Refresh state'
        Unlock = '🔓 I understand these tweaks can break features or destabilize Windows — unlock ⚠️ Dangerous (Advanced) tweaks (advanced users only)'
        AllowNoRp = 'I understand: apply even if a fresh restore point cannot be created (not recommended)'
        Preview = '👀 Preview changes (dry run)'
        CreateRp = '⏪ Create restore point'; Apply = '⚡ Apply selected'
        Undo = '↩️ Undo from backup...'; SystemRestore = '🕘 Open System Restore'
        Maintenance = '🛠️ Maintenance (DISM + SFC)...'
        Export = '💾 Export selection'; Import = '📂 Import selection'
        Benchmark = '📊 Benchmark'; Startup = '🚀 Startup manager'
        Dns = '🌐 DNS picker'; RestorePoints = '⏪ Restore points'
        Update = '🔄 Check update'
        SelectedCount = '{0} tweak(s) selected'
        AdminWarning = 'Not running as administrator: Preview works, but applying tweaks needs admin rights (use Launch-Auto-Optimize.bat).'
        Applied = '✓ Applied'; Partial = '◐ Partial'
        Restart = 'restart recommended'; NotReversible = 'not auto-reversible'
        NoMatch = 'No tweaks match your search / risk filter.'
        DangerousWarn = '☠️ Advanced users only. These tweaks can break features, delay security updates or destabilize Windows. They are never part of a profile, stay locked until you tick the unlock acknowledgement below, and always require a verified System Restore point.'
        LanguageButton = '🌐 VI'
    }
    VI = @{
        DarkMode = '🌙 Chế độ tối'; LightMode = '☀️ Chế độ sáng'
        Profile = '🎛️ Hồ sơ:'; SelectNone = '✖ Bỏ chọn hết'
        Search = '  🔍 Tìm tweak'
        SearchTip = 'Tìm tweak theo tên, nhóm hoặc mô tả (tên tweak giữ tiếng Anh)'
        RiskAll = 'Mọi mức rủi ro'; RefreshState = '🔎 Kiểm tra trạng thái'
        Unlock = '🔓 Tôi hiểu các tweak này có thể làm hỏng tính năng hoặc gây mất ổn định Windows — mở khóa ⚠️ Dangerous (Advanced) (chỉ dành cho người dùng nâng cao)'
        AllowNoRp = 'Tôi hiểu: vẫn áp dụng kể cả khi không tạo được restore point mới (không khuyến khích)'
        Preview = '👀 Xem trước thay đổi (dry run)'
        CreateRp = '⏪ Tạo restore point'; Apply = '⚡ Áp dụng đã chọn'
        Undo = '↩️ Hoàn tác từ backup...'; SystemRestore = '🕘 Mở System Restore'
        Maintenance = '🛠️ Bảo trì (DISM + SFC)...'
        Export = '💾 Xuất lựa chọn'; Import = '📂 Nhập lựa chọn'
        Benchmark = '📊 Đo hiệu năng'; Startup = '🚀 Quản lý khởi động'
        Dns = '🌐 Chọn DNS'; RestorePoints = '⏪ Điểm khôi phục'
        Update = '🔄 Kiểm tra cập nhật'
        SelectedCount = 'Đã chọn {0} tweak'
        AdminWarning = 'Chưa chạy bằng quyền quản trị: Xem trước được, nhưng áp dụng tweak cần quyền admin (dùng Launch-Auto-Optimize.bat).'
        Applied = '✓ Đã áp dụng'; Partial = '◐ Một phần'
        Restart = 'nên khởi động lại'; NotReversible = 'không tự hoàn tác được'
        NoMatch = 'Không có tweak nào khớp tìm kiếm / lọc rủi ro.'
        DangerousWarn = '☠️ Chỉ dành cho người dùng nâng cao. Các tweak này có thể làm hỏng tính năng, trì hoãn cập nhật bảo mật hoặc gây mất ổn định Windows. Chúng không bao giờ nằm trong hồ sơ, bị khóa cho tới khi bạn tick xác nhận mở khóa bên dưới, và luôn yêu cầu System Restore point đã xác minh.'
        LanguageButton = '🌐 EN'
    }
}
function Get-String([string]$Key) { $script:Strings[$script:Language][$Key] }
$script:TweakStates = @{}

(Get-Control 'CopyrightText').Text =
    "© $((Get-Date).Year) minh3197 — Auto Optimize 2.1.0"

function Set-AOTheme {
    param([bool]$Light)
    $script:LightTheme = $Light
    if ($Light) {
        $palette = @{ BgBrush='#F5F0FF'; SurfaceBrush='#FFFFFF'; FgBrush='#241433'
                      MutedBrush='#6D5A85'; BorderBrush='#DDD0F5'; AccentBrush='#7C3AED' }
    } else {
        $palette = @{ BgBrush='#17111F'; SurfaceBrush='#241A33'; FgBrush='#F3EEFF'
                      MutedBrush='#B8A6D9'; BorderBrush='#3D2A5C'; AccentBrush='#A855F7' }
    }
    foreach ($key in $palette.Keys) {
        $window.Resources[$key].Color =
            [System.Windows.Media.ColorConverter]::ConvertFromString($palette[$key])
    }
    (Get-Control 'ThemeButton').Content = if ($Light) { Get-String 'DarkMode' } else { Get-String 'LightMode' }
}
Set-AOTheme -Light $script:LightTheme
(Get-Control 'ThemeButton').Add_Click({ Set-AOTheme -Light (-not $script:LightTheme) })

function Add-Log {
    param([string]$Line, [string]$Level = 'Info')
    $icon = switch ($Level) {
        'Success' { '✅' }
        'Warning' { '⚠️' }
        'Error'   { '❌' }
        default   { '▶️' }
    }
    $stamp = Get-Date -Format 'HH:mm:ss'
    $logBox.AppendText("[$stamp] $icon $Line`r`n")
    $logBox.ScrollToEnd()
    # Pump the dispatcher so the log/progress repaint during long operations.
    $frame = New-Object System.Windows.Threading.DispatcherFrame
    [System.Windows.Threading.Dispatcher]::CurrentDispatcher.BeginInvoke(
        [System.Windows.Threading.DispatcherPriority]::Background,
        [System.Action]{ $frame.Continue = $false }) | Out-Null
    [System.Windows.Threading.Dispatcher]::PushFrame($frame)
}
$script:OnLog = { param($line, $level) Add-Log $line $level }
function Invoke-AOFadeIn {
    param([Parameter(Mandatory)]$Element, [double]$Milliseconds = 220)
    try {
        $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
        $anim.From = 0.25; $anim.To = 1
        $anim.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds($Milliseconds))
        $Element.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $anim)
    } catch { $Element.Opacity = 1 }
}
function Set-AOProgressSmooth {
    param([double]$Percent)
    try {
        $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
        $anim.From = $progress.Value; $anim.To = $Percent
        $anim.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(250))
        $progress.BeginAnimation([System.Windows.Controls.Primitives.RangeBase]::ValueProperty, $anim)
    } catch { $progress.Value = $Percent }
}
$script:OnProgress = {
    param($current, $total, $name)
    Set-AOProgressSmooth -Percent $(if ($total -gt 0) { [math]::Round(100 * $current / $total) } else { 0 })
    $progressText.Text = "⚙️ Running $current / $total — $name"
    Add-Log "⚙️ [$current/$total] $name"
}

(Get-Control 'SystemInfoText').Text =
    "$($info.OSName) (build $($info.Build))  |  $($info.CPU)  |  RAM $($info.RAMFreeGB) / $($info.RAMTotalGB) GB free  |  " +
    "$($info.SystemDrive) $($info.DiskFreeGB) / $($info.DiskTotalGB) GB free  |  $($info.ComputerName)"
if (-not $info.IsAdmin) { (Get-Control 'AdminWarning').Visibility = 'Visible' }
if (-not $info.IsSupported) {
    [System.Windows.MessageBox]::Show(
        "This Windows build ($($info.Build)) is not supported. Auto Optimize 2.1.0 supports Windows 10 and 11.",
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
    $selectedText.Text = (Get-String 'SelectedCount') -f $count
}

function Build-TweakList {
    param([string]$Filter = '', [string]$RiskFilter = 'All')
    foreach ($id in $script:CheckBoxes.Keys) { $script:CheckedState[$id] = [bool]$script:CheckBoxes[$id].IsChecked }
    $checkedBefore = $script:CheckedState
    $tweakPanel.Children.Clear()
    $script:CheckBoxes = @{}

    $visible = @($catalog.tweaks | Where-Object {
        ($RiskFilter -eq 'All' -or $_.risk -eq $RiskFilter) -and
        (-not $Filter -or $_.name -like "*$Filter*" -or $_.category -like "*$Filter*" -or $_.description -like "*$Filter*")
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
            $warn.Text = Get-String 'DangerousWarn'
            $warn.TextWrapping = 'Wrap'
            $warn.Margin = '4,4,8,8'
            $warn.FontWeight = 'SemiBold'
            $warn.Foreground = $red
            $stack.Children.Add($warn) | Out-Null
        }
        foreach ($tweak in $group.Group) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $badges = @("$($script:RiskIcons[$tweak.risk]) risk: $($tweak.risk)")
            if ($script:TweakStates.ContainsKey($tweak.id)) {
                if ($script:TweakStates[$tweak.id] -eq 'Applied') { $badges += Get-String 'Applied' }
                elseif ($script:TweakStates[$tweak.id] -eq 'PartiallyApplied') { $badges += Get-String 'Partial' }
            }
            if ($tweak.requiresReboot) { $badges += Get-String 'Restart' }
            if (-not $tweak.reversible) { $badges += Get-String 'NotReversible' }
            $cb.Content = "$($tweak.name)  [$($badges -join ', ')]"
            $cb.ToolTip = $tweak.description
            $cb.Tag = $tweak.id
            if ($tweak.category -eq $script:DangerousCategory) {
                $cb.IsEnabled = $script:DangerousUnlocked
                if (-not $script:DangerousUnlocked) { $cb.IsChecked = $false }
                elseif ($checkedBefore.ContainsKey($tweak.id)) { $cb.IsChecked = $checkedBefore[$tweak.id] }
            } elseif ($checkedBefore.ContainsKey($tweak.id)) { $cb.IsChecked = $checkedBefore[$tweak.id] }
            $cb.Add_Checked({
                param($sender, $eventArgs)
                Update-SelectedCount
                $checkedId = [string]$sender.Tag
                $checkedTweak = $catalog.tweaks | Where-Object id -eq $checkedId |
                    Select-Object -First 1
                if ($checkedTweak -and $null -ne $checkedTweak.PSObject.Properties['conflicts']) {
                    $selectedNow = Get-SelectedIds
                    foreach ($otherId in @($checkedTweak.conflicts)) {
                        if ($selectedNow -contains $otherId) {
                            $other = $catalog.tweaks | Where-Object id -eq $otherId |
                                Select-Object -First 1
                            Add-Log ("⚔ Conflict: '{0}' conflicts with selected '{1}' — pick one side; applying together will be refused." -f `
                                $checkedTweak.name, $other.name) 'Warning'
                        }
                    }
                }
            })
            $cb.Add_Unchecked({ Update-SelectedCount })
            $desc = New-Object System.Windows.Controls.TextBlock
            $desc.Text = $tweak.description
            if ($null -ne $tweak.PSObject.Properties['conflicts'] -and @($tweak.conflicts).Count -gt 0) {
                $conflictNames = foreach ($otherId in @($tweak.conflicts)) {
                    $other = $catalog.tweaks | Where-Object id -eq $otherId |
                        Select-Object -First 1
                    if ($other) { $other.name }
                }
                $desc.Text += "  ⚔ Conflicts with: $($conflictNames -join '; ')."
            }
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
        $none.Text = Get-String 'NoMatch'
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
    Add-Log "🎛️ Profile '$Profile' selected: $($ids.Count) tweak(s). Review the list before applying."
    Update-SelectedCount
    Invoke-AOFadeIn -Element $tweakPanel
}

function Get-SelectedIds {
    foreach ($id in $script:CheckBoxes.Keys) { $script:CheckedState[$id] = [bool]$script:CheckBoxes[$id].IsChecked }
    @($script:CheckedState.GetEnumerator() | Where-Object { $_.Value } | ForEach-Object Key)
}


function Get-RiskFilterValue {
    $combo = Get-Control 'RiskFilter'
    switch ($combo.SelectedIndex) {
        1 { 'Low' } 2 { 'Medium' } 3 { 'High' } default { 'All' }
    }
}

function Set-AOLanguage {
    param([ValidateSet('EN','VI')][string]$Language)
    $script:Language = $Language
    (Get-Control 'LanguageButton').Content = Get-String 'LanguageButton'
    (Get-Control 'ProfileLabel').Text = Get-String 'Profile'
    (Get-Control 'SelectNone').Content = Get-String 'SelectNone'
    (Get-Control 'SearchLabel').Text = Get-String 'Search'
    $searchBox.ToolTip = Get-String 'SearchTip'
    (Get-Control 'RefreshStateButton').Content = Get-String 'RefreshState'
    (Get-Control 'UnlockDangerous').Content = Get-String 'Unlock'
    (Get-Control 'AllowNoRestorePoint').Content = Get-String 'AllowNoRp'
    (Get-Control 'PreviewButton').Content = Get-String 'Preview'
    (Get-Control 'RestorePointButton').Content = Get-String 'CreateRp'
    (Get-Control 'ApplyButton').Content = Get-String 'Apply'
    (Get-Control 'UndoButton').Content = Get-String 'Undo'
    (Get-Control 'SystemRestoreButton').Content = Get-String 'SystemRestore'
    (Get-Control 'MaintenanceButton').Content = Get-String 'Maintenance'
    (Get-Control 'ExportButton').Content = Get-String 'Export'
    (Get-Control 'ImportButton').Content = Get-String 'Import'
    (Get-Control 'BenchmarkButton').Content = Get-String 'Benchmark'
    (Get-Control 'StartupButton').Content = Get-String 'Startup'
    (Get-Control 'DnsButton').Content = Get-String 'Dns'
    (Get-Control 'RestorePointsButton').Content = Get-String 'RestorePoints'
    (Get-Control 'UpdateButton').Content = Get-String 'Update'
    (Get-Control 'AdminWarning').Text = Get-String 'AdminWarning'
    $combo = Get-Control 'RiskFilter'
    $index = $combo.SelectedIndex
    $combo.Items.Clear()
    foreach ($item in @((Get-String 'RiskAll'), '🟢 Low', '🟡 Medium', '🔴 High')) {
        $combo.Items.Add($item) | Out-Null
    }
    $combo.SelectedIndex = if ($index -ge 0) { $index } else { 0 }
    Set-AOTheme -Light $script:LightTheme
    Build-TweakList -Filter $searchBox.Text.Trim() -RiskFilter (Get-RiskFilterValue)
}

Build-TweakList
Set-Profile 'Safe'   # Safe is the default; nothing riskier is pre-selected.
Set-AOLanguage -Language 'EN'
Add-Log "⚡ Auto Optimize 2.1.0 ready — $($catalog.tweaks.Count) tweaks loaded. Default profile: 🛡️ Safe. Use 👀 Preview to see exactly what would change."
Add-Log '🔎 Tip: Refresh state marks tweaks that are already applied (✓ / ◐). Tweak names stay in English; use 🌐 VI for a Vietnamese interface.' 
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
$searchBox.Add_TextChanged({
    Build-TweakList -Filter $searchBox.Text.Trim() -RiskFilter (Get-RiskFilterValue)
})
(Get-Control 'RiskFilter').Add_SelectionChanged({
    Build-TweakList -Filter $searchBox.Text.Trim() -RiskFilter (Get-RiskFilterValue)
})
(Get-Control 'LanguageButton').Add_Click({
    $next = if ($script:Language -eq 'EN') { 'VI' } else { 'EN' }
    Set-AOLanguage -Language $next
    if ($next -eq 'VI') {
        Add-Log '🌐 Đã chuyển giao diện sang tiếng Việt. Tên và mô tả tweak vẫn giữ tiếng Anh.'
    } else {
        Add-Log '🌐 Interface language: English.'
    }
})
(Get-Control 'UnlockDangerous').Add_Checked({
    if (-not (Show-AODangerousDisclaimer)) {
        (Get-Control 'UnlockDangerous').IsChecked = $false
        Add-Log '☠️ Dangerous unlock cancelled (disclaimer declined).' 'Warning'
        return
    }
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
                      'ProfileGaming','ProfileLightweight','SelectNone','UnlockDangerous',
                      'ExportButton','ImportButton','BenchmarkButton','StartupButton',
                      'DnsButton','RestorePointsButton','UpdateButton','RefreshStateButton',
                      'LanguageButton','ThemeButton','RiskFilter') {
        (Get-Control $name).IsEnabled = -not $Busy
    }
    $window.Cursor = if ($Busy) { [System.Windows.Input.Cursors]::Wait } else { $null }
}

(Get-Control 'PreviewButton').Add_Click({
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { Add-Log 'Nothing selected to preview.' 'Warning'; return }
    Show-ConflictWarning -Conflicts (Get-SelectedConflicts)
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
    $conflicts = Get-SelectedConflicts
    if ($conflicts.Count -gt 0) {
        Show-ConflictWarning -Conflicts $conflicts
        $pairs = ($conflicts | ForEach-Object {
            "'$($_.FirstName)' vs '$($_.SecondName)'" }) -join "`r`n"
        [System.Windows.MessageBox]::Show(
            "Conflicting tweaks are selected together:`r`n$pairs`r`n`r`nPick one side of each pair, then apply again.",
            'Auto Optimize', 'OK', 'Warning') | Out-Null
        return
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

# ------------------------------------------------------- 2.1.0 tool buttons

function Get-SelectedConflicts {
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { return @() }
    @(Get-AOTweakConflicts -TweakIds $ids -Catalog $catalog)
}

function Show-ConflictWarning {
    param([object[]]$Conflicts)
    foreach ($conflict in $Conflicts) {
        Add-Log ("⚔ Conflict: '{0}' vs '{1}' — pick one side." -f `
            $conflict.FirstName, $conflict.SecondName) 'Warning'
    }
}

(Get-Control 'RefreshStateButton').Add_Click({
    Set-Busy $true
    try {
        Add-Log '🔎 Checking which tweaks are already applied (reads current values only)...'
        $states = @(Get-AOTweakState -Catalog $catalog)
        $script:TweakStates = @{}
        foreach ($state in $states) { $script:TweakStates[$state.Id] = $state.State }
        Build-TweakList -Filter $searchBox.Text.Trim() -RiskFilter (Get-RiskFilterValue)
        $applied = @($states | Where-Object { $_.State -eq 'Applied' }).Count
        $partial = @($states | Where-Object { $_.State -eq 'PartiallyApplied' }).Count
        Add-Log "✓ State check done: $applied applied, $partial partially applied, $($states.Count) total." 'Success'
    } catch { Add-Log "State check failed: $($_.Exception.Message)" 'Error' }
    finally { Set-Busy $false }
})

(Get-Control 'ExportButton').Add_Click({
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { Add-Log 'Nothing selected to export.' 'Warning'; return }
    $dialog = New-Object Microsoft.Win32.SaveFileDialog
    $dialog.Filter = 'JSON selection (*.json)|*.json'
    $dialog.FileName = 'auto-optimize-selection.json'
    if ($dialog.ShowDialog()) {
        try {
            Export-AOSelection -Path $dialog.FileName -TweakIds $ids | Out-Null
            Add-Log "💾 Exported $($ids.Count) tweak(s) to $($dialog.FileName)." 'Success'
        } catch { Add-Log "Export failed: $($_.Exception.Message)" 'Error' }
    }
})

(Get-Control 'ImportButton').Add_Click({
    $dialog = New-Object Microsoft.Win32.OpenFileDialog
    $dialog.Filter = 'JSON selection (*.json)|*.json'
    if (-not $dialog.ShowDialog()) { return }
    try {
        $imported = Import-AOSelection -Path $dialog.FileName -Catalog $catalog
        foreach ($t in $catalog.tweaks) {
            $script:CheckedState[$t.id] = ($imported.TweakIds -contains $t.id)
        }
        if (-not $script:DangerousUnlocked -and $imported.DangerousIds.Count -gt 0) {
            foreach ($id in $imported.DangerousIds) { $script:CheckedState[$id] = $false }
            Add-Log "🔒 $($imported.DangerousIds.Count) Dangerous tweak(s) in the file stayed locked and were not selected. Unlock Dangerous first, then import again." 'Warning'
        }
        if ($imported.UnknownIds.Count -gt 0) {
            Add-Log "Ignored unknown tweak id(s): $($imported.UnknownIds -join ', ')" 'Warning'
        }
        Build-TweakList -Filter $searchBox.Text.Trim() -RiskFilter (Get-RiskFilterValue)
        Show-ConflictWarning -Conflicts (Get-SelectedConflicts)
        Add-Log "📂 Imported selection from $($dialog.FileName)." 'Success'
    } catch { Add-Log "Import failed: $($_.Exception.Message)" 'Error' }
})

(Get-Control 'BenchmarkButton').Add_Click({
    Set-Busy $true
    try {
        $saved = Save-AOBenchmarkSnapshot
        $snap = $saved.Snapshot
        Add-Log ("📊 Benchmark saved: {0}" -f $saved.Path) 'Success'
        Add-Log ("RAM free {0}/{1} GB · processes {2} · running services {3} · disk free {4} GB · uptime {5} h · CPU load {6}%" -f `
            $snap.ramFreeGB, $snap.ramTotalGB, $snap.processCount,
            $snap.runningServiceCount, $snap.diskFreeGB, $snap.uptimeHours,
            $snap.cpuLoadPercent)
        if ($saved.Previous) {
            $prev = $saved.Previous.Snapshot
            Add-Log ("Delta vs previous snapshot: RAM free {0:+0.00;-0.00} GB · processes {1:+0;-0} · services {2:+0;-0} · disk free {3:+0.00;-0.00} GB" -f `
                ($snap.ramFreeGB - $prev.ramFreeGB),
                ($snap.processCount - $prev.processCount),
                ($snap.runningServiceCount - $prev.runningServiceCount),
                ($snap.diskFreeGB - $prev.diskFreeGB))
        } else {
            Add-Log 'First benchmark snapshot saved. Run it again after tweaking/rebooting to compare.'
        }
    } catch { Add-Log "Benchmark failed: $($_.Exception.Message)" 'Error' }
    finally { Set-Busy $false }
})

function New-AODialog {
    param([string]$Title, [int]$Width = 640, [int]$Height = 480)
    $dialog = New-Object System.Windows.Window
    $dialog.Title = $Title
    $dialog.Width = $Width; $dialog.Height = $Height
    $dialog.WindowStartupLocation = 'CenterOwner'
    $dialog.Owner = $window
    $dialog.Background = $window.Resources['BgBrush']
    $dialog.Foreground = $window.Resources['FgBrush']
    $grid = New-Object System.Windows.Controls.Grid
    $grid.Margin = '14'
    $grid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition -Property @{ Height = 'Auto' }))
    $grid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition -Property @{ Height = '*' }))
    $grid.RowDefinitions.Add((New-Object System.Windows.Controls.RowDefinition -Property @{ Height = 'Auto' }))
    $dialog.Content = $grid
    [pscustomobject]@{ Window = $dialog; Grid = $grid }
}

function Add-AODialogLabel {
    param($Dialog, [string]$Text)
    $label = New-Object System.Windows.Controls.TextBlock
    $label.Text = $Text; $label.TextWrapping = 'Wrap'
    [System.Windows.Controls.Grid]::SetRow($label, 0)
    $Dialog.Grid.Children.Add($label) | Out-Null
}

function Add-AODialogButtons {
    param($Dialog, [object[]]$Buttons)
    $panel = New-Object System.Windows.Controls.StackPanel
    $panel.Orientation = 'Horizontal'; $panel.HorizontalAlignment = 'Right'
    $panel.Margin = '0,10,0,0'
    foreach ($button in $Buttons) {
        $button.Padding = '14,7'; $button.Margin = '0,0,8,0'
        $panel.Children.Add($button) | Out-Null
    }
    [System.Windows.Controls.Grid]::SetRow($panel, 2)
    $Dialog.Grid.Children.Add($panel) | Out-Null
}

(Get-Control 'StartupButton').Add_Click({
    Set-Busy $true
    try {
        $apps = @(Get-AOStartupApps)
        if ($apps.Count -eq 0) {
            [System.Windows.MessageBox]::Show('No startup apps found in the Run keys.',
                'Auto Optimize', 'OK', 'Information') | Out-Null
            return
        }
        $dialog = New-AODialog -Title '🚀 Startup manager' -Width 680 -Height 520
        Add-AODialogLabel -Dialog $dialog -Text `
            'Ticked = starts with Windows. Toggling only flips the StartupApproved flag; the original entry is never deleted. A restore point is created before changes.'
        $scroll = New-Object System.Windows.Controls.ScrollViewer
        $scroll.VerticalScrollBarVisibility = 'Auto'
        $scroll.Margin = '0,10,0,0'
        $stack = New-Object System.Windows.Controls.StackPanel
        $rows = @()
        foreach ($app in $apps) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Content = "$($app.Name)  [$($app.Scope)]"
            $cb.ToolTip = $app.Command
            $cb.IsChecked = [bool]$app.Enabled
            $cb.Margin = '4,3'
            $stack.Children.Add($cb) | Out-Null
            $rows += [pscustomobject]@{ App = $app; CheckBox = $cb }
        }
        $scroll.Content = $stack
        [System.Windows.Controls.Grid]::SetRow($scroll, 1)
        $dialog.Grid.Children.Add($scroll) | Out-Null
        $applyBtn = New-Object System.Windows.Controls.Button
        $applyBtn.Content = 'Apply startup changes'
        $cancelBtn = New-Object System.Windows.Controls.Button
        $cancelBtn.Content = 'Cancel'
        Add-AODialogButtons -Dialog $dialog -Buttons @($applyBtn, $cancelBtn)
        $script:StartupChanges = @()
        $applyBtn.Add_Click({
            $script:StartupChanges = @($rows | Where-Object {
                [bool]$_.CheckBox.IsChecked -ne [bool]$_.App.Enabled })
            $dialog.Window.Close()
        })
        $cancelBtn.Add_Click({ $dialog.Window.Close() })
        $dialog.Window.ShowDialog() | Out-Null

        if ($script:StartupChanges.Count -eq 0) {
            Add-Log 'Startup manager: no changes.'
            return
        }
        $answer = [System.Windows.MessageBox]::Show(
            "Change $($script:StartupChanges.Count) startup app(s)? A restore point will be created first.",
            'Startup manager', 'YesNo', 'Question')
        if ($answer -ne 'Yes') { return }
        $rp = New-AORestorePoint -OnLog $script:OnLog
        if (-not $rp.Success) {
            Add-Log "Startup changes stopped: $($rp.Message)" 'Error'
            return
        }
        foreach ($change in $script:StartupChanges) {
            try {
                $enabled = [bool]$change.CheckBox.IsChecked
                Set-AOStartupAppEnabled -Name $change.App.Name `
                    -Scope $change.App.Scope -Enabled $enabled | Out-Null
                Add-Log "🚀 Startup '$($change.App.Name)' ($($change.App.Scope)) -> $(if ($enabled) { 'enabled' } else { 'disabled' })." 'Success'
            } catch {
                Add-Log "Startup '$($change.App.Name)' failed: $($_.Exception.Message)" 'Error'
            }
        }
    } catch { Add-Log "Startup manager failed: $($_.Exception.Message)" 'Error' }
    finally { Set-Busy $false }
})

(Get-Control 'DnsButton').Add_Click({
    Set-Busy $true
    try {
        Add-Log '🌐 Testing DNS server latency (ICMP ping)...'
        $results = @(Test-AODnsLatency)
        foreach ($r in $results) {
            Add-Log ("  {0} {1}: {2}" -f $r.Name, $r.Address,
                $(if ($r.Reachable) { "$($r.LatencyMs) ms" } else { 'no reply' }))
        }
        $dialog = New-AODialog -Title '🌐 DNS picker' -Width 560 -Height 440
        Add-AODialogLabel -Dialog $dialog -Text `
            'Pick a DNS server for the active adapter(s). Administrator rights are required. The previous DNS configuration is backed up to a manifest first; Automatic restores DHCP DNS.'
        $list = New-Object System.Windows.Controls.ListBox
        $list.Margin = '0,10,0,0'
        $options = @([pscustomobject]@{ Label = 'Automatic (DHCP)'; Address = $null })
        foreach ($r in $results | Where-Object { $_.Name -in 'Cloudflare','Google','Quad9' }) {
            $latency = if ($r.Reachable) { "$($r.LatencyMs) ms" } else { 'no reply' }
            $options += [pscustomobject]@{
                Label = "$($r.Name) — $($r.Address)  ($latency)"; Address = $r.Address }
        }
        foreach ($option in $options) { $list.Items.Add($option.Label) | Out-Null }
        $list.SelectedIndex = 0
        [System.Windows.Controls.Grid]::SetRow($list, 1)
        $dialog.Grid.Children.Add($list) | Out-Null
        $applyBtn = New-Object System.Windows.Controls.Button
        $applyBtn.Content = 'Apply DNS'
        $cancelBtn = New-Object System.Windows.Controls.Button
        $cancelBtn.Content = 'Cancel'
        Add-AODialogButtons -Dialog $dialog -Buttons @($applyBtn, $cancelBtn)
        $script:PickedDns = $null
        $applyBtn.Add_Click({
            if ($list.SelectedIndex -ge 0) { $script:PickedDns = $options[$list.SelectedIndex] }
            $dialog.Window.Close()
        })
        $cancelBtn.Add_Click({ $dialog.Window.Close() })
        $dialog.Window.ShowDialog() | Out-Null

        if (-not $script:PickedDns) { Add-Log 'DNS picker cancelled.'; return }
        if ($null -eq $script:PickedDns.Address) {
            Reset-AODnsServer | Out-Null
            Add-Log '🌐 DNS reset to Automatic (DHCP) on active adapters.' 'Success'
        } else {
            $result = Set-AODnsServer -ServerAddresses @($script:PickedDns.Address)
            Add-Log "🌐 DNS set to $($script:PickedDns.Address). Previous configuration backed up: $($result.ManifestPath)" 'Success'
        }
    } catch { Add-Log "DNS picker failed: $($_.Exception.Message)" 'Error' }
    finally { Set-Busy $false }
})

(Get-Control 'RestorePointsButton').Add_Click({
    $dialog = New-AODialog -Title '⏪ Restore Point manager' -Width 680 -Height 480
    Add-AODialogLabel -Dialog $dialog -Text `
        'Existing System Restore points, newest first. Creating one needs administrator rights; Windows normally allows one new point per 24 hours.'
    $list = New-Object System.Windows.Controls.ListBox
    $list.Margin = '0,10,0,0'
    [System.Windows.Controls.Grid]::SetRow($list, 1)
    $dialog.Grid.Children.Add($list) | Out-Null
    $refreshList = {
        $list.Items.Clear()
        $points = @(Get-AORestorePoints)
        if ($points.Count -eq 0) {
            $list.Items.Add('(no restore points found)') | Out-Null
        }
        foreach ($point in $points) {
            $list.Items.Add("#$($point.SequenceNumber)  $($point.CreationTime)  —  $($point.Description)") | Out-Null
        }
    }
    & $refreshList
    $createBtn = New-Object System.Windows.Controls.Button
    $createBtn.Content = 'Create new'
    $openBtn = New-Object System.Windows.Controls.Button
    $openBtn.Content = 'Open System Restore'
    $closeBtn = New-Object System.Windows.Controls.Button
    $closeBtn.Content = 'Close'
    Add-AODialogButtons -Dialog $dialog -Buttons @($createBtn, $openBtn, $closeBtn)
    $createBtn.Add_Click({
        $rp = New-AORestorePoint -OnLog $script:OnLog
        [System.Windows.MessageBox]::Show($rp.Message, 'Auto Optimize', 'OK',
            $(if ($rp.Success) { 'Information' } else { 'Warning' })) | Out-Null
        & $refreshList
    })
    $openBtn.Add_Click({
        try { Start-Process "$env:SystemRoot\System32\rstrui.exe" }
        catch { Add-Log "Could not open System Restore: $($_.Exception.Message)" 'Error' }
    })
    $closeBtn.Add_Click({ $dialog.Window.Close() })
    $dialog.Window.ShowDialog() | Out-Null
})

(Get-Control 'UpdateButton').Add_Click({
    Set-Busy $true
    try {
        Add-Log '🔄 Checking GitHub Releases for updates (notify only, nothing is installed)...'
        $update = Test-AOUpdate
        Add-Log $update.Message $(if ($update.UpdateAvailable) { 'Warning' } else { 'Info' })
        if ($update.ReleaseUrl) { Add-Log "Release page: $($update.ReleaseUrl)" }
        [System.Windows.MessageBox]::Show($update.Message, 'Auto Optimize', 'OK',
            'Information') | Out-Null
    } catch { Add-Log "Update check failed: $($_.Exception.Message)" 'Error' }
    finally { Set-Busy $false }
})


if ($PreviewOnly) {
    Add-Log 'Preview-only mode: Apply is disabled for this session.'
    (Get-Control 'ApplyButton').IsEnabled = $false
}

$window.ShowDialog() | Out-Null

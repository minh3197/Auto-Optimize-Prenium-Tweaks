<#
.SYNOPSIS
    Auto Optimize 2.1.0.1 - WPF GUI (English / Vietnamese).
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
$script:Language = 'EN'

# ------------------------------------------------------------ theme (system)
$script:LightTheme = $true
try {
    $v = Get-ItemPropertyValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' `
        -Name 'AppsUseLightTheme' -ErrorAction Stop
    $script:LightTheme = ($v -eq 1)
} catch { }
if ($script:LightTheme) {
    $bg = '#F5F0FF'; $surface = '#B8FFFFFF'; $fg = '#241433'; $muted = '#6D5A85'; $border = '#99C4B5FD'; $accent = '#7C3AED'
    $glass = '#99FFFFFF'; $console = '#CC1E1430'; $sidebar = '#E62A1545'
} else {
    $bg = '#17111F'; $surface = '#B3241A33'; $fg = '#F3EEFF'; $muted = '#B8A6D9'; $border = '#663D2A5C'; $accent = '#A855F7'
    $glass = '#8C2E1F47'; $console = '#B3120C1C'; $sidebar = '#D92A1545'
}

$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="⚡ Auto Optimize 2.1.0.1" Width="1280" Height="820" MinWidth="1024" MinHeight="640"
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
    <SolidColorBrush x:Key="GlassBrush" Color="$glass"/>
    <SolidColorBrush x:Key="ConsoleBrush" Color="$console"/>
    <SolidColorBrush x:Key="SidebarBrush" Color="$sidebar"/>
    <LinearGradientBrush x:Key="ProgressBrush" StartPoint="0,0" EndPoint="1,0">
      <GradientStop Color="#7C3AED" Offset="0"/>
      <GradientStop Color="#D946EF" Offset="0.55"/>
      <GradientStop Color="#38BDF8" Offset="1"/>
    </LinearGradientBrush>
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
        <Setter.Value>
          <TransformGroup>
            <ScaleTransform ScaleX="1" ScaleY="1"/>
            <TranslateTransform X="0" Y="0"/>
          </TransformGroup>
        </Setter.Value>
      </Setter>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="12"
                    Padding="{TemplateBinding Padding}">
              <Border.Effect>
                <DropShadowEffect BlurRadius="14" ShadowDepth="2" Opacity="0.20" Color="#7C3AED"/>
              </Border.Effect>
              <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}"
                                VerticalAlignment="Center"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Trigger.EnterActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleX" To="1.04" Duration="0:0:0.12"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleY" To="1.04" Duration="0:0:0.12"/>
          </Storyboard></BeginStoryboard></Trigger.EnterActions>
          <Trigger.ExitActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleX" To="1" Duration="0:0:0.12"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleY" To="1" Duration="0:0:0.12"/>
          </Storyboard></BeginStoryboard></Trigger.ExitActions>
        </Trigger>
        <Trigger Property="IsPressed" Value="True">
          <Trigger.EnterActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleX" To="0.97" Duration="0:0:0.08"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleY" To="0.97" Duration="0:0:0.08"/>
          </Storyboard></BeginStoryboard></Trigger.EnterActions>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="NavButton" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="12"
                    Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>

      <Setter Property="RenderTransformOrigin" Value="0.5,0.5"/>
      <Setter Property="RenderTransform">
        <Setter.Value>
          <TransformGroup>
            <ScaleTransform ScaleX="1" ScaleY="1"/>
            <TranslateTransform X="0" Y="0"/>
          </TransformGroup>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Trigger.EnterActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[1].X" To="5" Duration="0:0:0.16"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleX" To="1.02" Duration="0:0:0.16"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleY" To="1.02" Duration="0:0:0.16"/>
          </Storyboard></BeginStoryboard></Trigger.EnterActions>
          <Trigger.ExitActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[1].X" To="0" Duration="0:0:0.16"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleX" To="1" Duration="0:0:0.16"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleY" To="1" Duration="0:0:0.16"/>
          </Storyboard></BeginStoryboard></Trigger.ExitActions>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="PillButton" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Padding" Value="16,7"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="999"
                    Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True">
          <Trigger.EnterActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleX" To="1.07" Duration="0:0:0.13"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleY" To="1.07" Duration="0:0:0.13"/>
          </Storyboard></BeginStoryboard></Trigger.EnterActions>
          <Trigger.ExitActions><BeginStoryboard><Storyboard>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleX" To="1" Duration="0:0:0.13"/>
            <DoubleAnimation Storyboard.TargetProperty="RenderTransform.Children[0].ScaleY" To="1" Duration="0:0:0.13"/>
          </Storyboard></BeginStoryboard></Trigger.ExitActions>
        </Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="ToggleSwitch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Width="46" Height="26">
              <Border x:Name="Track" CornerRadius="13" Background="#4B3A63" BorderBrush="#6D5A85" BorderThickness="1"/>
              <Ellipse x:Name="Knob" Width="20" Height="20" Fill="White" HorizontalAlignment="Left" Margin="3,0,0,0">
                <Ellipse.RenderTransform><TranslateTransform X="0"/></Ellipse.RenderTransform>
                <Ellipse.Effect><DropShadowEffect BlurRadius="6" ShadowDepth="1" Opacity="0.35"/></Ellipse.Effect>
              </Ellipse>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Track" Property="Background" Value="#7C3AED"/>
                <Setter TargetName="Track" Property="BorderBrush" Value="#A855F7"/>
                <Trigger.EnterActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="Knob" Storyboard.TargetProperty="RenderTransform.X" To="20" Duration="0:0:0.18">
                    <DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction>
                  </DoubleAnimation>
                </Storyboard></BeginStoryboard></Trigger.EnterActions>
                <Trigger.ExitActions><BeginStoryboard><Storyboard>
                  <DoubleAnimation Storyboard.TargetName="Knob" Storyboard.TargetProperty="RenderTransform.X" To="0" Duration="0:0:0.18">
                    <DoubleAnimation.EasingFunction><CubicEase EasingMode="EaseOut"/></DoubleAnimation.EasingFunction>
                  </DoubleAnimation>
                </Storyboard></BeginStoryboard></Trigger.ExitActions>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter Property="Opacity" Value="0.35"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="{DynamicResource GlassBrush}"/>
      <Setter Property="Foreground" Value="{DynamicResource FgBrush}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource BorderBrush}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="10,7"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="14"
                    Padding="{TemplateBinding Padding}">
              <Border.Effect>
                <DropShadowEffect BlurRadius="12" ShadowDepth="1" Opacity="0.14" Color="#7C3AED"/>
              </Border.Effect>
              <ScrollViewer x:Name="PART_ContentHost" Focusable="False"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Background" Value="{DynamicResource GlassBrush}"/>
      <Setter Property="Foreground" Value="{DynamicResource FgBrush}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource BorderBrush}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="12,7"/>
      <Setter Property="Margin" Value="8,0,0,0"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid>
              <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                      BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="12"/>
              <ToggleButton Focusable="False" ClickMode="Press" Background="Transparent" BorderThickness="0"
                            IsChecked="{Binding IsDropDownOpen, RelativeSource={RelativeSource TemplatedParent}, Mode=TwoWay}">
                <ToggleButton.Template>
                  <ControlTemplate TargetType="ToggleButton">
                    <Border Background="Transparent" CornerRadius="12">
                      <TextBlock Text="⌄" HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,12,2"
                                 Foreground="{DynamicResource MutedBrush}" FontSize="16"/>
                    </Border>
                  </ControlTemplate>
                </ToggleButton.Template>
              </ToggleButton>
              <ContentPresenter IsHitTestVisible="False" Margin="{TemplateBinding Padding}" VerticalAlignment="Center"
                                Content="{TemplateBinding SelectionBoxItem}"
                                ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"/>
              <Popup x:Name="PART_Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}"
                     AllowsTransparency="True" Focusable="False" PopupAnimation="Slide">
                <Border MinWidth="{TemplateBinding ActualWidth}" MaxHeight="{TemplateBinding MaxDropDownHeight}"
                        Background="{DynamicResource SurfaceBrush}" BorderBrush="{DynamicResource BorderBrush}"
                        BorderThickness="1" CornerRadius="12" Padding="6">
                  <ScrollViewer><ItemsPresenter/></ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ProgressBar">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Grid>
              <Border x:Name="PART_Track" CornerRadius="999" Background="{TemplateBinding Background}"
                      BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1"/>
              <Border x:Name="PART_Indicator" CornerRadius="999" Background="{TemplateBinding Foreground}"
                      HorizontalAlignment="Left"/>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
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
  <Grid x:Name="RootGrid" Background="{DynamicResource BgBrush}">
    <!-- Decorative blurred purple glows behind the glass layers -->
    <Canvas IsHitTestVisible="False">
      <Ellipse Width="560" Height="560" Canvas.Left="-160" Canvas.Top="-220" Fill="#7C3AED" Opacity="0.34">
        <Ellipse.Effect><BlurEffect Radius="110"/></Ellipse.Effect>
      </Ellipse>
      <Ellipse Width="520" Height="520" Canvas.Right="-140" Canvas.Top="60" Fill="#D946EF" Opacity="0.22">
        <Ellipse.Effect><BlurEffect Radius="120"/></Ellipse.Effect>
      </Ellipse>
      <Ellipse Width="620" Height="620" Canvas.Left="420" Canvas.Bottom="-360" Fill="#2563EB" Opacity="0.20">
        <Ellipse.Effect><BlurEffect Radius="130"/></Ellipse.Effect>
      </Ellipse>
      <Ellipse Width="340" Height="340" Canvas.Right="220" Canvas.Bottom="-140" Fill="#A855F7" Opacity="0.26">
        <Ellipse.Effect><BlurEffect Radius="95"/></Ellipse.Effect>
      </Ellipse>
    </Canvas>
  <Grid x:Name="MainContent">
    <Grid.ColumnDefinitions>
      <ColumnDefinition Width="248"/>
      <ColumnDefinition Width="*"/>
    </Grid.ColumnDefinitions>
    <Border Grid.Column="0" Background="{DynamicResource SidebarBrush}" BorderBrush="#40C4B5FD" BorderThickness="0,0,1,0">
      <Grid Margin="18,20,18,16">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <StackPanel Grid.Row="0">
          <TextBlock Text="⚡ Auto Optimize" FontSize="20" FontWeight="Bold" Foreground="White"/>
          <TextBlock x:Name="SidebarByline" Text="by minh3197" Foreground="#C4B5FD" Margin="0,2,0,22"/>
          <Button x:Name="NavDashboard" Style="{StaticResource NavButton}" Content="🏠  Dashboard" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#8C3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavTweaks" Style="{StaticResource NavButton}" Content="⚙️  Tweaks" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#7C3AED" Foreground="White" BorderBrush="#7C3AED"/>
          <Button x:Name="NavUtilities" Style="{StaticResource NavButton}" Content="🛠️  Utilities  ·  New" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#8C3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavCleaner" Style="{StaticResource NavButton}" Content="🧹  Cleaner" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#8C3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavRestorePoints" Style="{StaticResource NavButton}" Content="⏪  Restore Points" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#8C3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavDns" Style="{StaticResource NavButton}" Content="🌐  DNS Manager" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#8C3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavApps" Style="{StaticResource NavButton}" Content="📦  Apps" HorizontalContentAlignment="Left" Margin="0,0,0,8" Background="#8C3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
          <Button x:Name="NavSettings" Style="{StaticResource NavButton}" Content="🎛️  Settings" HorizontalContentAlignment="Left" Margin="0,14,0,0" Background="#8C3B2163" Foreground="White" BorderBrush="#4C2A7A"/>
        </StackPanel>
        <TextBlock Grid.Row="2" Text="© minh3197" Foreground="#A78BFA" FontSize="11" HorizontalAlignment="Center"/>
      </Grid>
    </Border>
  <Grid Grid.Column="1" Margin="22,18,22,14">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="118"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <Grid Grid.Row="0">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="*"/>
        <ColumnDefinition Width="Auto"/>
      </Grid.ColumnDefinitions>
      <StackPanel Grid.Column="0">
      <TextBlock x:Name="PageTitle" Text="⚙️ Tweaks" FontSize="28" FontWeight="Bold"/>
      <TextBlock x:Name="HeaderSubtitle" Text="Auto Optimize 2.1.0.1 · by minh3197" Foreground="{DynamicResource MutedBrush}" FontSize="13" Margin="0,1,0,0"/>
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

    <Grid Grid.Row="3" Margin="0,2,0,12">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="*"/>
        <ColumnDefinition Width="Auto"/>
      </Grid.ColumnDefinitions>
      <WrapPanel Grid.Column="0">
        <Button x:Name="PillAll" Style="{StaticResource PillButton}" Content="🌈 All" Background="#7C3AED" Foreground="White" BorderBrush="#7C3AED"/>
        <Button x:Name="PillGeneral" Style="{StaticResource PillButton}" Content="🧩 General"/>
        <Button x:Name="PillAppearance" Style="{StaticResource PillButton}" Content="🎨 Appearance"/>
        <Button x:Name="PillPerformance" Style="{StaticResource PillButton}" Content="🚀 Performance"/>
        <Button x:Name="PillPrivacy" Style="{StaticResource PillButton}" Content="🔒 Privacy"/>
        <Button x:Name="PillGaming" Style="{StaticResource PillButton}" Content="🎮 Gaming"/>
        <Button x:Name="PillNetwork" Style="{StaticResource PillButton}" Content="🌐 Network"/>
        <Button x:Name="PillGpu" Style="{StaticResource PillButton}" Content="🖥️ GPU"/>
        <Button x:Name="PillDangerous" Style="{StaticResource PillButton}" Content="⚠️ Dangerous" Foreground="#FCA5A5"/>
      </WrapPanel>
      <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
        <TextBlock x:Name="ShowingText" VerticalAlignment="Center" Foreground="{DynamicResource MutedBrush}" Margin="12,0,12,0"/>
        <Button x:Name="RecommendedButton" Content="✨ Apply Recommended Tweaks" FontWeight="SemiBold" Background="#7C3AED" Foreground="White" BorderBrush="#A855F7"/>
      </StackPanel>
    </Grid>

    <ScrollViewer Grid.Row="4" VerticalScrollBarVisibility="Auto" BorderThickness="0" Background="Transparent">
      <StackPanel x:Name="TweakPanel" Margin="0,0,6,0"/>
    </ScrollViewer>

    <StackPanel Grid.Row="5" Margin="0,12,0,0">
      <CheckBox x:Name="UnlockDangerous" Foreground="#D83B01" FontWeight="SemiBold"
                Content="🔓 I understand these tweaks can break features or destabilize Windows — unlock ⚠️ Dangerous (Advanced) tweaks (advanced users only)"/>
      <CheckBox x:Name="AllowNoRestorePoint"
                Content="⚠️ I understand: apply even if a fresh restore point cannot be created (not recommended) ⏪"/>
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
        <Button x:Name="AuditButton" Content="🔍 System audit"/>
        <Button x:Name="RamButton" Content="🧠 RAM analyzer"/>
        <Button x:Name="PingButton" Content="📶 Ping test"/>
        <Button x:Name="SmartScanButton" Content="🧠 Smart Scan"/>
        <Button x:Name="CacheButton" Content="🧹 Cache report"/>
        <Button x:Name="CacheCleanupButton" Content="🧹 Cache cleanup"/>
        <Button x:Name="FocusButton" Content="🎯 Focus Session"/>
        <Button x:Name="StorageButton" Content="💾 Storage health"/>
        <Button x:Name="HealthButton" Content="❤️ Health score"/>
        <Button x:Name="StartupButton" Content="🚀 Startup manager"/>
        <Button x:Name="DnsButton" Content="🌐 DNS picker"/>
        <Button x:Name="RestorePointsButton" Content="⏪ Restore points"/>
        <Button x:Name="UpdateButton" Content="🔄 Check update"/>
      </WrapPanel>
      <ProgressBar x:Name="Progress" Height="8" Margin="0,10,0,0" Minimum="0" Maximum="100" Value="0"
                   Foreground="{StaticResource ProgressBrush}" Background="{DynamicResource GlassBrush}" BorderBrush="{DynamicResource BorderBrush}"/>
      <TextBlock x:Name="ProgressText" Foreground="{DynamicResource MutedBrush}" Margin="0,4,0,0"/>
      <TextBlock x:Name="ConsoleHeader" Text="🖥️ Console — what the app is doing right now" FontWeight="SemiBold"
                 Foreground="{DynamicResource AccentBrush}" Margin="0,10,0,0"/>
    </StackPanel>

    <TextBox x:Name="LogBox" Grid.Row="6" Margin="0,10,0,0" IsReadOnly="True"
             VerticalScrollBarVisibility="Auto" TextWrapping="Wrap"
             Background="{DynamicResource ConsoleBrush}" Foreground="#EDE9FE"
             FontFamily="Consolas" FontSize="12"/>

    <TextBlock x:Name="CopyrightText" Grid.Row="7" Margin="0,10,0,0" FontSize="11"
               HorizontalAlignment="Center" Foreground="{DynamicResource MutedBrush}"
               Text="© minh3197 — Auto Optimize 2.1.0.1"/>
  </Grid>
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

# Sidebar navigation (Sparkle-style): Dashboard / Tweaks / Utilities /
# Cleaner / Restore Points / DNS Manager / Apps / Settings.
# Dangerous has no sidebar entry: it lives inside the Tweaks list,
# always rendered as the very last section at the bottom.
function Set-AONavFilter {
    param([string]$Filter, [string]$Label, [string]$ButtonName = 'NavTweaks')
    foreach ($navName in @('NavDashboard','NavTweaks','NavUtilities','NavCleaner','NavRestorePoints','NavDns','NavApps','NavSettings')) {
        $navBtn = Get-Control $navName
        if ($navName -eq $ButtonName) {
            $navBtn.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString('#7C3AED'))
        } else {
            $navBtn.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString('#8C3B2163'))
        }
    }
    Invoke-AOPop -Element (Get-Control $ButtonName)
    $searchBox.Text = $Filter
    Invoke-AOFadeIn -Element $tweakPanel
    Add-Log ((Get-String 'SectionOpened') -f $Label)
}
function Invoke-AOToolButton {
    param([string]$Name)
    try {
        $peer = New-Object System.Windows.Automation.Peers.ButtonAutomationPeer((Get-Control $Name))
        $peer.Invoke()
    } catch { Add-Log ((Get-String 'ToolFallback') -f $Name) 'Warning' }
}
(Get-Control 'NavDashboard').Add_Click({
    Set-AONavFilter '' (Get-String 'NavDashboard') 'NavDashboard'
    Add-Log ((Get-String 'DashboardLog') -f $catalog.tweaks.Count)
})
(Get-Control 'NavTweaks').Add_Click({ Set-AONavFilter '' (Get-String 'NavTweaks') 'NavTweaks' })
(Get-Control 'NavUtilities').Add_Click({
    Set-AONavFilter '' (Get-String 'NavUtilities') 'NavUtilities'
    Add-Log (Get-String 'UtilitiesLog')
})
(Get-Control 'NavCleaner').Add_Click({
    Set-AONavFilter '' (Get-String 'NavCleaner') 'NavCleaner'
    Invoke-AOToolButton 'CacheButton'
})
(Get-Control 'NavRestorePoints').Add_Click({
    Set-AONavFilter '' (Get-String 'NavRestorePoints') 'NavRestorePoints'
    Invoke-AOToolButton 'RestorePointsButton'
})
(Get-Control 'NavDns').Add_Click({
    Set-AONavFilter '' (Get-String 'NavDns') 'NavDns'
    Invoke-AOToolButton 'DnsButton'
})
(Get-Control 'NavApps').Add_Click({ Set-AONavFilter 'App removal' (Get-String 'NavApps') 'NavApps' })
(Get-Control 'NavSettings').Add_Click({
    Set-AONavFilter '' (Get-String 'NavSettings') 'NavSettings'
    Add-Log (Get-String 'SettingsLog')
})
function Show-AODisclaimer {
    # Shown before ANY apply action and before unlocking Dangerous.
    # Single-language per mode; generic wording, no author name here.
    $answer = [System.Windows.MessageBox]::Show((Get-String 'DisclaimerText'),
        (Get-String 'DisclaimerTitle'),
        [System.Windows.MessageBoxButton]::YesNo, [System.Windows.MessageBoxImage]::Warning)
    return ($answer -eq 'Yes')
}
function Show-AODangerousDisclaimer { return (Show-AODisclaimer) }
# Filter pills (Sparkle-style). '|' in the filter means OR terms.
function Set-AOPill {
    param([string]$Filter, [string]$Label, [string]$PillName)
    foreach ($pill in @('PillAll','PillGeneral','PillAppearance','PillPerformance','PillPrivacy','PillGaming','PillNetwork','PillGpu','PillDangerous')) {
        $btn = Get-Control $pill
        if ($pill -eq $PillName) {
            $btn.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString('#7C3AED'))
            $btn.Foreground = [System.Windows.Media.Brushes]::White
        } else {
            $btn.Background = $window.Resources['SurfaceBrush']
            $btn.Foreground = if ($pill -eq 'PillDangerous') {
                New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.ColorConverter]::ConvertFromString('#FCA5A5'))
            } else { $window.Resources['FgBrush'] }
        }
    }
    Invoke-AOPop -Element (Get-Control $PillName)
    $searchBox.Text = $Filter
    Invoke-AOFadeIn -Element $tweakPanel
    Add-Log ((Get-String 'FilterLog') -f $Label)
}
(Get-Control 'PillAll').Add_Click({ Set-AOPill '' (Get-String 'PillAll') 'PillAll' })
(Get-Control 'PillGeneral').Add_Click({ Set-AOPill 'System|Explorer|Input|Startup|Disk' (Get-String 'PillGeneral') 'PillGeneral' })
(Get-Control 'PillAppearance').Add_Click({ Set-AOPill 'Visual|Shell' (Get-String 'PillAppearance') 'PillAppearance' })
(Get-Control 'PillPerformance').Add_Click({ Set-AOPill 'Power|Background|Services|Scheduled tasks' (Get-String 'PillPerformance') 'PillPerformance' })
(Get-Control 'PillPrivacy').Add_Click({ Set-AOPill 'Privacy' (Get-String 'PillPrivacy') 'PillPrivacy' })
(Get-Control 'PillGaming').Add_Click({ Set-AOPill 'Gaming' (Get-String 'PillGaming') 'PillGaming' })
(Get-Control 'PillNetwork').Add_Click({ Set-AOPill 'Network' (Get-String 'PillNetwork') 'PillNetwork' })
(Get-Control 'PillGpu').Add_Click({ Set-AOPill 'GPU|graphics|HAGS|shader|HDR|VRR' (Get-String 'PillGpu') 'PillGpu' })
(Get-Control 'PillDangerous').Add_Click({
    if (Show-AODangerousDisclaimer) {
        Set-AOPill 'Dangerous' (Get-String 'PillDangerous') 'PillDangerous'
        Add-Log (Get-String 'DangerousOpened') 'Warning'
    } else { Add-Log (Get-String 'DangerousDeclined') 'Warning' }
})
(Get-Control 'RecommendedButton').Add_Click({
    if (-not (Show-AODisclaimer)) {
        Add-Log (Get-String 'RecommendedCancelled') 'Warning'
        return
    }
    Set-Profile 'Balanced'
    Add-Log (Get-String 'RecommendedSelected')
})

# ------------------------------------------------------------- i18n (EN/VI)
# Two complete language modes: 100% English or 100% Vietnamese.
# GUI chrome, tweak names/descriptions/categories, dialogs and main
# console log lines all follow the selected language.
$script:Strings = @{
    EN = @{
        DarkMode = '🌙 Dark mode'
        LightMode = '☀️ Light mode'
        ThemeTip = 'Switch between light and dark mode'
        LanguageButton = '🌐 VI'
        LanguageTip = 'Switch to Vietnamese'
        SidebarByline = 'by minh3197'
        PageTitle = '⚙️ Tweaks'
        HeaderSubtitle = 'Auto Optimize 2.1.0.1 · by minh3197'
        NavDashboard = '🏠  Dashboard'
        NavTweaks = '⚙️  Tweaks'
        NavUtilities = '🛠️  Utilities  ·  New'
        NavCleaner = '🧹  Cleaner'
        NavRestorePoints = '⏪  Restore Points'
        NavDns = '🌐  DNS Manager'
        NavApps = '📦  Apps'
        NavSettings = '🎛️  Settings'
        Profile = '🎛️ Profile:'
        ProfileSafe = '🛡️ Safe'
        ProfileBalanced = '⚖️ Balanced'
        ProfileGaming = '🎮 Gaming'
        ProfileLightweight = '🪶 Lightweight'
        SelectNone = '✖ Select none'
        Search = '  🔍 Search tweaks'
        SearchTip = 'Search tweaks by name, category or description'
        RiskAll = '🎚️ All risks'
        RiskLow = '🟢 Low'
        RiskMedium = '🟡 Medium'
        RiskHigh = '🔴 High'
        RiskTip = 'Filter by risk level'
        RefreshState = '🔎 Refresh state'
        RefreshTip = 'Check which tweaks are already applied'
        PillAll = '🌈 All'
        PillGeneral = '🧩 General'
        PillAppearance = '🎨 Appearance'
        PillPerformance = '🚀 Performance'
        PillPrivacy = '🔒 Privacy'
        PillGaming = '🎮 Gaming'
        PillNetwork = '🌐 Network'
        PillGpu = '🖥️ GPU'
        PillDangerous = '⚠️ Dangerous'
        Showing = 'Showing {0} of {1} tweaks'
        Recommended = '✨ Apply Recommended Tweaks'
        Unlock = '🔓 I understand these tweaks can break features or destabilize Windows — unlock ⚠️ Dangerous (Advanced) tweaks (advanced users only)'
        AllowNoRp = '⚠️ I understand: apply even if a fresh restore point cannot be created (not recommended)'
        Preview = '👀 Preview changes (dry run)'
        CreateRp = '⏪ Create restore point'
        Apply = '⚡ Apply selected'
        Undo = '↩️ Undo from backup...'
        SystemRestore = '🕘 Open System Restore'
        Maintenance = '🛠️ Maintenance (DISM + SFC)...'
        Export = '💾 Export selection'
        Import = '📂 Import selection'
        Benchmark = '📊 Benchmark'
        Audit = '🔍 System audit'
        Ram = '🧠 RAM analyzer'
        Ping = '📶 Ping test'
        SmartScan = '🧠 Smart Scan'
        Cache = '🧹 Cache report'
        CacheCleanup = '🧹 Cache cleanup'
        Health = '❤️ Health score'
        Focus = '🎯 Focus Session'
        FocusStop = '⏹️ Stop Focus Session'
        Storage = '💾 Storage health'
        Startup = '🚀 Startup manager'
        Dns = '🌐 DNS picker'
        RestorePoints = '⏪ Restore points'
        Update = '🔄 Check update'
        ConsoleHeader = '🖥️ Console — what the app is doing right now'
        SelectedCount = '{0} tweak(s) selected'
        AdminWarning = 'Not running as administrator: Preview works, but applying tweaks needs admin rights (use Launch-Auto-Optimize.bat).'
        Applied = '✅ Applied'
        Partial = '◐ Partial'
        Restart = '🔄 restart recommended'
        NotReversible = '⚠️ not auto-reversible'
        NoMatch = 'No tweaks match your search / risk filter.'
        DangerousWarn = '☠️ Advanced users only. These tweaks can break features, delay security updates or destabilize Windows. They are never part of a profile, stay locked until you tick the unlock acknowledgement below, and always require a verified System Restore point.'
        DangerousHeader = '⚠️ Dangerous (Advanced)  ·  {0}  ·  bottom of Tweaks'
        Docs = '📄 Docs'
        RiskBadge = '{0} {1} risk'
        ConflictWith = '⚔ Conflicts with: {0}.'
        ConflictLog = '⚔ Conflict: ''{0}'' conflicts with selected ''{1}'' — pick one side; applying together will be refused.'
        ProfileSelected = '🎛️ Profile ''{0}'' selected: {1} tweak(s). Review the list before applying.'
        SectionOpened = '🧭 Section opened: {0}'
        FilterLog = '🏷️ Filter: {0}'
        DashboardLog = '🏠 Dashboard: {0} tweaks available. Use 🔍 System audit or 🧠 Smart Scan in Utilities for recommendations.'
        UtilitiesLog = '🛠️ Utilities: System audit, RAM analyzer, Ping test, Smart Scan, Benchmark, Startup manager, Export/Import and Maintenance are in the tools row below.'
        SettingsLog = '🎛️ Settings: use 🌐 language and 🌙/☀️ theme buttons at the top right. Author: minh3197.'
        ToolFallback = 'Use the {0} button in the tools row below.'
        DisclaimerTitle = '⚠️ Disclaimer — use at your own risk'
        DisclaimerText = '⚠️ DISCLAIMER

The author is NOT responsible for any damage, data loss, broken features, or system instability caused by applying tweaks with this app. You use it entirely at your own risk.

☠️ Dangerous (Advanced) tweaks sit at the very bottom of the Tweaks list, stay locked until you acknowledge the risk, are never included in any profile, and always require a verified System Restore Point.

Continue?'
        DangerousOpened = '☠️ Dangerous filter opened (section at the very bottom of Tweaks). The author is not responsible for damage caused by these tweaks — use at your own risk.'
        DangerousDeclined = '☠️ Dangerous filter not opened (disclaimer declined).'
        RecommendedCancelled = '✨ Apply Recommended cancelled (disclaimer declined).'
        RecommendedSelected = '✨ Recommended tweaks selected (Balanced profile). Review, Preview, then Apply.'
        ReadyLog = '⚡ Auto Optimize 2.1.0.1 ready — {0} tweaks loaded. Default profile: 🛡️ Safe. Use 👀 Preview to see exactly what would change.'
        TipLog = '🔎 Tip: Refresh state marks tweaks that are already applied (✓ / ◐). Use 🌐 VI for a fully Vietnamese interface.'
        RestoreFirstLog = '⏪ Applying always creates a verified System Restore point and a backup manifest first.'
        DangerousLockedLog = '☠️ Dangerous tweaks are locked. Tick the unlock acknowledgement only if you understand the risks.'
        LanguageLog = '🌐 Interface language: English.'
        UnlockCancelled = '☠️ Dangerous unlock cancelled (disclaimer declined).'
        Unlocked = '☠️ Dangerous tweaks unlocked. They always require a verified restore point.'
        LockedAgain = '🔒 Dangerous tweaks locked again; any Dangerous selection was cleared.'
        RunningProgress = '⚙️ Running {0} / {1} — {2}'
        UnsupportedBuild = 'This Windows build ({0}) is not supported. Auto Optimize 2.1.0.1 supports Windows 10 and 11.'
        SystemInfo = '{0} (build {1})  |  {2}  |  RAM {3} / {4} GB free  |  {5} {6} / {7} GB free  |  {8}'
        PreviewNone = 'Nothing selected to preview.'
        PreviewFinished = 'Preview finished. No changes were made.'
        PreviewFailed = 'Preview failed: {0}'
        RestorePointFailed = 'Restore point failed: {0}'
        ApplyCancelledDisclaimer = '⚡ Apply cancelled (disclaimer declined).'
        ApplyNone = 'Nothing selected to apply.'
        ApplyConfirmTitle = 'Apply tweaks?'
        ApplyConfirmBody = 'Apply {0} tweak(s)?

A System Restore point will be created and verified first, and previous values will be backed up so you can undo from this app.
'
        ApplyDangerousList = '
☠️ DANGEROUS: {0} High-risk tweak(s) selected:
  - {1}
These can break features or destabilize Windows. A verified restore point is mandatory for them; the no-restore-point override is ignored.
'
        ApplyMedium = '
🟡 {0} selected tweak(s) are medium risk - check their descriptions.
'
        ApplyIrreversible = '
Not automatically reversible: {0}. Removed apps can be reinstalled from the Microsoft Store.
'
        ConflictDialog = 'Conflicting tweaks are selected together:
{0}

Pick one side of each pair, then apply again.'
        ApplyCancelled = 'Apply cancelled by user.'
        ApplyDone = 'Succeeded: {0}. Failed: {1}.'
        ApplyBackup = '
Backup: {0}'
        ApplyRestart = '
A restart is recommended for some tweaks to take effect.'
        ApplyStopped = 'Apply stopped: {0}'
        UndoNone = 'No backups found yet. Backups are created automatically before tweaks are applied.'
        UndoPickerTitle = 'Undo from backup'
        UndoPickerLabel = 'Choose a backup to undo. Previous values from its manifest will be restored.'
        UndoThis = 'Undo this backup'
        Cancel = 'Cancel'
        UndoCancelled = 'Undo cancelled.'
        UndoConfirmTitle = 'Undo from backup?'
        UndoConfirmBody = 'Undo changes from backup ''{0}''?'
        UndoFinished = 'Undo finished. Restored entries: {0}. Failed: {1}. Manual notes: {2} (see log). A restart may be needed.'
        UndoFailed = 'Undo failed: {0}'
        SystemRestoreFailed = 'Could not open System Restore: {0}'
        MaintenanceTitle = 'Maintenance'
        MaintenanceBody = 'Run DISM RestoreHealth and then SFC /scannow?

This repairs Windows component store and system files. It can take 10-30 minutes and needs an internet connection for DISM. Output appears in a console window.'
        MaintenanceStarted = 'Maintenance started in a separate console window.'
        MaintenanceFailed = 'Could not start maintenance: {0}'
        MaintenanceFinished = 'Finished. Press Enter to close.'
        ConflictShort = '⚔ Conflict: ''{0}'' vs ''{1}'' — pick one side.'
        RefreshChecking = '🔎 Checking which tweaks are already applied (reads current values only)...'
        RefreshDone = '✓ State check done: {0} applied, {1} partially applied, {2} total.'
        RefreshFailed = 'State check failed: {0}'
        ExportNone = 'Nothing selected to export.'
        SelectionFilter = 'JSON selection (*.json)|*.json'
        Exported = '💾 Exported {0} tweak(s) to {1}.'
        ExportFailed = 'Export failed: {0}'
        ImportDangerousLocked = '🔒 {0} Dangerous tweak(s) in the file stayed locked and were not selected. Unlock Dangerous first, then import again.'
        ImportUnknown = 'Ignored unknown tweak id(s): {0}'
        Imported = '📂 Imported selection from {0}.'
        ImportFailed = 'Import failed: {0}'
        AuditRunning = '🔍 Running read-only system audit (display, GPU branch, RAM, disk, Restore Points)...'
        AuditFinished = '🔍 Audit finished. Nothing was changed.'
        AuditFailed = 'Audit failed: {0}'
        RamHeader = '🧠 Top processes by RAM right now (read-only):'
        RamTip = '🧠 Tip: browsers, Teams, Discord and launchers are usually the biggest RAM users. Close what you do not need before gaming.'
        RamFailed = 'RAM analyzer failed: {0}'
        PingRunning = '📶 Ping test: gateway, Cloudflare (1.1.1.1), Google (8.8.8.8)...'
        PingNoReply = '📶 {0}: no reply (lost {1}/4)'
        PingResult = '📶 {0}: avg {1} ms, jitter {2} ms, lost {3}/4'
        PingTip = '📶 Lower ping and jitter is better. High jitter usually means Wi-Fi interference; try 5 GHz or a cable.'
        PingFailed = 'Ping test failed: {0}'
        SmartRunning = '🧠 Smart Scan running (read-only, recommendations only)...'
        SmartSuggested = '💡 Suggested tweaks for this machine: {0}'
        SmartFinished = '🧠 Smart Scan finished. Profile selected for review only - use Preview before Apply.'
        SmartFailed = 'Smart Scan failed: {0}'
        CacheRunning = '🧹 Cache report running (read-only size check, deletes nothing)...'
        CacheNotPresent = '{0}: not present or not readable'
        CacheTotal = '🧹 Total measured cache: {0} MB. Use Cache cleanup for the user-scoped part, or Storage Sense / Disk Cleanup for the rest; shader caches rebuild and can cause first-run stutter.'
        CacheFailed = 'Cache report failed: {0}'
        CacheCleanupRunning = '🧹 Cache cleanup preview running (size check only, deletes nothing yet)...'
        CacheCleanupPreviewLine = '{0}: {1} file(s), {2} MB'
        CacheCleanupTotal = '🧹 Cache cleanup preview total: {0} file(s), {1} MB. Only user temp/crash dumps older than 7 days, DirectX shader cache and thumbnail/icon cache files are included; system caches are never deleted here.'
        CacheCleanupNone = '🧹 Cache cleanup: nothing eligible to delete.'
        CacheCleanupCancelled = '🧹 Cache cleanup cancelled; nothing was deleted.'
        CacheCleanupConfirmTitle = 'Delete these cache files?'
        CacheCleanupConfirmBody = 'Delete {0} cache file(s) ({1} MB)?\n\nOnly the previewed user-scoped caches are deleted. Locked files are skipped. Shader and thumbnail caches rebuild automatically and can cause first-run stutter.'
        CacheCleanupFailed = 'Cache cleanup failed: {0}'
        HealthRunning = '❤️ Health score running (read-only reference indicator, not a benchmark)...'
        HealthFinished = '❤️ Health score finished. Nothing was changed.'
        HealthFailed = 'Health score failed: {0}'
        FocusStopping = '🎯 Stopping Focus Session and restoring your exact previous settings...'
        FocusCancelled = '🎯 Focus Session cancelled (disclaimer declined).'
        FocusStarting = '🎯 Starting Focus Session: verified Restore Point first, then notifications/Widgets/Game Bar panel go quiet...'
        FocusFailed = 'Focus Session failed: {0}'
        FocusActiveEarlier = '🎯 A Focus Session from earlier is still active. Use the Focus Session button to stop and restore.'
        StorageRunning = '💾 Storage health check running (read-only)...'
        StorageFinished = '💾 Storage health check finished. Nothing was changed.'
        StorageFailed = 'Storage health failed: {0}'
        BenchmarkSaved = '📊 Benchmark saved: {0}'
        BenchmarkLine = 'RAM free {0}/{1} GB · processes {2} · running services {3} · disk free {4} GB · uptime {5} h · CPU load {6}%'
        BenchmarkDelta = 'Delta vs previous snapshot: RAM free {0:+0.00;-0.00} GB · processes {1:+0;-0} · services {2:+0;-0} · disk free {3:+0.00;-0.00} GB'
        BenchmarkFirst = 'First benchmark snapshot saved. Run it again after tweaking/rebooting to compare.'
        BenchmarkFailed = 'Benchmark failed: {0}'
        StartupNone = 'No startup apps found in the Run keys.'
        StartupTitle = '🚀 Startup manager'
        StartupLabel = 'Ticked = starts with Windows. Toggling only flips the StartupApproved flag; the original entry is never deleted. A restore point is created before changes.'
        StartupApply = 'Apply startup changes'
        StartupNoChanges = 'Startup manager: no changes.'
        StartupConfirmTitle = 'Startup manager'
        StartupConfirmBody = 'Change {0} startup app(s)? A restore point will be created first.'
        StartupStopped = 'Startup changes stopped: {0}'
        StartupEnabled = 'enabled'
        StartupDisabled = 'disabled'
        StartupChanged = '🚀 Startup ''{0}'' ({1}) -> {2}.'
        StartupChangeFailed = 'Startup ''{0}'' failed: {1}'
        StartupFailed = 'Startup manager failed: {0}'
        ScopeCurrentUser = 'Current user'
        ScopeLocalMachine = 'All users'
        ScopeLocalMachine32 = 'All users (32-bit)'
        DnsTesting = '🌐 Testing DNS server latency (ICMP ping)...'
        DnsNoReply = 'no reply'
        DnsTitle = '🌐 DNS picker'
        DnsLabel = 'Pick a DNS server for the active adapter(s). Administrator rights are required. The previous DNS configuration is backed up to a manifest first; Automatic restores DHCP DNS.'
        DnsAutomatic = 'Automatic (DHCP)'
        DnsApply = 'Apply DNS'
        DnsCancelled = 'DNS picker cancelled.'
        DnsReset = '🌐 DNS reset to Automatic (DHCP) on active adapters.'
        DnsSet = '🌐 DNS set to {0}. Previous configuration backed up: {1}'
        DnsFailed = 'DNS picker failed: {0}'
        RestoreManagerTitle = '⏪ Restore Point manager'
        RestoreManagerLabel = 'Existing System Restore points, newest first. Creating one needs administrator rights; Windows normally allows one new point per 24 hours.'
        RestoreNone = '(no restore points found)'
        RestoreCreateNew = 'Create new'
        RestoreOpen = 'Open System Restore'
        Close = 'Close'
        UpdateChecking = '🔄 Checking GitHub Releases for updates (notify only, nothing is installed)...'
        UpdateReleasePage = 'Release page: {0}'
        UpdateFailed = 'Update check failed: {0}'
        PreviewOnly = 'Preview-only mode: Apply is disabled for this session.'
    }
    VI = @{
        DarkMode = '🌙 Chế độ tối'
        LightMode = '☀️ Chế độ sáng'
        ThemeTip = 'Chuyển giữa chế độ sáng và tối'
        LanguageButton = '🌐 EN'
        LanguageTip = 'Chuyển sang tiếng Anh'
        SidebarByline = 'bởi minh3197'
        PageTitle = '⚙️ Tinh chỉnh'
        HeaderSubtitle = 'Auto Optimize 2.1.0.1 · bởi minh3197'
        NavDashboard = '🏠  Tổng quan'
        NavTweaks = '⚙️  Tinh chỉnh'
        NavUtilities = '🛠️  Tiện ích  ·  Mới'
        NavCleaner = '🧹  Dọn dẹp'
        NavRestorePoints = '⏪  Điểm khôi phục'
        NavDns = '🌐  Quản lý DNS'
        NavApps = '📦  Ứng dụng'
        NavSettings = '🎛️  Cài đặt'
        Profile = '🎛️ Hồ sơ:'
        ProfileSafe = '🛡️ An toàn'
        ProfileBalanced = '⚖️ Cân bằng'
        ProfileGaming = '🎮 Chơi game'
        ProfileLightweight = '🪶 Nhẹ'
        SelectNone = '✖ Bỏ chọn hết'
        Search = '  🔍 Tìm tweak'
        SearchTip = 'Tìm tweak theo tên, nhóm hoặc mô tả'
        RiskAll = '🎚️ Mọi mức rủi ro'
        RiskLow = '🟢 Thấp'
        RiskMedium = '🟡 Trung bình'
        RiskHigh = '🔴 Cao'
        RiskTip = 'Lọc theo mức rủi ro'
        RefreshState = '🔎 Kiểm tra trạng thái'
        RefreshTip = 'Kiểm tra tweak nào đã được áp dụng'
        PillAll = '🌈 Tất cả'
        PillGeneral = '🧩 Chung'
        PillAppearance = '🎨 Giao diện'
        PillPerformance = '🚀 Hiệu năng'
        PillPrivacy = '🔒 Riêng tư'
        PillGaming = '🎮 Chơi game'
        PillNetwork = '🌐 Mạng'
        PillGpu = '🖥️ GPU'
        PillDangerous = '⚠️ Nguy hiểm'
        Showing = 'Đang hiện {0} / {1} tweak'
        Recommended = '✨ Áp dụng tweak đề xuất'
        Unlock = '🔓 Tôi hiểu các tweak này có thể làm hỏng tính năng hoặc gây mất ổn định Windows — mở khóa ⚠️ tweak Nguy hiểm (Nâng cao) (chỉ dành cho người dùng nâng cao)'
        AllowNoRp = '⚠️ Tôi hiểu: vẫn áp dụng kể cả khi không tạo được điểm khôi phục mới (không khuyến khích)'
        Preview = '👀 Xem trước thay đổi (chạy thử)'
        CreateRp = '⏪ Tạo điểm khôi phục'
        Apply = '⚡ Áp dụng đã chọn'
        Undo = '↩️ Hoàn tác từ bản sao lưu...'
        SystemRestore = '🕘 Mở Khôi phục Hệ thống'
        Maintenance = '🛠️ Bảo trì (DISM + SFC)...'
        Export = '💾 Xuất lựa chọn'
        Import = '📂 Nhập lựa chọn'
        Benchmark = '📊 Đo hiệu năng'
        Audit = '🔍 Kiểm tra hệ thống'
        Ram = '🧠 Phân tích RAM'
        Ping = '📶 Kiểm tra ping'
        SmartScan = '🧠 Quét thông minh'
        Cache = '🧹 Báo cáo bộ nhớ đệm'
        CacheCleanup = '🧹 Dọn bộ nhớ đệm'
        Health = '❤️ Điểm sức khỏe'
        Focus = '🎯 Phiên Tập trung'
        FocusStop = '⏹️ Dừng phiên Tập trung'
        Storage = '💾 Sức khỏe ổ đĩa'
        Startup = '🚀 Quản lý khởi động'
        Dns = '🌐 Chọn DNS'
        RestorePoints = '⏪ Điểm khôi phục'
        Update = '🔄 Kiểm tra cập nhật'
        ConsoleHeader = '🖥️ Bảng điều khiển — ứng dụng đang làm gì'
        SelectedCount = 'Đã chọn {0} tweak'
        AdminWarning = 'Chưa chạy bằng quyền quản trị: Xem trước được, nhưng áp dụng tweak cần quyền quản trị (dùng Launch-Auto-Optimize.bat).'
        Applied = '✅ Đã áp dụng'
        Partial = '◐ Một phần'
        Restart = '🔄 nên khởi động lại'
        NotReversible = '⚠️ không tự hoàn tác được'
        NoMatch = 'Không có tweak nào khớp tìm kiếm / lọc rủi ro.'
        DangerousWarn = '☠️ Chỉ dành cho người dùng nâng cao. Các tweak này có thể làm hỏng tính năng, trì hoãn cập nhật bảo mật hoặc gây mất ổn định Windows. Chúng không bao giờ nằm trong hồ sơ, bị khóa cho tới khi bạn tick xác nhận mở khóa bên dưới, và luôn yêu cầu điểm khôi phục hệ thống đã xác minh.'
        DangerousHeader = '⚠️ Nguy hiểm (Nâng cao)  ·  {0}  ·  cuối danh sách Tinh chỉnh'
        Docs = '📄 Tài liệu'
        RiskBadge = '{0} Rủi ro {1}'
        ConflictWith = '⚔ Xung đột với: {0}.'
        ConflictLog = '⚔ Xung đột: ''{0}'' xung đột với ''{1}'' đã chọn — hãy chọn một phía; áp dụng cùng nhau sẽ bị từ chối.'
        ProfileSelected = '🎛️ Đã chọn hồ sơ ''{0}'': {1} tweak. Hãy xem lại danh sách trước khi áp dụng.'
        SectionOpened = '🧭 Đã mở mục: {0}'
        FilterLog = '🏷️ Bộ lọc: {0}'
        DashboardLog = '🏠 Tổng quan: có {0} tweak. Dùng 🔍 Kiểm tra hệ thống hoặc 🧠 Quét thông minh trong Tiện ích để xem đề xuất.'
        UtilitiesLog = '🛠️ Tiện ích: Kiểm tra hệ thống, Phân tích RAM, Kiểm tra ping, Quét thông minh, Đo hiệu năng, Quản lý khởi động, Xuất/Nhập và Bảo trì nằm ở hàng công cụ bên dưới.'
        SettingsLog = '🎛️ Cài đặt: dùng nút 🌐 ngôn ngữ và 🌙/☀️ giao diện ở góc trên bên phải. Tác giả: minh3197.'
        ToolFallback = 'Hãy dùng nút {0} ở hàng công cụ bên dưới.'
        DisclaimerTitle = '⚠️ Miễn trừ trách nhiệm — tự chịu rủi ro'
        DisclaimerText = '⚠️ MIỄN TRỪ TRÁCH NHIỆM

Tác giả KHÔNG chịu trách nhiệm về bất kỳ hư hỏng, mất dữ liệu, lỗi tính năng hay sự mất ổn định hệ thống nào do việc áp dụng các tweak bằng ứng dụng này gây ra. Bạn tự chịu hoàn toàn rủi ro khi sử dụng.

☠️ Các tweak Nguy hiểm (Nâng cao) nằm ở cuối danh sách Tinh chỉnh, bị khóa cho tới khi bạn xác nhận rủi ro, không bao giờ nằm trong hồ sơ nào, và luôn yêu cầu điểm khôi phục hệ thống đã xác minh.

Tiếp tục?'
        DangerousOpened = '☠️ Đã mở bộ lọc Nguy hiểm (mục nằm ở cuối danh sách Tinh chỉnh). Tác giả không chịu trách nhiệm về hư hỏng do các tweak này gây ra — bạn tự chịu rủi ro.'
        DangerousDeclined = '☠️ Chưa mở bộ lọc Nguy hiểm (đã từ chối miễn trừ trách nhiệm).'
        RecommendedCancelled = '✨ Đã hủy Áp dụng đề xuất (đã từ chối miễn trừ trách nhiệm).'
        RecommendedSelected = '✨ Đã chọn tweak đề xuất (hồ sơ Cân bằng). Hãy xem lại, Xem trước, rồi Áp dụng.'
        ReadyLog = '⚡ Auto Optimize 2.1.0.1 đã sẵn sàng — đã tải {0} tweak. Hồ sơ mặc định: 🛡️ An toàn. Dùng 👀 Xem trước để biết chính xác điều gì sẽ thay đổi.'
        TipLog = '🔎 Mẹo: Kiểm tra trạng thái đánh dấu tweak đã áp dụng (✓ / ◐). Dùng 🌐 EN cho giao diện hoàn toàn bằng tiếng Anh.'
        RestoreFirstLog = '⏪ Khi áp dụng luôn tạo và xác minh điểm khôi phục hệ thống cùng tệp kê khai sao lưu trước.'
        DangerousLockedLog = '☠️ Các tweak Nguy hiểm đang bị khóa. Chỉ tick xác nhận mở khóa khi bạn hiểu rõ rủi ro.'
        LanguageLog = '🌐 Ngôn ngữ giao diện: Tiếng Việt.'
        UnlockCancelled = '☠️ Đã hủy mở khóa Nguy hiểm (đã từ chối miễn trừ trách nhiệm).'
        Unlocked = '☠️ Đã mở khóa tweak Nguy hiểm. Chúng luôn yêu cầu điểm khôi phục đã xác minh.'
        LockedAgain = '🔒 Đã khóa lại tweak Nguy hiểm; mọi lựa chọn Nguy hiểm đã bị xóa.'
        RunningProgress = '⚙️ Đang chạy {0} / {1} — {2}'
        UnsupportedBuild = 'Bản dựng Windows này ({0}) không được hỗ trợ. Auto Optimize 2.1.0.1 hỗ trợ Windows 10 và 11.'
        SystemInfo = '{0} (bản dựng {1})  |  {2}  |  RAM trống {3} / {4} GB  |  {5} trống {6} / {7} GB  |  {8}'
        PreviewNone = 'Chưa chọn gì để xem trước.'
        PreviewFinished = 'Xem trước xong. Không có thay đổi nào được thực hiện.'
        PreviewFailed = 'Xem trước thất bại: {0}'
        RestorePointFailed = 'Tạo điểm khôi phục thất bại: {0}'
        ApplyCancelledDisclaimer = '⚡ Đã hủy Áp dụng (đã từ chối miễn trừ trách nhiệm).'
        ApplyNone = 'Chưa chọn gì để áp dụng.'
        ApplyConfirmTitle = 'Áp dụng tweak?'
        ApplyConfirmBody = 'Áp dụng {0} tweak?

Điểm khôi phục hệ thống sẽ được tạo và xác minh trước, các giá trị trước đây sẽ được sao lưu để bạn có thể hoàn tác từ ứng dụng này.
'
        ApplyDangerousList = '
☠️ NGUY HIỂM: đã chọn {0} tweak rủi ro cao:
  - {1}
Chúng có thể làm hỏng tính năng hoặc gây mất ổn định Windows. Bắt buộc có điểm khôi phục đã xác minh; tùy chọn bỏ qua điểm khôi phục sẽ bị bỏ qua.
'
        ApplyMedium = '
🟡 {0} tweak đã chọn có rủi ro trung bình — hãy kiểm tra mô tả của chúng.
'
        ApplyIrreversible = '
Không tự hoàn tác được: {0}. Ứng dụng đã gỡ có thể cài lại từ Microsoft Store.
'
        ConflictDialog = 'Đã chọn các tweak xung đột cùng nhau:
{0}

Hãy chọn một phía trong mỗi cặp, rồi áp dụng lại.'
        ApplyCancelled = 'Người dùng đã hủy áp dụng.'
        ApplyDone = 'Thành công: {0}. Thất bại: {1}.'
        ApplyBackup = '
Bản sao lưu: {0}'
        ApplyRestart = '
Nên khởi động lại để một số tweak có hiệu lực.'
        ApplyStopped = 'Đã dừng áp dụng: {0}'
        UndoNone = 'Chưa tìm thấy bản sao lưu nào. Bản sao lưu được tạo tự động trước khi áp dụng tweak.'
        UndoPickerTitle = 'Hoàn tác từ bản sao lưu'
        UndoPickerLabel = 'Chọn bản sao lưu để hoàn tác. Các giá trị trước đây trong tệp kê khai sẽ được khôi phục.'
        UndoThis = 'Hoàn tác bản sao lưu này'
        Cancel = 'Hủy'
        UndoCancelled = 'Đã hủy hoàn tác.'
        UndoConfirmTitle = 'Hoàn tác từ bản sao lưu?'
        UndoConfirmBody = 'Hoàn tác thay đổi từ bản sao lưu ''{0}''?'
        UndoFinished = 'Hoàn tác xong. Mục đã khôi phục: {0}. Thất bại: {1}. Ghi chú thủ công: {2} (xem nhật ký). Có thể cần khởi động lại.'
        UndoFailed = 'Hoàn tác thất bại: {0}'
        SystemRestoreFailed = 'Không mở được Khôi phục Hệ thống: {0}'
        MaintenanceTitle = 'Bảo trì'
        MaintenanceBody = 'Chạy DISM RestoreHealth rồi SFC /scannow?

Việc này sửa kho thành phần và tệp hệ thống của Windows. Có thể mất 10-30 phút và DISM cần kết nối internet. Kết quả hiện trong cửa sổ dòng lệnh.'
        MaintenanceStarted = 'Đã bắt đầu bảo trì trong cửa sổ dòng lệnh riêng.'
        MaintenanceFailed = 'Không bắt đầu được bảo trì: {0}'
        MaintenanceFinished = 'Đã xong. Nhấn Enter để đóng.'
        ConflictShort = '⚔ Xung đột: ''{0}'' với ''{1}'' — hãy chọn một phía.'
        RefreshChecking = '🔎 Đang kiểm tra tweak nào đã được áp dụng (chỉ đọc giá trị hiện tại)...'
        RefreshDone = '✓ Kiểm tra trạng thái xong: {0} đã áp dụng, {1} áp dụng một phần, tổng {2}.'
        RefreshFailed = 'Kiểm tra trạng thái thất bại: {0}'
        ExportNone = 'Chưa chọn gì để xuất.'
        SelectionFilter = 'Lựa chọn JSON (*.json)|*.json'
        Exported = '💾 Đã xuất {0} tweak tới {1}.'
        ExportFailed = 'Xuất thất bại: {0}'
        ImportDangerousLocked = '🔒 {0} tweak Nguy hiểm trong tệp vẫn bị khóa và chưa được chọn. Hãy mở khóa Nguy hiểm trước, rồi nhập lại.'
        ImportUnknown = 'Đã bỏ qua mã tweak không xác định: {0}'
        Imported = '📂 Đã nhập lựa chọn từ {0}.'
        ImportFailed = 'Nhập thất bại: {0}'
        AuditRunning = '🔍 Đang kiểm tra hệ thống chỉ đọc (màn hình, nhánh GPU, RAM, ổ đĩa, điểm khôi phục)...'
        AuditFinished = '🔍 Kiểm tra xong. Không có gì bị thay đổi.'
        AuditFailed = 'Kiểm tra hệ thống thất bại: {0}'
        RamHeader = '🧠 Các tiến trình dùng RAM nhiều nhất hiện tại (chỉ đọc):'
        RamTip = '🧠 Mẹo: trình duyệt, Teams, Discord và trình khởi chạy game thường dùng RAM nhiều nhất. Hãy đóng những gì không cần trước khi chơi game.'
        RamFailed = 'Phân tích RAM thất bại: {0}'
        PingRunning = '📶 Kiểm tra ping: cổng mạng, Cloudflare (1.1.1.1), Google (8.8.8.8)...'
        PingNoReply = '📶 {0}: không phản hồi (mất {1}/4)'
        PingResult = '📶 {0}: trung bình {1} ms, độ rung {2} ms, mất {3}/4'
        PingTip = '📶 Ping và độ rung càng thấp càng tốt. Độ rung cao thường do nhiễu Wi-Fi; hãy thử 5 GHz hoặc dây mạng.'
        PingFailed = 'Kiểm tra ping thất bại: {0}'
        SmartRunning = '🧠 Đang Quét thông minh (chỉ đọc, chỉ đề xuất)...'
        SmartSuggested = '💡 Tweak đề xuất cho máy này: {0}'
        SmartFinished = '🧠 Quét thông minh xong. Hồ sơ chỉ được chọn để xem lại — hãy Xem trước trước khi Áp dụng.'
        SmartFailed = 'Quét thông minh thất bại: {0}'
        CacheRunning = '🧹 Đang báo cáo bộ nhớ đệm (chỉ kiểm tra dung lượng, không xóa gì)...'
        CacheNotPresent = '{0}: không có hoặc không đọc được'
        CacheTotal = '🧹 Tổng bộ nhớ đệm đo được: {0} MB. Hãy dùng Dọn bộ nhớ đệm cho phần của người dùng, hoặc Storage Sense / Disk Cleanup cho phần còn lại; bộ nhớ đệm shader sẽ tạo lại và có thể gây giật lần chạy đầu.'
        CacheFailed = 'Báo cáo bộ nhớ đệm thất bại: {0}'
        CacheCleanupRunning = '🧹 Đang xem trước dọn bộ nhớ đệm (chỉ kiểm tra dung lượng, chưa xóa gì)...'
        CacheCleanupPreviewLine = '{0}: {1} tệp, {2} MB'
        CacheCleanupTotal = '🧹 Tổng xem trước dọn bộ nhớ đệm: {0} tệp, {1} MB. Chỉ gồm tệp tạm/kết xuất sự cố của người dùng cũ hơn 7 ngày, bộ nhớ đệm shader DirectX và tệp bộ nhớ đệm hình thu nhỏ/biểu tượng; bộ nhớ đệm hệ thống không bao giờ bị xóa ở đây.'
        CacheCleanupNone = '🧹 Dọn bộ nhớ đệm: không có gì đủ điều kiện để xóa.'
        CacheCleanupCancelled = '🧹 Đã hủy dọn bộ nhớ đệm; không có gì bị xóa.'
        CacheCleanupConfirmTitle = 'Xóa các tệp bộ nhớ đệm này?'
        CacheCleanupConfirmBody = 'Xóa {0} tệp bộ nhớ đệm ({1} MB)?\n\nChỉ các bộ nhớ đệm của người dùng đã xem trước mới bị xóa. Tệp đang khóa sẽ bị bỏ qua. Bộ nhớ đệm shader và hình thu nhỏ sẽ tự tạo lại và có thể gây giật lần chạy đầu.'
        CacheCleanupFailed = 'Dọn bộ nhớ đệm thất bại: {0}'
        HealthRunning = '❤️ Đang tính điểm sức khỏe (chỉ số tham khảo chỉ đọc, không phải đo hiệu năng)...'
        HealthFinished = '❤️ Tính điểm sức khỏe xong. Không có gì bị thay đổi.'
        HealthFailed = 'Tính điểm sức khỏe thất bại: {0}'
        FocusStopping = '🎯 Đang dừng phiên Tập trung và khôi phục đúng cài đặt trước đây...'
        FocusCancelled = '🎯 Đã hủy phiên Tập trung (đã từ chối miễn trừ trách nhiệm).'
        FocusStarting = '🎯 Đang bắt đầu phiên Tập trung: tạo điểm khôi phục đã xác minh trước, rồi làm yên thông báo/Widgets/bảng Game Bar...'
        FocusFailed = 'Phiên Tập trung thất bại: {0}'
        FocusActiveEarlier = '🎯 Một phiên Tập trung từ trước vẫn đang hoạt động. Dùng nút Phiên Tập trung để dừng và khôi phục.'
        StorageRunning = '💾 Đang kiểm tra sức khỏe ổ đĩa (chỉ đọc)...'
        StorageFinished = '💾 Kiểm tra sức khỏe ổ đĩa xong. Không có gì bị thay đổi.'
        StorageFailed = 'Kiểm tra sức khỏe ổ đĩa thất bại: {0}'
        BenchmarkSaved = '📊 Đã lưu đo hiệu năng: {0}'
        BenchmarkLine = 'RAM trống {0}/{1} GB · tiến trình {2} · dịch vụ đang chạy {3} · ổ đĩa trống {4} GB · thời gian hoạt động {5} giờ · tải CPU {6}%'
        BenchmarkDelta = 'Chênh lệch so với ảnh chụp trước: RAM trống {0:+0.00;-0.00} GB · tiến trình {1:+0;-0} · dịch vụ {2:+0;-0} · ổ đĩa trống {3:+0.00;-0.00} GB'
        BenchmarkFirst = 'Đã lưu ảnh chụp đo hiệu năng đầu tiên. Hãy chạy lại sau khi tinh chỉnh/khởi động lại để so sánh.'
        BenchmarkFailed = 'Đo hiệu năng thất bại: {0}'
        StartupNone = 'Không tìm thấy ứng dụng khởi động trong khóa Run.'
        StartupTitle = '🚀 Quản lý khởi động'
        StartupLabel = 'Đã tick = khởi động cùng Windows. Bật/tắt chỉ đổi cờ StartupApproved; mục gốc không bao giờ bị xóa. Điểm khôi phục được tạo trước khi thay đổi.'
        StartupApply = 'Áp dụng thay đổi khởi động'
        StartupNoChanges = 'Quản lý khởi động: không có thay đổi.'
        StartupConfirmTitle = 'Quản lý khởi động'
        StartupConfirmBody = 'Thay đổi {0} ứng dụng khởi động? Điểm khôi phục sẽ được tạo trước.'
        StartupStopped = 'Đã dừng thay đổi khởi động: {0}'
        StartupEnabled = 'đã bật'
        StartupDisabled = 'đã tắt'
        StartupChanged = '🚀 Khởi động ''{0}'' ({1}) -> {2}.'
        StartupChangeFailed = 'Khởi động ''{0}'' thất bại: {1}'
        StartupFailed = 'Quản lý khởi động thất bại: {0}'
        ScopeCurrentUser = 'Người dùng hiện tại'
        ScopeLocalMachine = 'Mọi người dùng'
        ScopeLocalMachine32 = 'Mọi người dùng (32-bit)'
        DnsTesting = '🌐 Đang kiểm tra độ trễ máy chủ DNS (ping ICMP)...'
        DnsNoReply = 'không phản hồi'
        DnsTitle = '🌐 Chọn DNS'
        DnsLabel = 'Chọn máy chủ DNS cho bộ điều hợp đang hoạt động. Cần quyền quản trị. Cấu hình DNS trước đây được sao lưu vào tệp kê khai trước; Tự động khôi phục DNS DHCP.'
        DnsAutomatic = 'Tự động (DHCP)'
        DnsApply = 'Áp dụng DNS'
        DnsCancelled = 'Đã hủy chọn DNS.'
        DnsReset = '🌐 Đã đặt lại DNS thành Tự động (DHCP) trên các bộ điều hợp đang hoạt động.'
        DnsSet = '🌐 Đã đặt DNS thành {0}. Đã sao lưu cấu hình trước đây: {1}'
        DnsFailed = 'Chọn DNS thất bại: {0}'
        RestoreManagerTitle = '⏪ Quản lý điểm khôi phục'
        RestoreManagerLabel = 'Các điểm khôi phục hệ thống hiện có, mới nhất trước. Tạo điểm mới cần quyền quản trị; Windows thường cho phép một điểm mới mỗi 24 giờ.'
        RestoreNone = '(không tìm thấy điểm khôi phục)'
        RestoreCreateNew = 'Tạo mới'
        RestoreOpen = 'Mở Khôi phục Hệ thống'
        Close = 'Đóng'
        UpdateChecking = '🔄 Đang kiểm tra bản phát hành GitHub để cập nhật (chỉ thông báo, không cài gì)...'
        UpdateReleasePage = 'Trang bản phát hành: {0}'
        UpdateFailed = 'Kiểm tra cập nhật thất bại: {0}'
        PreviewOnly = 'Chế độ chỉ xem trước: Áp dụng bị tắt trong phiên này.'
    }
}
function Get-String([string]$Key) { $script:Strings[$script:Language][$Key] }
function Get-TweakDisplayName {
    param([Parameter(Mandatory)]$Tweak)
    if ($script:Language -eq 'VI' -and $null -ne $Tweak.PSObject.Properties['nameVi'] -and $Tweak.nameVi) {
        return [string]$Tweak.nameVi
    }
    return [string]$Tweak.name
}
function Get-TweakDisplayDescription {
    param([Parameter(Mandatory)]$Tweak)
    if ($script:Language -eq 'VI' -and $null -ne $Tweak.PSObject.Properties['descriptionVi'] -and $Tweak.descriptionVi) {
        return [string]$Tweak.descriptionVi
    }
    return [string]$Tweak.description
}
function Get-CategoryDisplayName {
    param([Parameter(Mandatory)][string]$Category)
    if ($script:Language -ne 'VI') { return $Category }
    switch ($Category) {
        'Gaming' { 'Chơi game' } 'Power' { 'Nguồn điện' } 'Visual' { 'Giao diện' }
        'Explorer' { 'File Explorer' } 'Input' { 'Chuột và bàn phím' }
        'System' { 'Hệ thống' } 'Privacy' { 'Quyền riêng tư' }
        'Shell' { 'Giao diện Windows' } 'Background' { 'Chạy nền' }
        'Startup' { 'Khởi động' } 'Network' { 'Mạng' } 'Disk' { 'Ổ đĩa' }
        'Services' { 'Dịch vụ' } 'Scheduled tasks' { 'Tác vụ hẹn giờ' }
        'App removal' { 'Gỡ ứng dụng' }
        '⚠️ Dangerous (Advanced)' { '⚠️ Nguy hiểm (Nâng cao)' }
        default { $Category }
    }
}
function Get-RiskDisplayName {
    param([Parameter(Mandatory)][string]$Risk)
    if ($script:Language -ne 'VI') { return $Risk }
    switch ($Risk) { 'Low' { 'Thấp' } 'Medium' { 'Trung bình' } 'High' { 'Cao' } default { $Risk } }
}
function Get-ProfileDisplayName {
    param([Parameter(Mandatory)][string]$Profile)
    if ($script:Language -ne 'VI') { return $Profile }
    switch ($Profile) {
        'Safe' { 'An toàn' } 'Balanced' { 'Cân bằng' }
        'Gaming' { 'Chơi game' } 'Lightweight' { 'Nhẹ' } default { $Profile }
    }
}
function Update-SystemInfoText {
    (Get-Control 'SystemInfoText').Text = (Get-String 'SystemInfo') -f `
        $info.OSName, $info.Build, $info.CPU, $info.RAMFreeGB, $info.RAMTotalGB, `
        $info.SystemDrive, $info.DiskFreeGB, $info.DiskTotalGB, $info.ComputerName
}
$script:TweakStates = @{}

(Get-Control 'CopyrightText').Text =
    "© $((Get-Date).Year) minh3197 — Auto Optimize 2.1.0.1"

function Set-AOTheme {
    param([bool]$Light)
    $script:LightTheme = $Light
    if ($Light) {
        $palette = @{ BgBrush='#F5F0FF'; SurfaceBrush='#B8FFFFFF'; FgBrush='#241433'
                      MutedBrush='#6D5A85'; BorderBrush='#99C4B5FD'; AccentBrush='#7C3AED'
                      GlassBrush='#99FFFFFF'; ConsoleBrush='#CC1E1430'; SidebarBrush='#E62A1545' }
    } else {
        $palette = @{ BgBrush='#17111F'; SurfaceBrush='#B3241A33'; FgBrush='#F3EEFF'
                      MutedBrush='#B8A6D9'; BorderBrush='#663D2A5C'; AccentBrush='#A855F7'
                      GlassBrush='#8C2E1F47'; ConsoleBrush='#B3120C1C'; SidebarBrush='#D92A1545' }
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
    # Section transition: fade + gentle slide-up with easing.
    param([Parameter(Mandatory)]$Element, [double]$Milliseconds = 260)
    try {
        if (-not ($Element.RenderTransform -is [System.Windows.Media.TranslateTransform])) {
            $Element.RenderTransform = New-Object System.Windows.Media.TranslateTransform
        }
        $ease = New-Object System.Windows.Media.Animation.CubicEase
        $ease.EasingMode = 'EaseOut'
        $fade = New-Object System.Windows.Media.Animation.DoubleAnimation
        $fade.From = 0.15; $fade.To = 1; $fade.EasingFunction = $ease
        $fade.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds($Milliseconds))
        $Element.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $fade)
        $slide = New-Object System.Windows.Media.Animation.DoubleAnimation
        $slide.From = 14; $slide.To = 0; $slide.EasingFunction = $ease
        $slide.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds($Milliseconds))
        $Element.RenderTransform.BeginAnimation(
            [System.Windows.Media.TranslateTransform]::YProperty, $slide)
    } catch { $Element.Opacity = 1 }
}
function Invoke-AOPop {
    # Small selection pop for nav items / filter pills.
    param([Parameter(Mandatory)]$Element)
    try {
        $group = $Element.RenderTransform -as [System.Windows.Media.TransformGroup]
        $scale = if ($group) { $group.Children[0] } else { $Element.RenderTransform }
        if ($scale -is [System.Windows.Media.ScaleTransform]) {
            foreach ($prop in @([System.Windows.Media.ScaleTransform]::ScaleXProperty,
                                [System.Windows.Media.ScaleTransform]::ScaleYProperty)) {
                $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
                $anim.From = 0.92; $anim.To = 1
                $anim.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(220))
                $ease = New-Object System.Windows.Media.Animation.BackEase
                $ease.EasingMode = 'EaseOut'; $ease.Amplitude = 0.35
                $anim.EasingFunction = $ease
                $scale.BeginAnimation($prop, $anim)
            }
        }
    } catch { }
}
function Set-AOProgressSmooth {
    param([double]$Percent)
    try {
        $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
        $anim.From = $progress.Value; $anim.To = $Percent
        $anim.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(250))
        $progress.BeginAnimation([System.Windows.Controls.Primitives.RangeBase]::ValueProperty, $anim)
        $glow = New-Object System.Windows.Media.Effects.DropShadowEffect
        $glow.BlurRadius = 14; $glow.ShadowDepth = 0; $glow.Opacity = 0.55
        $glow.Color = [System.Windows.Media.ColorConverter]::ConvertFromString('#A855F7')
        $progress.Effect = $glow
        $pulse = New-Object System.Windows.Media.Animation.DoubleAnimation
        $pulse.From = 0.35; $pulse.To = 0.75; $pulse.AutoReverse = $true
        $pulse.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(450))
        $glow.BeginAnimation([System.Windows.Media.Effects.DropShadowEffect]::OpacityProperty, $pulse)
    } catch { $progress.Value = $Percent }
}
$script:OnProgress = {
    param($current, $total, $name)
    Set-AOProgressSmooth -Percent $(if ($total -gt 0) { [math]::Round(100 * $current / $total) } else { 0 })
    $progressText.Text = (Get-String 'RunningProgress') -f $current, $total, $name
    Add-Log "⚙️ [$current/$total] $name"
}

Update-SystemInfoText
if (-not $info.IsAdmin) { (Get-Control 'AdminWarning').Visibility = 'Visible' }
if (-not $info.IsSupported) {
    [System.Windows.MessageBox]::Show(
        ((Get-String 'UnsupportedBuild') -f $info.Build),
        'Auto Optimize', 'OK', 'Error') | Out-Null
}

# ------------------------------------------------------------- tweak list UI
$script:CheckBoxes = @{}   # tweak id -> CheckBox (currently visible)
$script:CheckedState = @{} # tweak id -> bool (persists across search filtering)
$script:DangerousUnlocked = $false
$script:DangerousCategory = '⚠️ Dangerous (Advanced)'
$script:CategoryIcons = @{
    'Gaming' = '🎮'; 'Power' = '🔋'; 'Visual' = '🎨'; 'Explorer' = '📁'
    'Input' = '⌨️'; 'System' = '🧩'; 'Privacy' = '🔒'; 'Shell' = '🪟'
    'Background' = '🌙'; 'Startup' = '🚀'; 'Network' = '🌐'; 'Disk' = '💾'
    'Services' = '⚙️'; 'Scheduled tasks' = '🕒'; 'App removal' = '📦'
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

# Shared card hover handlers: lift + scale + soft shadow, no per-card
# storyboards at load time (697 cards stay cheap until hovered).
$script:CardMouseEnter = {
    param($sender, $eventArgs)
    try {
        $group = $sender.RenderTransform
        $ease = New-Object System.Windows.Media.Animation.CubicEase
        $ease.EasingMode = 'EaseOut'
        $dur = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(150))
        foreach ($pair in @(@($group.Children[0], [System.Windows.Media.ScaleTransform]::ScaleXProperty, 1.018),
                            @($group.Children[0], [System.Windows.Media.ScaleTransform]::ScaleYProperty, 1.018),
                            @($group.Children[1], [System.Windows.Media.TranslateTransform]::YProperty, -3.0))) {
            $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
            $anim.To = $pair[2]; $anim.Duration = $dur; $anim.EasingFunction = $ease
            $pair[0].BeginAnimation($pair[1], $anim)
        }
        $shadow = New-Object System.Windows.Media.Effects.DropShadowEffect
        $shadow.BlurRadius = 22; $shadow.ShadowDepth = 5; $shadow.Opacity = 0.32
        $shadow.Color = [System.Windows.Media.ColorConverter]::ConvertFromString('#7C3AED')
        $sender.Effect = $shadow
    } catch { }
}
$script:CardMouseLeave = {
    param($sender, $eventArgs)
    try {
        $group = $sender.RenderTransform
        $dur = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(150))
        foreach ($pair in @(@($group.Children[0], [System.Windows.Media.ScaleTransform]::ScaleXProperty, 1.0),
                            @($group.Children[0], [System.Windows.Media.ScaleTransform]::ScaleYProperty, 1.0),
                            @($group.Children[1], [System.Windows.Media.TranslateTransform]::YProperty, 0.0))) {
            $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
            $anim.To = $pair[2]; $anim.Duration = $dur
            $pair[0].BeginAnimation($pair[1], $anim)
        }
        $sender.Effect = $null
    } catch { }
}

function Build-TweakList {
    param([string]$Filter = '', [string]$RiskFilter = 'All')
    foreach ($id in $script:CheckBoxes.Keys) { $script:CheckedState[$id] = [bool]$script:CheckBoxes[$id].IsChecked }
    $checkedBefore = $script:CheckedState
    $tweakPanel.Children.Clear()
    $script:CheckBoxes = @{}

    # '|' in the filter means OR terms (used by the filter pills).
    $terms = @($Filter -split '\|' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $visible = @($catalog.tweaks | Where-Object {
        $tweak = $_
        ($RiskFilter -eq 'All' -or $tweak.risk -eq $RiskFilter) -and
        ($terms.Count -eq 0 -or @($terms | Where-Object {
            $tweak.name -like "*$_*" -or $tweak.category -like "*$_*" -or $tweak.description -like "*$_*" -or
            ($null -ne $tweak.PSObject.Properties['nameVi'] -and $tweak.nameVi -like "*$_*") -or
            ($null -ne $tweak.PSObject.Properties['descriptionVi'] -and $tweak.descriptionVi -like "*$_*") -or
            (Get-CategoryDisplayName $tweak.category) -like "*$_*"
        }).Count -gt 0)
    })
    $showing = Get-Control 'ShowingText'
    if ($showing) { $showing.Text = (Get-String 'Showing') -f $visible.Count, $catalog.tweaks.Count }
    # Dangerous is merged into the Tweaks list and ALWAYS renders as the
    # very last section at the bottom, whatever the filter/search/profile.
    $allGroups = @($visible | Group-Object category)
    $groups = @($allGroups | Where-Object { $_.Name -ne $script:DangerousCategory }) +
              @($allGroups | Where-Object { $_.Name -eq $script:DangerousCategory })
    $riskColors = @{ 'Low' = '#4ADE80'; 'Medium' = '#FBBF24'; 'High' = '#F87171' }
    foreach ($group in $groups) {
        $isDangerous = ($group.Name -eq $script:DangerousCategory)
        $icon = $script:CategoryIcons[$group.Name]
        if (-not $icon) { $icon = '•' }
        $header = New-Object System.Windows.Controls.TextBlock
        $header.Text = if ($isDangerous) { (Get-String 'DangerousHeader') -f $group.Count } else { "$icon $(Get-CategoryDisplayName $group.Name)  ·  $($group.Count)" }
        $header.FontSize = 16
        $header.FontWeight = 'SemiBold'
        $header.Margin = '2,14,0,10'
        if ($isDangerous) {
            $header.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#F87171')
        }
        $tweakPanel.Children.Add($header) | Out-Null
        if ($isDangerous) {
            $warn = New-Object System.Windows.Controls.TextBlock
            $warn.Text = Get-String 'DangerousWarn'
            $warn.TextWrapping = 'Wrap'
            $warn.Margin = '2,0,8,10'
            $warn.FontWeight = 'SemiBold'
            $warn.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString('#F87171')
            $tweakPanel.Children.Add($warn) | Out-Null
        }
        $wrap = New-Object System.Windows.Controls.WrapPanel
        foreach ($tweak in $group.Group) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Style = $window.Resources['ToggleSwitch']
            $cb.ToolTip = Get-TweakDisplayDescription $tweak
            $cb.Tag = $tweak.id
            $cb.VerticalAlignment = 'Top'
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
                            Add-Log ((Get-String 'ConflictLog') -f `
                                (Get-TweakDisplayName $checkedTweak), (Get-TweakDisplayName $other)) 'Warning'
                        }
                    }
                }
            })
            $cb.Add_Unchecked({ Update-SelectedCount })

            $card = New-Object System.Windows.Controls.Border
            $card.Width = 318
            $card.Margin = '0,0,12,12'
            $card.Padding = '18,16,18,16'
            $card.CornerRadius = '16'
            $card.Background = $window.Resources['SurfaceBrush']
            $card.BorderThickness = '1'
            $card.BorderBrush = if ($isDangerous) {
                [System.Windows.Media.BrushConverter]::new().ConvertFromString('#7F1D3A')
            } else { $window.Resources['BorderBrush'] }
            $card.ToolTip = Get-TweakDisplayDescription $tweak
            $card.RenderTransformOrigin = '0.5,0.5'
            $cardTransform = New-Object System.Windows.Media.TransformGroup
            $cardTransform.Children.Add((New-Object System.Windows.Media.ScaleTransform)) | Out-Null
            $cardTransform.Children.Add((New-Object System.Windows.Media.TranslateTransform)) | Out-Null
            $card.RenderTransform = $cardTransform
            $card.Add_MouseEnter($script:CardMouseEnter)
            $card.Add_MouseLeave($script:CardMouseLeave)

            $grid = New-Object System.Windows.Controls.Grid
            $colText = New-Object System.Windows.Controls.ColumnDefinition
            $colText.Width = [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
            $colToggle = New-Object System.Windows.Controls.ColumnDefinition
            $colToggle.Width = [System.Windows.GridLength]::Auto
            $grid.ColumnDefinitions.Add($colText) | Out-Null
            $grid.ColumnDefinitions.Add($colToggle) | Out-Null
            foreach ($h in @('Auto','*','Auto')) {
                $row = New-Object System.Windows.Controls.RowDefinition
                $row.Height = if ($h -eq '*') {
                    [System.Windows.GridLength]::new(1, [System.Windows.GridUnitType]::Star)
                } else { [System.Windows.GridLength]::Auto }
                $grid.RowDefinitions.Add($row) | Out-Null
            }

            $title = New-Object System.Windows.Controls.TextBlock
            $title.Text = Get-TweakDisplayName $tweak
            $title.FontWeight = 'SemiBold'
            $title.FontSize = 14
            $title.TextWrapping = 'Wrap'
            $title.Margin = '0,0,10,6'
            [System.Windows.Controls.Grid]::SetRow($title, 0)
            [System.Windows.Controls.Grid]::SetColumn($title, 0)
            $grid.Children.Add($title) | Out-Null

            [System.Windows.Controls.Grid]::SetRow($cb, 0)
            [System.Windows.Controls.Grid]::SetColumn($cb, 1)
            $grid.Children.Add($cb) | Out-Null

            $desc = New-Object System.Windows.Controls.TextBlock
            $desc.Text = Get-TweakDisplayDescription $tweak
            if ($null -ne $tweak.PSObject.Properties['conflicts'] -and @($tweak.conflicts).Count -gt 0) {
                $conflictNames = foreach ($otherId in @($tweak.conflicts)) {
                    $other = $catalog.tweaks | Where-Object id -eq $otherId |
                        Select-Object -First 1
                    if ($other) { Get-TweakDisplayName $other }
                }
                $desc.Text += '  ' + ((Get-String 'ConflictWith') -f ($conflictNames -join '; '))
            }
            $desc.TextWrapping = 'Wrap'
            $desc.Foreground = $window.Resources['MutedBrush']
            $desc.FontSize = 12
            $desc.Margin = '0,0,0,10'
            [System.Windows.Controls.Grid]::SetRow($desc, 1)
            [System.Windows.Controls.Grid]::SetColumnSpan($desc, 2)
            $grid.Children.Add($desc) | Out-Null

            $badges = @((Get-String 'RiskBadge') -f $script:RiskIcons[$tweak.risk], (Get-RiskDisplayName $tweak.risk))
            if ($script:TweakStates.ContainsKey($tweak.id)) {
                if ($script:TweakStates[$tweak.id] -eq 'Applied') { $badges += Get-String 'Applied' }
                elseif ($script:TweakStates[$tweak.id] -eq 'PartiallyApplied') { $badges += Get-String 'Partial' }
            }
            if ($tweak.requiresReboot) { $badges += Get-String 'Restart' }
            if (-not $tweak.reversible) { $badges += Get-String 'NotReversible' }
            $badge = New-Object System.Windows.Controls.TextBlock
            $badge.Text = "$(Get-String 'Docs')  ·  $($badges -join '  ·  ')"
            $badge.FontSize = 11
            $badge.Foreground = [System.Windows.Media.BrushConverter]::new().ConvertFromString($riskColors[$tweak.risk])
            [System.Windows.Controls.Grid]::SetRow($badge, 2)
            [System.Windows.Controls.Grid]::SetColumnSpan($badge, 2)
            $grid.Children.Add($badge) | Out-Null

            $card.Child = $grid
            $wrap.Children.Add($card) | Out-Null
            $script:CheckBoxes[$tweak.id] = $cb
        }
        $tweakPanel.Children.Add($wrap) | Out-Null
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
    Add-Log ((Get-String 'ProfileSelected') -f (Get-ProfileDisplayName $Profile), $ids.Count)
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
    Set-AOEngineLanguage -Language $Language
    $controlKeys = @{
        LanguageButton='LanguageButton'
        NavDashboard='NavDashboard'; NavTweaks='NavTweaks'
        NavUtilities='NavUtilities'; NavCleaner='NavCleaner'
        NavRestorePoints='NavRestorePoints'; NavDns='NavDns'
        NavApps='NavApps'; NavSettings='NavSettings'
        ProfileSafe='ProfileSafe'; ProfileBalanced='ProfileBalanced'
        ProfileGaming='ProfileGaming'; ProfileLightweight='ProfileLightweight'
        SelectNone='SelectNone'; RefreshStateButton='RefreshState'
        PillAll='PillAll'; PillGeneral='PillGeneral'
        PillAppearance='PillAppearance'; PillPerformance='PillPerformance'
        PillPrivacy='PillPrivacy'; PillGaming='PillGaming'
        PillNetwork='PillNetwork'; PillGpu='PillGpu'; PillDangerous='PillDangerous'
        RecommendedButton='Recommended'; UnlockDangerous='Unlock'
        AllowNoRestorePoint='AllowNoRp'; PreviewButton='Preview'
        RestorePointButton='CreateRp'; ApplyButton='Apply'; UndoButton='Undo'
        SystemRestoreButton='SystemRestore'; MaintenanceButton='Maintenance'
        ExportButton='Export'; ImportButton='Import'; BenchmarkButton='Benchmark'
        AuditButton='Audit'; RamButton='Ram'; PingButton='Ping'
        SmartScanButton='SmartScan'; CacheButton='Cache'; CacheCleanupButton='CacheCleanup'; StorageButton='Storage'; HealthButton='Health'
        StartupButton='Startup'; DnsButton='Dns'
        RestorePointsButton='RestorePoints'; UpdateButton='Update'
    }
    foreach ($name in $controlKeys.Keys) {
        (Get-Control $name).Content = Get-String $controlKeys[$name]
    }
    (Get-Control 'SidebarByline').Text = Get-String 'SidebarByline'
    (Get-Control 'PageTitle').Text = Get-String 'PageTitle'
    (Get-Control 'HeaderSubtitle').Text = Get-String 'HeaderSubtitle'
    (Get-Control 'ProfileLabel').Text = Get-String 'Profile'
    (Get-Control 'SearchLabel').Text = Get-String 'Search'
    (Get-Control 'ConsoleHeader').Text = Get-String 'ConsoleHeader'
    (Get-Control 'AdminWarning').Text = Get-String 'AdminWarning'
    (Get-Control 'LanguageButton').ToolTip = Get-String 'LanguageTip'
    (Get-Control 'ThemeButton').ToolTip = Get-String 'ThemeTip'
    $searchBox.ToolTip = Get-String 'SearchTip'
    (Get-Control 'RiskFilter').ToolTip = Get-String 'RiskTip'
    (Get-Control 'RefreshStateButton').ToolTip = Get-String 'RefreshTip'
    $focusActive = $false
    try { $focusActive = [bool](Get-AOFocusSessionState).Active } catch { }
    (Get-Control 'FocusButton').Content = if ($focusActive) {
        Get-String 'FocusStop'
    } else { Get-String 'Focus' }
    $combo = Get-Control 'RiskFilter'
    $index = $combo.SelectedIndex
    $combo.Items.Clear()
    foreach ($item in @((Get-String 'RiskAll'), (Get-String 'RiskLow'),
            (Get-String 'RiskMedium'), (Get-String 'RiskHigh'))) {
        $combo.Items.Add($item) | Out-Null
    }
    $combo.SelectedIndex = if ($index -ge 0) { $index } else { 0 }
    Update-SystemInfoText
    Set-AOTheme -Light $script:LightTheme
    Build-TweakList -Filter $searchBox.Text.Trim() -RiskFilter (Get-RiskFilterValue)
}

Build-TweakList
Set-Profile 'Safe'   # Safe is the default; nothing riskier is pre-selected.
Set-AOLanguage -Language 'EN'
Add-Log ((Get-String 'ReadyLog') -f $catalog.tweaks.Count)
Add-Log (Get-String 'TipLog')
Add-Log (Get-String 'RestoreFirstLog')
Add-Log (Get-String 'DangerousLockedLog') 'Warning'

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
    Add-Log (Get-String 'LanguageLog')
})
(Get-Control 'UnlockDangerous').Add_Checked({
    if (-not (Show-AODangerousDisclaimer)) {
        (Get-Control 'UnlockDangerous').IsChecked = $false
        Add-Log (Get-String 'UnlockCancelled') 'Warning'
        return
    }
    $script:DangerousUnlocked = $true
    Add-Log (Get-String 'Unlocked') 'Warning'
    Sync-DangerousLock
})
(Get-Control 'UnlockDangerous').Add_Unchecked({
    $script:DangerousUnlocked = $false
    Add-Log (Get-String 'LockedAgain') 'Warning'
    Sync-DangerousLock
})

function Set-Busy {
    param([bool]$Busy)
    foreach ($name in 'PreviewButton','RestorePointButton','ApplyButton','UndoButton',
                      'SystemRestoreButton','MaintenanceButton','ProfileSafe','ProfileBalanced',
                      'ProfileGaming','ProfileLightweight','SelectNone','UnlockDangerous',
                      'ExportButton','ImportButton','BenchmarkButton','AuditButton',
                      'RamButton','PingButton','SmartScanButton','CacheButton',
                      'FocusButton','StorageButton','HealthButton','CacheCleanupButton','StartupButton',
                      'DnsButton','RestorePointsButton','UpdateButton','RefreshStateButton',
                      'LanguageButton','ThemeButton','RiskFilter') {
        (Get-Control $name).IsEnabled = -not $Busy
    }
    $window.Cursor = if ($Busy) { [System.Windows.Input.Cursors]::Wait } else { $null }
}

(Get-Control 'PreviewButton').Add_Click({
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { Add-Log (Get-String 'PreviewNone') 'Warning'; return }
    Show-ConflictWarning -Conflicts (Get-SelectedConflicts)
    Set-Busy $true
    try {
        $progress.Value = 0
        Invoke-AOTweaks -TweakIds $ids -WhatIf -Catalog $catalog -OnLog $script:OnLog | Out-Null
        Add-Log (Get-String 'PreviewFinished') 'Success'
    } catch { Add-Log ((Get-String 'PreviewFailed') -f $_.Exception.Message) 'Error' }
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
    } catch { Add-Log ((Get-String 'RestorePointFailed') -f $_.Exception.Message) 'Error' }
    finally { Set-Busy $false }
})

(Get-Control 'ApplyButton').Add_Click({
    if (-not (Show-AODisclaimer)) {
        Add-Log (Get-String 'ApplyCancelledDisclaimer') 'Warning'
        return
    }
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { Add-Log (Get-String 'ApplyNone') 'Warning'; return }
    $dangerous = @($catalog.tweaks | Where-Object { $ids -contains $_.id -and $_.risk -eq 'High' })
    $risky = @($catalog.tweaks | Where-Object { $ids -contains $_.id -and $_.risk -eq 'Medium' })
    $irreversible = @($catalog.tweaks | Where-Object { $ids -contains $_.id -and -not $_.reversible })
    $msg = (Get-String 'ApplyConfirmBody') -f $ids.Count
    if ($dangerous.Count) {
        $msg += (Get-String 'ApplyDangerousList') -f $dangerous.Count,
            (($dangerous | ForEach-Object { Get-TweakDisplayName $_ }) -join "`r`n  - ")
    }
    if ($risky.Count) { $msg += (Get-String 'ApplyMedium') -f $risky.Count }
    if ($irreversible.Count) {
        $msg += (Get-String 'ApplyIrreversible') -f `
            (($irreversible | ForEach-Object { Get-TweakDisplayName $_ }) -join '; ')
    }
    $conflicts = Get-SelectedConflicts
    if ($conflicts.Count -gt 0) {
        Show-ConflictWarning -Conflicts $conflicts
        $pairs = ($conflicts | ForEach-Object {
            $first = $catalog.tweaks | Where-Object id -eq $_.FirstId | Select-Object -First 1
            $second = $catalog.tweaks | Where-Object id -eq $_.SecondId | Select-Object -First 1
            "'$(Get-TweakDisplayName $first)' / '$(Get-TweakDisplayName $second)'" }) -join "`r`n"
        [System.Windows.MessageBox]::Show(
            ((Get-String 'ConflictDialog') -f $pairs),
            'Auto Optimize', 'OK', 'Warning') | Out-Null
        return
    }
    $answer = [System.Windows.MessageBox]::Show($msg, (Get-String 'ApplyConfirmTitle'), 'YesNo', 'Question')
    if ($answer -ne 'Yes') { Add-Log (Get-String 'ApplyCancelled'); return }

    Set-Busy $true
    try {
        $progress.Value = 0
        $allowNoRp = [bool](Get-Control 'AllowNoRestorePoint').IsChecked
        if ($dangerous.Count -gt 0) { $allowNoRp = $false }  # engine enforces this too
        $summary = Invoke-AOTweaks -TweakIds $ids -Catalog $catalog -OnLog $script:OnLog `
            -OnProgress $script:OnProgress -AllowNoRestorePoint:$allowNoRp
        $done = (Get-String 'ApplyDone') -f $summary.Succeeded.Count, $summary.Failed.Count
        if ($summary.BackupDir) { $done += (Get-String 'ApplyBackup') -f $summary.BackupDir }
        if ($summary.NeedsReboot) { $done += Get-String 'ApplyRestart' }
        [System.Windows.MessageBox]::Show($done, 'Auto Optimize', 'OK', 'Information') | Out-Null
    } catch {
        Add-Log ((Get-String 'ApplyStopped') -f $_.Exception.Message) 'Error'
        [System.Windows.MessageBox]::Show($_.Exception.Message, 'Auto Optimize', 'OK', 'Error') | Out-Null
    } finally { Set-Busy $false; $progressText.Text = '' }
})

(Get-Control 'UndoButton').Add_Click({
    $backups = @(Get-AOBackups)
    if ($backups.Count -eq 0) {
        [System.Windows.MessageBox]::Show((Get-String 'UndoNone'),
            'Auto Optimize', 'OK', 'Information') | Out-Null
        return
    }
    # Simple picker: list backups in a dialog window.
    $picker = New-Object System.Windows.Window
    $picker.Title = Get-String 'UndoPickerTitle'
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
    $label.Text = Get-String 'UndoPickerLabel'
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
    $undoBtn.Content = Get-String 'UndoThis'; $undoBtn.Padding = '14,7'; $undoBtn.Margin = '0,0,8,0'
    $cancelBtn = New-Object System.Windows.Controls.Button
    $cancelBtn.Content = Get-String 'Cancel'; $cancelBtn.Padding = '14,7'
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

    if (-not $script:PickedBackup) { Add-Log (Get-String 'UndoCancelled'); return }
    $answer = [System.Windows.MessageBox]::Show(
        ((Get-String 'UndoConfirmBody') -f $script:PickedBackup.Name),
        (Get-String 'UndoConfirmTitle'), 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return }
    Set-Busy $true
    try {
        $progress.Value = 0
        $result = Restore-AOBackup -ManifestPath $script:PickedBackup.ManifestPath `
            -OnLog $script:OnLog -OnProgress $script:OnProgress
        [System.Windows.MessageBox]::Show(
            ((Get-String 'UndoFinished') -f $result.Restored, $result.Failed.Count, $result.Manual.Count),
            'Auto Optimize', 'OK', 'Information') | Out-Null
    } catch {
        Add-Log ((Get-String 'UndoFailed') -f $_.Exception.Message) 'Error'
        [System.Windows.MessageBox]::Show($_.Exception.Message, 'Auto Optimize', 'OK', 'Error') | Out-Null
    } finally { Set-Busy $false; $progressText.Text = '' }
})

(Get-Control 'SystemRestoreButton').Add_Click({
    try { Start-Process "$env:SystemRoot\System32\rstrui.exe" }
    catch { Add-Log ((Get-String 'SystemRestoreFailed') -f $_.Exception.Message) 'Error' }
})

(Get-Control 'MaintenanceButton').Add_Click({
    $answer = [System.Windows.MessageBox]::Show((Get-String 'MaintenanceBody'),
        (Get-String 'MaintenanceTitle'), 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return }
    try {
        $modulePath = Join-Path $script:SrcDir 'AutoOptimize.psm1'
        $finishedText = (Get-String 'MaintenanceFinished').Replace("'", "''")
        $cmd = "Import-Module '$modulePath' -Force; Set-AOEngineLanguage -Language $script:Language; Invoke-AOMaintenance -Tool Both; " +
               "Write-Host ''; Write-Host '$finishedText'; Read-Host"
        Start-Process powershell.exe -ArgumentList @(
            '-NoProfile','-ExecutionPolicy','Bypass','-Command',$cmd) -Verb RunAs
        Add-Log (Get-String 'MaintenanceStarted')
    } catch { Add-Log ((Get-String 'MaintenanceFailed') -f $_.Exception.Message) 'Error' }
})

# ------------------------------------------------------- 2.1.0.1 tool buttons

function Get-SelectedConflicts {
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { return @() }
    @(Get-AOTweakConflicts -TweakIds $ids -Catalog $catalog)
}

function Show-ConflictWarning {
    param([object[]]$Conflicts)
    foreach ($conflict in $Conflicts) {
        $first = $catalog.tweaks | Where-Object id -eq $conflict.FirstId | Select-Object -First 1
        $second = $catalog.tweaks | Where-Object id -eq $conflict.SecondId | Select-Object -First 1
        Add-Log ((Get-String 'ConflictShort') -f `
            (Get-TweakDisplayName $first), (Get-TweakDisplayName $second)) 'Warning'
    }
}

(Get-Control 'RefreshStateButton').Add_Click({
    Set-Busy $true
    try {
        Add-Log (Get-String 'RefreshChecking')
        $states = @(Get-AOTweakState -Catalog $catalog)
        $script:TweakStates = @{}
        foreach ($state in $states) { $script:TweakStates[$state.Id] = $state.State }
        Build-TweakList -Filter $searchBox.Text.Trim() -RiskFilter (Get-RiskFilterValue)
        $applied = @($states | Where-Object { $_.State -eq 'Applied' }).Count
        $partial = @($states | Where-Object { $_.State -eq 'PartiallyApplied' }).Count
        Add-Log ((Get-String 'RefreshDone') -f $applied, $partial, $states.Count) 'Success'
    } catch { Add-Log ((Get-String 'RefreshFailed') -f $_.Exception.Message) 'Error' }
    finally { Set-Busy $false }
})

(Get-Control 'ExportButton').Add_Click({
    $ids = Get-SelectedIds
    if ($ids.Count -eq 0) { Add-Log (Get-String 'ExportNone') 'Warning'; return }
    $dialog = New-Object Microsoft.Win32.SaveFileDialog
    $dialog.Filter = Get-String 'SelectionFilter'
    $dialog.FileName = 'auto-optimize-selection.json'
    if ($dialog.ShowDialog()) {
        try {
            Export-AOSelection -Path $dialog.FileName -TweakIds $ids | Out-Null
            Add-Log ((Get-String 'Exported') -f $ids.Count, $dialog.FileName) 'Success'
        } catch { Add-Log ((Get-String 'ExportFailed') -f $_.Exception.Message) 'Error' }
    }
})

(Get-Control 'ImportButton').Add_Click({
    $dialog = New-Object Microsoft.Win32.OpenFileDialog
    $dialog.Filter = Get-String 'SelectionFilter'
    if (-not $dialog.ShowDialog()) { return }
    try {
        $imported = Import-AOSelection -Path $dialog.FileName -Catalog $catalog
        foreach ($t in $catalog.tweaks) {
            $script:CheckedState[$t.id] = ($imported.TweakIds -contains $t.id)
        }
        if (-not $script:DangerousUnlocked -and $imported.DangerousIds.Count -gt 0) {
            foreach ($id in $imported.DangerousIds) { $script:CheckedState[$id] = $false }
            Add-Log ((Get-String 'ImportDangerousLocked') -f $imported.DangerousIds.Count) 'Warning'
        }
        if ($imported.UnknownIds.Count -gt 0) {
            Add-Log ((Get-String 'ImportUnknown') -f ($imported.UnknownIds -join ', ')) 'Warning'
        }
        Build-TweakList -Filter $searchBox.Text.Trim() -RiskFilter (Get-RiskFilterValue)
        Show-ConflictWarning -Conflicts (Get-SelectedConflicts)
        Add-Log ((Get-String 'Imported') -f $dialog.FileName) 'Success'
    } catch { Add-Log ((Get-String 'ImportFailed') -f $_.Exception.Message) 'Error' }
})

(Get-Control 'AuditButton').Add_Click({
    Add-Log (Get-String 'AuditRunning')
    try {
        foreach ($line in @(Get-AOSystemAudit)) { Add-Log $line }
        Add-Log (Get-String 'AuditFinished') 'Success'
    } catch { Add-Log ((Get-String 'AuditFailed') -f $_.Exception.Message) 'Error' }
})
(Get-Control 'RamButton').Add_Click({
    Add-Log (Get-String 'RamHeader')
    try {
        foreach ($proc in @(Get-AOTopMemoryProcesses -Top 15)) {
            Add-Log ("🧠 {0} x{1} — {2} MB" -f $proc.Name, $proc.Count, $proc.MemoryMB)
        }
        Add-Log (Get-String 'RamTip') 'Success'
    } catch { Add-Log ((Get-String 'RamFailed') -f $_.Exception.Message) 'Error' }
})
(Get-Control 'PingButton').Add_Click({
    Add-Log (Get-String 'PingRunning')
    try {
        foreach ($r in @(Test-AOPing -Count 4)) {
            if ($null -eq $r.AverageMs) { Add-Log ((Get-String 'PingNoReply') -f $r.Target, $r.Lost) 'Warning' }
            else { Add-Log ((Get-String 'PingResult') -f $r.Target, $r.AverageMs, $r.JitterMs, $r.Lost) }
        }
        Add-Log (Get-String 'PingTip') 'Success'
    } catch { Add-Log ((Get-String 'PingFailed') -f $_.Exception.Message) 'Error' }
})

(Get-Control 'SmartScanButton').Add_Click({
    Add-Log (Get-String 'SmartRunning')
    try {
        $scan = Get-AOSmartScan
        foreach ($line in @($scan.Lines)) { Add-Log $line }
        if (@($scan.SuggestedTweakIds).Count) {
            $suggestedNames = @($scan.SuggestedTweakIds | ForEach-Object {
                $id = $_
                $t = $catalog.tweaks | Where-Object id -eq $id | Select-Object -First 1
                if ($t) { Get-TweakDisplayName $t } else { $id }
            })
            Add-Log ((Get-String 'SmartSuggested') -f ($suggestedNames -join ', '))
        }
        Set-Profile $scan.RecommendedProfile
        Add-Log (Get-String 'SmartFinished') 'Success'
    } catch { Add-Log ((Get-String 'SmartFailed') -f $_.Exception.Message) 'Error' }
})
(Get-Control 'CacheButton').Add_Click({
    Add-Log (Get-String 'CacheRunning')
    try {
        $total = 0
        foreach ($item in @(Get-AOCacheReport)) {
            if ($null -eq $item.SizeMB) { Add-Log ((Get-String 'CacheNotPresent') -f $item.Label) }
            else { $total += $item.SizeMB; Add-Log "$($item.Label): $($item.SizeMB) MB" }
        }
        Add-Log ((Get-String 'CacheTotal') -f [math]::Round($total,1)) 'Success'
    } catch { Add-Log ((Get-String 'CacheFailed') -f $_.Exception.Message) 'Error' }
})
(Get-Control 'CacheCleanupButton').Add_Click({
    Add-Log (Get-String 'CacheCleanupRunning')
    try {
        $preview = @(Get-AOCacheCleanupPreview)
        $totalFiles = 0; $totalMb = 0
        foreach ($item in $preview) {
            $totalFiles += $item.FileCount; $totalMb += $item.SizeMB
            Add-Log ((Get-String 'CacheCleanupPreviewLine') -f $item.Label, $item.FileCount, $item.SizeMB)
        }
        $totalMb = [math]::Round($totalMb, 1)
        Add-Log ((Get-String 'CacheCleanupTotal') -f $totalFiles, $totalMb)
        if ($totalFiles -eq 0) { Add-Log (Get-String 'CacheCleanupNone') 'Success'; return }
        if (-not (Show-AODisclaimer)) { Add-Log (Get-String 'CacheCleanupCancelled') 'Warning'; return }
        $answer = [System.Windows.MessageBox]::Show(
            ((Get-String 'CacheCleanupConfirmBody') -f $totalFiles, $totalMb),
            (Get-String 'CacheCleanupConfirmTitle'), 'YesNo', 'Warning')
        if ($answer -ne 'Yes') { Add-Log (Get-String 'CacheCleanupCancelled') 'Warning'; return }
        Invoke-AOCacheCleanup -Confirmed -OnLog $script:OnLog | Out-Null
    } catch { Add-Log ((Get-String 'CacheCleanupFailed') -f $_.Exception.Message) 'Error' }
})
(Get-Control 'FocusButton').Add_Click({
    try {
        if ((Get-AOFocusSessionState).Active) {
            Add-Log (Get-String 'FocusStopping')
            Stop-AOFocusSession -OnLog $script:OnLog | Out-Null
            (Get-Control 'FocusButton').Content = Get-String 'Focus'
        } else {
            if (-not (Show-AODisclaimer)) { Add-Log (Get-String 'FocusCancelled') 'Warning'; return }
            Add-Log (Get-String 'FocusStarting')
            Start-AOFocusSession -OnLog $script:OnLog | Out-Null
            (Get-Control 'FocusButton').Content = Get-String 'FocusStop'
        }
    } catch { Add-Log ((Get-String 'FocusFailed') -f $_.Exception.Message) 'Error' }
})
(Get-Control 'StorageButton').Add_Click({
    Add-Log (Get-String 'StorageRunning')
    try {
        foreach ($line in @(Get-AOStorageHealth)) { Add-Log $line }
        Add-Log (Get-String 'StorageFinished') 'Success'
    } catch { Add-Log ((Get-String 'StorageFailed') -f $_.Exception.Message) 'Error' }
})
(Get-Control 'HealthButton').Add_Click({
    Add-Log (Get-String 'HealthRunning')
    try {
        $health = Get-AOHealthScore
        foreach ($line in @($health.Lines)) { Add-Log $line }
        Add-Log (Get-String 'HealthFinished') 'Success'
    } catch { Add-Log ((Get-String 'HealthFailed') -f $_.Exception.Message) 'Error' }
})
(Get-Control 'BenchmarkButton').Add_Click({
    Set-Busy $true
    try {
        $saved = Save-AOBenchmarkSnapshot
        $snap = $saved.Snapshot
        Add-Log ((Get-String 'BenchmarkSaved') -f $saved.Path) 'Success'
        Add-Log ((Get-String 'BenchmarkLine') -f `
            $snap.ramFreeGB, $snap.ramTotalGB, $snap.processCount,
            $snap.runningServiceCount, $snap.diskFreeGB, $snap.uptimeHours,
            $snap.cpuLoadPercent)
        if ($saved.Previous) {
            $prev = $saved.Previous.Snapshot
            Add-Log ((Get-String 'BenchmarkDelta') -f `
                ($snap.ramFreeGB - $prev.ramFreeGB),
                ($snap.processCount - $prev.processCount),
                ($snap.runningServiceCount - $prev.runningServiceCount),
                ($snap.diskFreeGB - $prev.diskFreeGB))
        } else {
            Add-Log (Get-String 'BenchmarkFirst')
        }
    } catch { Add-Log ((Get-String 'BenchmarkFailed') -f $_.Exception.Message) 'Error' }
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
            [System.Windows.MessageBox]::Show((Get-String 'StartupNone'),
                'Auto Optimize', 'OK', 'Information') | Out-Null
            return
        }
        $dialog = New-AODialog -Title (Get-String 'StartupTitle') -Width 680 -Height 520
        Add-AODialogLabel -Dialog $dialog -Text (Get-String 'StartupLabel')
        $scroll = New-Object System.Windows.Controls.ScrollViewer
        $scroll.VerticalScrollBarVisibility = 'Auto'
        $scroll.Margin = '0,10,0,0'
        $stack = New-Object System.Windows.Controls.StackPanel
        $rows = @()
        foreach ($app in $apps) {
            $cb = New-Object System.Windows.Controls.CheckBox
            $scopeLabel = switch ($app.Scope) {
                'CurrentUser' { Get-String 'ScopeCurrentUser' }
                'LocalMachine' { Get-String 'ScopeLocalMachine' }
                'LocalMachine32' { Get-String 'ScopeLocalMachine32' }
                default { $app.Scope }
            }
            $cb.Content = "$($app.Name)  [$scopeLabel]"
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
        $applyBtn.Content = Get-String 'StartupApply'
        $cancelBtn = New-Object System.Windows.Controls.Button
        $cancelBtn.Content = Get-String 'Cancel'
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
            Add-Log (Get-String 'StartupNoChanges')
            return
        }
        $answer = [System.Windows.MessageBox]::Show(
            ((Get-String 'StartupConfirmBody') -f $script:StartupChanges.Count),
            (Get-String 'StartupConfirmTitle'), 'YesNo', 'Question')
        if ($answer -ne 'Yes') { return }
        $rp = New-AORestorePoint -OnLog $script:OnLog
        if (-not $rp.Success) {
            Add-Log ((Get-String 'StartupStopped') -f $rp.Message) 'Error'
            return
        }
        foreach ($change in $script:StartupChanges) {
            try {
                $enabled = [bool]$change.CheckBox.IsChecked
                Set-AOStartupAppEnabled -Name $change.App.Name `
                    -Scope $change.App.Scope -Enabled $enabled | Out-Null
                $scopeLabel = switch ($change.App.Scope) {
                    'CurrentUser' { Get-String 'ScopeCurrentUser' }
                    'LocalMachine' { Get-String 'ScopeLocalMachine' }
                    'LocalMachine32' { Get-String 'ScopeLocalMachine32' }
                    default { $change.App.Scope }
                }
                Add-Log ((Get-String 'StartupChanged') -f $change.App.Name, $scopeLabel,
                    $(if ($enabled) { Get-String 'StartupEnabled' } else { Get-String 'StartupDisabled' })) 'Success'
            } catch {
                Add-Log ((Get-String 'StartupChangeFailed') -f $change.App.Name, $_.Exception.Message) 'Error'
            }
        }
    } catch { Add-Log ((Get-String 'StartupFailed') -f $_.Exception.Message) 'Error' }
    finally { Set-Busy $false }
})

(Get-Control 'DnsButton').Add_Click({
    Set-Busy $true
    try {
        Add-Log (Get-String 'DnsTesting')
        $results = @(Test-AODnsLatency)
        foreach ($r in $results) {
            Add-Log ("  {0} {1}: {2}" -f $r.Name, $r.Address,
                $(if ($r.Reachable) { "$($r.LatencyMs) ms" } else { Get-String 'DnsNoReply' }))
        }
        $dialog = New-AODialog -Title (Get-String 'DnsTitle') -Width 560 -Height 440
        Add-AODialogLabel -Dialog $dialog -Text (Get-String 'DnsLabel')
        $list = New-Object System.Windows.Controls.ListBox
        $list.Margin = '0,10,0,0'
        $options = @([pscustomobject]@{ Label = (Get-String 'DnsAutomatic'); Address = $null })
        foreach ($r in $results | Where-Object { $_.Name -in 'Cloudflare','Google','Quad9' }) {
            $latency = if ($r.Reachable) { "$($r.LatencyMs) ms" } else { Get-String 'DnsNoReply' }
            $options += [pscustomobject]@{
                Label = "$($r.Name) — $($r.Address)  ($latency)"; Address = $r.Address }
        }
        foreach ($option in $options) { $list.Items.Add($option.Label) | Out-Null }
        $list.SelectedIndex = 0
        [System.Windows.Controls.Grid]::SetRow($list, 1)
        $dialog.Grid.Children.Add($list) | Out-Null
        $applyBtn = New-Object System.Windows.Controls.Button
        $applyBtn.Content = Get-String 'DnsApply'
        $cancelBtn = New-Object System.Windows.Controls.Button
        $cancelBtn.Content = Get-String 'Cancel'
        Add-AODialogButtons -Dialog $dialog -Buttons @($applyBtn, $cancelBtn)
        $script:PickedDns = $null
        $applyBtn.Add_Click({
            if ($list.SelectedIndex -ge 0) { $script:PickedDns = $options[$list.SelectedIndex] }
            $dialog.Window.Close()
        })
        $cancelBtn.Add_Click({ $dialog.Window.Close() })
        $dialog.Window.ShowDialog() | Out-Null

        if (-not $script:PickedDns) { Add-Log (Get-String 'DnsCancelled'); return }
        if ($null -eq $script:PickedDns.Address) {
            Reset-AODnsServer | Out-Null
            Add-Log (Get-String 'DnsReset') 'Success'
        } else {
            $result = Set-AODnsServer -ServerAddresses @($script:PickedDns.Address)
            Add-Log ((Get-String 'DnsSet') -f $script:PickedDns.Address, $result.ManifestPath) 'Success'
        }
    } catch { Add-Log ((Get-String 'DnsFailed') -f $_.Exception.Message) 'Error' }
    finally { Set-Busy $false }
})

(Get-Control 'RestorePointsButton').Add_Click({
    $dialog = New-AODialog -Title (Get-String 'RestoreManagerTitle') -Width 680 -Height 480
    Add-AODialogLabel -Dialog $dialog -Text (Get-String 'RestoreManagerLabel')
    $list = New-Object System.Windows.Controls.ListBox
    $list.Margin = '0,10,0,0'
    [System.Windows.Controls.Grid]::SetRow($list, 1)
    $dialog.Grid.Children.Add($list) | Out-Null
    $refreshList = {
        $list.Items.Clear()
        $points = @(Get-AORestorePoints)
        if ($points.Count -eq 0) {
            $list.Items.Add((Get-String 'RestoreNone')) | Out-Null
        }
        foreach ($point in $points) {
            $list.Items.Add("#$($point.SequenceNumber)  $($point.CreationTime)  —  $($point.Description)") | Out-Null
        }
    }
    & $refreshList
    $createBtn = New-Object System.Windows.Controls.Button
    $createBtn.Content = Get-String 'RestoreCreateNew'
    $openBtn = New-Object System.Windows.Controls.Button
    $openBtn.Content = Get-String 'RestoreOpen'
    $closeBtn = New-Object System.Windows.Controls.Button
    $closeBtn.Content = Get-String 'Close'
    Add-AODialogButtons -Dialog $dialog -Buttons @($createBtn, $openBtn, $closeBtn)
    $createBtn.Add_Click({
        $rp = New-AORestorePoint -OnLog $script:OnLog
        [System.Windows.MessageBox]::Show($rp.Message, 'Auto Optimize', 'OK',
            $(if ($rp.Success) { 'Information' } else { 'Warning' })) | Out-Null
        & $refreshList
    })
    $openBtn.Add_Click({
        try { Start-Process "$env:SystemRoot\System32\rstrui.exe" }
        catch { Add-Log ((Get-String 'SystemRestoreFailed') -f $_.Exception.Message) 'Error' }
    })
    $closeBtn.Add_Click({ $dialog.Window.Close() })
    $dialog.Window.ShowDialog() | Out-Null
})

(Get-Control 'UpdateButton').Add_Click({
    Set-Busy $true
    try {
        Add-Log (Get-String 'UpdateChecking')
        $update = Test-AOUpdate
        Add-Log $update.Message $(if ($update.UpdateAvailable) { 'Warning' } else { 'Info' })
        if ($update.ReleaseUrl) { Add-Log ((Get-String 'UpdateReleasePage') -f $update.ReleaseUrl) }
        [System.Windows.MessageBox]::Show($update.Message, 'Auto Optimize', 'OK',
            'Information') | Out-Null
    } catch { Add-Log ((Get-String 'UpdateFailed') -f $_.Exception.Message) 'Error' }
    finally { Set-Busy $false }
})


if ($PreviewOnly) {
    Add-Log (Get-String 'PreviewOnly')
    (Get-Control 'ApplyButton').IsEnabled = $false
}

try { if ((Get-AOFocusSessionState).Active) { (Get-Control 'FocusButton').Content = Get-String 'FocusStop'; Add-Log (Get-String 'FocusActiveEarlier') 'Warning' } } catch { }
$window.ShowDialog() | Out-Null

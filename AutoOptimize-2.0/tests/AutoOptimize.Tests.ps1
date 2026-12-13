#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
<#
.SYNOPSIS
    Static Pester 5 tests for Auto Optimize 2.1.0.1.

.DESCRIPTION
    These tests only READ files: they parse the PowerShell sources with
    the AST parser and inspect src/tweaks.json. They never import the
    module, never start the GUI, never apply a tweak and never need
    administrator rights, so they are safe to run anywhere (including CI).

    Run with:  Invoke-Pester -Path ./tests/AutoOptimize.Tests.ps1
#>

BeforeAll {
    $script:RepoRoot    = Split-Path -Parent $PSScriptRoot
    $script:ModulePath  = Join-Path $script:RepoRoot 'src/AutoOptimize.psm1'
    $script:GuiPath     = Join-Path $script:RepoRoot 'src/AutoOptimize.GUI.ps1'
    $script:CliPath     = Join-Path $script:RepoRoot 'src/AutoOptimize.CLI.ps1'
    $script:CatalogPath = Join-Path $script:RepoRoot 'src/tweaks.json'
    $script:LauncherPath = Join-Path $script:RepoRoot 'Launch-Auto-Optimize.bat'
    $script:ReadmePath   = Join-Path $script:RepoRoot 'README.md'

    # Load the catalog once, tolerating a missing/broken file so that the
    # individual tests below fail with a clear message instead of the
    # whole run aborting in BeforeAll.
    $script:Catalog = $null
    $script:CatalogLoadError = $null
    if (Test-Path -LiteralPath $script:CatalogPath) {
        try {
            $script:Catalog = Get-Content -LiteralPath $script:CatalogPath -Raw |
                ConvertFrom-Json
        }
        catch {
            $script:CatalogLoadError = $_
        }
    }

    function Get-ParseErrors {
        param([Parameter(Mandatory)][string]$Path)
        $tokens = $null
        $parseErrors = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile(
            $Path, [ref]$tokens, [ref]$parseErrors)
        return @($parseErrors)
    }
}

Describe 'Project layout' {
    It 'has the launcher Launch-Auto-Optimize.bat' {
        $script:LauncherPath | Should -Exist
    }

    It 'has README.md' {
        $script:ReadmePath | Should -Exist
    }

    It 'has the engine module src/AutoOptimize.psm1' {
        $script:ModulePath | Should -Exist
    }

    It 'has the GUI script src/AutoOptimize.GUI.ps1' {
        $script:GuiPath | Should -Exist
    }

    It 'has the CLI script src/AutoOptimize.CLI.ps1' {
        $script:CliPath | Should -Exist
    }

    It 'has the tweak catalog src/tweaks.json' {
        $script:CatalogPath | Should -Exist
    }
}

Describe 'PowerShell sources parse without errors (AST only, nothing is executed)' {
    It 'src/AutoOptimize.psm1 parses with 0 errors' {
        $script:ModulePath | Should -Exist
        $parseErrors = Get-ParseErrors -Path $script:ModulePath
        $parseErrors.Count | Should -Be 0 -Because (
            ($parseErrors | ForEach-Object { $_.Message }) -join '; ')
    }

    It 'src/AutoOptimize.CLI.ps1 parses with 0 errors' {
        $script:CliPath | Should -Exist
        $parseErrors = Get-ParseErrors -Path $script:CliPath
        $parseErrors.Count | Should -Be 0 -Because (
            ($parseErrors | ForEach-Object { $_.Message }) -join '; ')
    }

    It 'src/AutoOptimize.GUI.ps1 parses with 0 errors' {
        $script:GuiPath | Should -Exist
        $parseErrors = Get-ParseErrors -Path $script:GuiPath
        $parseErrors.Count | Should -Be 0 -Because (
            ($parseErrors | ForEach-Object { $_.Message }) -join '; ')
    }
}

Describe 'Tweak catalog (src/tweaks.json)' {
    It 'is valid JSON that ConvertFrom-Json can read' {
        $script:CatalogPath | Should -Exist
        $script:CatalogLoadError | Should -BeNullOrEmpty
        $script:Catalog | Should -Not -BeNullOrEmpty
    }

    It 'declares version 2.1.0.1' {
        $script:Catalog.version | Should -Be '2.1.0.1'
    }

    It 'declares exactly the Safe, Balanced, Gaming and Lightweight profiles' {
        @($script:Catalog.profiles | Sort-Object) |
            Should -Be @('Balanced', 'Gaming', 'Lightweight', 'Safe')
    }

    It 'contains at least 140 tweaks' {
        @($script:Catalog.tweaks).Count | Should -BeGreaterThan 139
    }

    It 'keeps High-risk tweaks manual-only in the Dangerous category' {
        $dangerous = @($script:Catalog.tweaks | Where-Object { $_.risk -eq 'High' })
        $dangerous.Count | Should -BeGreaterThan 0
        foreach ($tweak in $dangerous) {
            $tweak.category | Should -Be '⚠️ Dangerous (Advanced)' -Because (
                "High-risk tweak '$($tweak.id)' must be in the Dangerous category")
            @($tweak.profiles).Count | Should -Be 0 -Because (
                "High-risk tweak '$($tweak.id)' must not belong to any profile")
            $tweak.description | Should -Match '^WARNING:' -Because (
                "High-risk tweak '$($tweak.id)' must start with a warning")
        }
        $nonHigh = @($script:Catalog.tweaks | Where-Object {
            $_.category -eq '⚠️ Dangerous (Advanced)' -and $_.risk -ne 'High'
        })
        $nonHigh.Count | Should -Be 0
    }

    It 'has Vietnamese name and description for every tweak' {
        $missing = @($script:Catalog.tweaks | Where-Object {
            [string]::IsNullOrWhiteSpace($_.nameVi) -or
            [string]::IsNullOrWhiteSpace($_.descriptionVi)
        })
        $missing.Count | Should -Be 0
        $badDangerous = @($script:Catalog.tweaks | Where-Object {
            $_.risk -eq 'High' -and $_.descriptionVi -notmatch '^CẢNH BÁO:'
        })
        $badDangerous.Count | Should -Be 0
    }

    It 'has unique tweak ids' {
        $ids = @($script:Catalog.tweaks | ForEach-Object { $_.id })
        $ids | Should -Not -Contain $null
        $duplicates = @($ids | Group-Object |
            Where-Object { $_.Count -gt 1 } |
            ForEach-Object { $_.Name })
        $duplicates.Count | Should -Be 0 -Because (
            "duplicate id(s): $($duplicates -join ', ')")
    }

    It 'uses kebab-case tweak ids' {
        foreach ($tweak in @($script:Catalog.tweaks)) {
            $tweak.id | Should -Match '^[a-z0-9]+(-[a-z0-9]+)*$'
        }
    }

    It 'only assigns tweaks to known profiles' {
        $known = @($script:Catalog.profiles)
        foreach ($tweak in @($script:Catalog.tweaks)) {
            foreach ($profile in @($tweak.profiles)) {
                $known | Should -Contain $profile -Because (
                    "tweak '$($tweak.id)' references profile '$profile'")
            }
        }
    }

    It 'only uses Low, Medium or High risk levels' {
        foreach ($tweak in @($script:Catalog.tweaks)) {
            $tweak.risk | Should -BeIn @('Low', 'Medium', 'High') -Because (
                "tweak '$($tweak.id)' has risk '$($tweak.risk)'")
        }
    }

    It 'keeps the Safe profile Low-risk only' {
        $unsafe = @($script:Catalog.tweaks | Where-Object {
            @($_.profiles) -contains 'Safe' -and $_.risk -ne 'Low'
        })
        $unsafe.Count | Should -Be 0 -Because (
            'Safe must not contain Medium/High tweaks: ' +
            (($unsafe | ForEach-Object { "$($_.id) ($($_.risk))" }) -join ', '))
    }

    It 'marks every non-reversible tweak as Medium risk or higher' {
        $violations = @($script:Catalog.tweaks | Where-Object {
            $_.reversible -eq $false -and $_.risk -eq 'Low'
        })
        $violations.Count | Should -Be 0 -Because (
            'non-reversible Low-risk tweak(s): ' +
            (($violations | ForEach-Object { $_.id }) -join ', '))
    }

    It 'gives every tweak at least one action' {
        foreach ($tweak in @($script:Catalog.tweaks)) {
            @($tweak.actions).Count | Should -BeGreaterThan 0 -Because (
                "tweak '$($tweak.id)' has no actions")
        }
    }
}

Describe 'Conflicts (2.1.0.1)' {
    It 'gives every tweak a conflicts list' {
        foreach ($tweak in @($script:Catalog.tweaks)) {
            $null -ne $tweak.PSObject.Properties['conflicts'] |
                Should -BeTrue -Because "tweak '$($tweak.id)' needs a conflicts field"
        }
    }

    It 'references only existing tweaks, symmetrically, never itself' {
        $byId = @{}
        foreach ($tweak in @($script:Catalog.tweaks)) { $byId[$tweak.id] = $tweak }
        foreach ($tweak in @($script:Catalog.tweaks)) {
            foreach ($otherId in @($tweak.conflicts)) {
                $otherId | Should -Not -Be $tweak.id
                $byId.ContainsKey($otherId) | Should -BeTrue -Because (
                    "'$($tweak.id)' conflicts with unknown '$otherId'")
                @($byId[$otherId].conflicts) | Should -Contain $tweak.id -Because (
                    "conflict '$($tweak.id)'/'$otherId' must be symmetric")
            }
        }
    }

    It 'never puts both sides of a conflict in one profile' {
        $byId = @{}
        foreach ($tweak in @($script:Catalog.tweaks)) { $byId[$tweak.id] = $tweak }
        foreach ($tweak in @($script:Catalog.tweaks)) {
            foreach ($otherId in @($tweak.conflicts)) {
                $shared = @($tweak.profiles | Where-Object {
                    @($byId[$otherId].profiles) -contains $_ })
                $shared.Count | Should -Be 0 -Because (
                    "'$($tweak.id)' and '$otherId' share profile(s) $($shared -join ', ')")
            }
        }
    }
}

Describe '2.1.0.1 feature surface (static text checks)' {
    It 'engine defines and exports the new functions' {
        $engine = Get-Content -LiteralPath $script:ModulePath -Raw
        foreach ($name in 'Get-AOTweakState','Get-AOTweakConflicts',
                'Export-AOSelection','Import-AOSelection',
                'Get-AOBenchmarkSnapshot','Save-AOBenchmarkSnapshot',
                'Get-AOStartupApps','Set-AOStartupAppEnabled',
                'Test-AODnsLatency','Set-AODnsServer','Reset-AODnsServer',
                'Get-AORestorePoints','Test-AOUpdate','Get-AOHealthScore',
                'Get-AOCacheCleanupPreview','Invoke-AOCacheCleanup') {
            $engine | Should -Match "function $name"
            ($engine -split 'Export-ModuleMember')[-1] | Should -Match $name
        }
    }

    It 'GUI has the 2.1.0.1 controls' {
        $gui = Get-Content -LiteralPath $script:GuiPath -Raw
        foreach ($control in 'RiskFilter','RefreshStateButton','ExportButton',
                'ImportButton','BenchmarkButton','StartupButton','DnsButton',
                'RestorePointsButton','UpdateButton','LanguageButton',
                'HealthButton','CacheCleanupButton') {
            $gui | Should -Match $control
        }
    }

    It 'CLI gates Dangerous tweaks behind -IUnderstandDangerous' {
        $cli = Get-Content -LiteralPath $script:CliPath -Raw
        $cli | Should -Match 'IUnderstandDangerous'
        $cli | Should -Match 'Invoke-AOTweaks'
    }
}

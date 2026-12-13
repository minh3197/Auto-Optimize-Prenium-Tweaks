#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
<#
.SYNOPSIS
    Static Pester 5 tests for Auto Optimize 2.0.0.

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

    It 'declares version 2.0.0' {
        $script:Catalog.version | Should -Be '2.0.0'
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

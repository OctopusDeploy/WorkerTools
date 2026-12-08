$ErrorActionPreference = "Continue"

$pesterModules = @( Get-Module -Name "Pester");
Write-Host 'Running tests with Pester v'+$($pesterModules[0].Version)

# The tests come from ../versions.json. Each tool has one It block, which runs the test expression
# of the tool. The output must contain the pinned version or match expect.
# For a tool with a null version, the expression must only complete without an error.
# -ForEach needs the test data during discovery. Thus, BeforeDiscovery builds the test data.

BeforeDiscovery {
    $manifest = Get-Content (Join-Path $PSScriptRoot '..' 'versions.json') -Raw | ConvertFrom-Json
    $tools = foreach ($prop in $manifest.tools.PSObject.Properties) {
        $spec = $prop.Value
        $expect = $spec.expect
        if (-not $expect -and $spec.version) {
            $expect = [regex]::Escape($spec.version)
        }
        @{
            Key     = $prop.Name
            Name    = $spec.name
            Version = if ($spec.version) { $spec.version } else { 'not pinned' }
            Probe   = $spec.test
            Expect  = $expect
        }
    }
}

Describe 'image metadata' {
    It 'bakes in the version manifest generated from versions.json' {
        $baked = Get-Content 'C:\ProgramData\worker-tools\versions.json' -Raw
        $generated = Get-Content (Join-Path $PSScriptRoot '..' 'versions.image.json') -Raw
        $baked | Should -BeExactly $generated
    }

    It 'has only existing directories on the machine PATH' {
        $missing = [Environment]::GetEnvironmentVariable('Path', 'Machine') -split ';' |
            Where-Object { $_ -and -not (Test-Path -PathType Container $_) }
        $missing | Should -BeNullOrEmpty
    }
}

Describe 'installed tools' {
    It '<Name> (<Version>)' -ForEach $tools {
        $global:LASTEXITCODE = 0
        $output = (Invoke-Expression "$Probe 2>&1" | Out-String)
        $LASTEXITCODE | Should -Be 0 -Because "'$Probe' must succeed. Output: $output"
        if ($Expect) {
            $output | Should -Match $Expect -Because "'$Probe' must report $Version"
        }
    }
}

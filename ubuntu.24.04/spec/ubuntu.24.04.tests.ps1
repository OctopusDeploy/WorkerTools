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
            # Use the numeric part of the version: "v0.2.19" gives "0.2.19" and "2.92.0-1~noble"
            # gives "2.92.0". A version that does not start with a number, such as "edge-26.12.1", stays the same.
            $v = $spec.version -replace '^v', ''
            $core = if ($v -match '^(\d+(?:\.\d+)*)') { $Matches[1] } else { $v }
            $expect = [regex]::Escape($core)
        }
        @{
            Key     = $prop.Name
            Name    = $spec.name
            Version = if ($spec.version) { $spec.version } else { 'distro package' }
            Probe   = $spec.test
            Expect  = $expect
        }
    }
}

Describe 'image metadata' {
    It 'bakes in the version manifest generated from versions.json' {
        $baked = Get-Content '/opt/worker-tools/versions.json' -Raw
        $generated = Get-Content (Join-Path $PSScriptRoot '..' 'versions.image.json') -Raw
        $baked | Should -BeExactly $generated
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

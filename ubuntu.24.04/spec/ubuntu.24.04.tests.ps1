$ErrorActionPreference = "Continue"

$pesterModules = @( Get-Module -Name "Pester");
Write-Host 'Running tests with Pester v'+$($pesterModules[0].Version)

# One It per tool in ../versions.json: the probe's output must contain the pinned version (or match
# expect). A null version only needs the probe to succeed.

BeforeDiscovery {
    $manifest = Get-Content (Join-Path $PSScriptRoot '..' 'versions.json') -Raw | ConvertFrom-Json
    $tools = foreach ($prop in $manifest.tools.PSObject.Properties) {
        $spec = $prop.Value
        $expect = $spec.expect
        if (-not $expect -and $spec.version) {
            # Numeric core: "v0.2.19" -> "0.2.19", "2.92.0-1~noble" -> "2.92.0"; "edge-26.12.1" is kept.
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

# The root tests below cannot catch root-only directories or files, so run each probe as "nobody".
Describe 'installed tools as a non-root user' {
    It '<Name> (<Version>)' -ForEach $tools {
        $output = (& setpriv --reuid=65534 --regid=65534 --clear-groups env HOME=/tmp pwsh -NoLogo -NoProfile -Command $Probe 2>&1 | Out-String)
        $LASTEXITCODE | Should -Be 0 -Because "'$Probe' must succeed as a non-root user. Output: $output"
        if ($Expect) {
            $output | Should -Match $Expect -Because "'$Probe' must report $Version"
        }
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

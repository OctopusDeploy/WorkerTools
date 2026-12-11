# Dot-source in a fetch stage. Export-Changes runs an install script block, then copies each new or
# changed file to the same path under C:\out. COPY does not carry registry data, so machine and user
# environment changes go to C:\out\ProgramData\worker-tools\env\<Name>.json for apply-env.ps1.
# Runs in Windows PowerShell 5.1.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$script:OutDir = 'C:\out'

# Per-container state, caches and logs.
$script:ExcludedDirs = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
@(
    $script:OutDir,
    'C:\build',
    'C:\Windows',
    'C:\$Recycle.Bin',
    'C:\System Volume Information',
    'C:\ProgramData\Microsoft',
    'C:\ProgramData\Package Cache',
    'C:\ProgramData\ChocolateyHttpCache',
    'C:\ProgramData\USOPrivate',
    'C:\ProgramData\USOShared',
    'C:\ProgramData\chocolatey\logs',
    'C:\ProgramData\chocolatey\lib-bkp',
    $env:TEMP,
    (Join-Path $env:LOCALAPPDATA 'Temp'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft'),
    (Join-Path $env:LOCALAPPDATA 'NuGet'),
    (Join-Path $env:LOCALAPPDATA 'pip'),
    (Join-Path $env:USERPROFILE 'AppData\LocalLow'),
    (Join-Path $env:USERPROFILE '.azure\telemetry'),
    (Join-Path $env:APPDATA 'gcloud\logs'),
    # DPAPI master keys of the build container; a container with them does not start.
    (Join-Path $env:APPDATA 'Microsoft')
) | ForEach-Object { [void]$script:ExcludedDirs.Add($_.TrimEnd('\')) }

# C:\Windows is skipped except for the files directly in these directories.
$script:ShallowDirs = @(
    'C:\Windows\System32',
    'C:\Windows\SysWOW64',
    'C:\Windows\System32\WindowsPowerShell\v1.0'
)

# Changed by performance counter installs; the matching registry data is not copied, so skip them.
$script:ExcludedFiles = @('perfc*.dat', 'perfh*.dat', 'PerfStringBackup.INI')

function Assert-LastExitCode {
    if ($LASTEXITCODE) { throw "The last command failed with exit code $LASTEXITCODE" }
}

function Get-FileState {
    $state = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::OrdinalIgnoreCase)
    $stack = New-Object 'System.Collections.Generic.Stack[System.IO.DirectoryInfo]'
    $stack.Push([IO.DirectoryInfo]'C:\')
    while ($stack.Count -gt 0) {
        $dir = $stack.Pop()
        try { $entries = $dir.GetFileSystemInfos() } catch { continue }
        foreach ($entry in $entries) {
            if ($entry -is [IO.DirectoryInfo]) {
                # Junctions (e.g. "C:\Users\All Users") point to directories scanned anyway.
                if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                if ($script:ExcludedDirs.Contains($entry.FullName)) { continue }
                $stack.Push($entry)
            }
            elseif ($entry.Name -notlike 'NTUSER.DAT*') {
                $state[$entry.FullName] = '{0}|{1}' -f $entry.Length, $entry.LastWriteTimeUtc.Ticks
            }
        }
    }
    foreach ($dir in $script:ShallowDirs) {
        foreach ($file in ([IO.DirectoryInfo]$dir).GetFiles()) {
            if ($script:ExcludedFiles | Where-Object { $file.Name -like $_ }) { continue }
            $state[$file.FullName] = '{0}|{1}' -f $file.Length, $file.LastWriteTimeUtc.Ticks
        }
    }
    $state
}

function Get-EnvState {
    $state = @{}
    foreach ($scope in 'Machine', 'User') {
        $vars = @{}
        foreach ($entry in [Environment]::GetEnvironmentVariables($scope).GetEnumerator()) {
            $vars[$entry.Key] = $entry.Value
        }
        $state[$scope] = $vars
    }
    $state
}

function Get-EnvChanges($Before, $After) {
    $changes = [ordered]@{}
    foreach ($scope in 'Machine', 'User') {
        $old = $Before[$scope]
        $new = $After[$scope]
        $variables = [ordered]@{}
        foreach ($name in ($new.Keys | Sort-Object)) {
            # Not a tool setting.
            if ($name -eq 'Path' -or $name -eq 'ChocolateyLastPathUpdate') { continue }
            if ($old[$name] -ne $new[$name]) { $variables[$name] = $new[$name] }
        }
        $oldPath = @("$($old['Path'])" -split ';' | Where-Object { $_ })
        $newPath = @("$($new['Path'])" -split ';' | Where-Object { $_ })
        # Keep whether the installer prepended or appended entries.
        $firstOld = -1
        for ($i = 0; $i -lt $newPath.Count; $i++) {
            if ($oldPath -contains $newPath[$i]) { $firstOld = $i; break }
        }
        $prepend = @(); $append = @()
        for ($i = 0; $i -lt $newPath.Count; $i++) {
            if ($oldPath -contains $newPath[$i]) { continue }
            if ($firstOld -ge 0 -and $i -lt $firstOld) { $prepend += $newPath[$i] } else { $append += $newPath[$i] }
        }
        if ($variables.Count -or $prepend.Count -or $append.Count) {
            $changes[$scope] = [ordered]@{ Prepend = $prepend; Append = $append; Variables = $variables }
        }
    }
    $changes
}

function Export-Changes {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][scriptblock]$Script
    )
    Remove-Item -Recurse -Force $script:OutDir -ErrorAction Ignore
    $filesBefore = Get-FileState
    $envBefore = Get-EnvState

    $global:LASTEXITCODE = 0
    & $Script
    Assert-LastExitCode

    $filesAfter = Get-FileState
    $count = 0; $bytes = 0
    foreach ($entry in $filesAfter.GetEnumerator()) {
        $old = $null
        if ($filesBefore.TryGetValue($entry.Key, [ref]$old) -and $old -eq $entry.Value) { continue }
        $target = Join-Path $script:OutDir $entry.Key.Substring(3)
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        # A background process can delete a file after the scan; skip it. File.Copy keeps the write time.
        try { [IO.File]::Copy($entry.Key, $target, $true) }
        catch [IO.FileNotFoundException], [IO.DirectoryNotFoundException] { continue }
        $count++; $bytes += [long]$entry.Value.Split('|')[0]
    }
    $removed = @($filesBefore.Keys | Where-Object { -not $filesAfter.ContainsKey($_) })
    if ($removed.Count) {
        Write-Warning "The install of $Name removed $($removed.Count) files. A COPY cannot remove files. Thus, the final image keeps them:"
        $removed | Select-Object -First 10 | ForEach-Object { Write-Warning "  $_" }
    }

    $envChanges = Get-EnvChanges $envBefore (Get-EnvState)
    if ($envChanges.Count) {
        $envDir = Join-Path $script:OutDir 'ProgramData\worker-tools\env'
        [void][IO.Directory]::CreateDirectory($envDir)
        $envChanges | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $envDir "$Name.json") -Encoding UTF8
    }

    if ($count -eq 0) { throw "The install of $Name made no file changes" }
    Write-Host ('{0}: exported {1} files ({2:N0} MB)' -f $Name, $count, ($bytes / 1MB))
    $filesAfter.Keys | Where-Object { -not $filesBefore.ContainsKey($_) } |
        ForEach-Object { ($_ -split '\\' | Select-Object -First 4) -join '\' } |
        Group-Object | Sort-Object Count -Descending | Select-Object -First 15 |
        ForEach-Object { Write-Host ('  {0,7} {1}' -f $_.Count, $_.Name) }
    if ($envChanges.Count) { Write-Host ($envChanges | ConvertTo-Json -Depth 4 -Compress) }
}

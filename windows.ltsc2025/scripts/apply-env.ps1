# Applies the environment changes recorded by Export-Changes (one env file per tool) to the machine
# and user environment. Files are read in name order so PATH order is stable.
$ErrorActionPreference = 'Stop'

foreach ($file in Get-ChildItem 'C:\ProgramData\worker-tools\env\*.json' | Sort-Object Name) {
    $changes = Get-Content $file.FullName -Raw | ConvertFrom-Json
    foreach ($scope in 'Machine', 'User') {
        $change = $changes.$scope
        if (-not $change) { continue }
        foreach ($variable in $change.Variables.PSObject.Properties) {
            [Environment]::SetEnvironmentVariable($variable.Name, $variable.Value, $scope)
        }
        $path = @([Environment]::GetEnvironmentVariable('Path', $scope) -split ';' | Where-Object { $_ })
        $prepend = @($change.Prepend | Where-Object { $path -notcontains $_ })
        $append = @($change.Append | Where-Object { $path -notcontains $_ })
        [Environment]::SetEnvironmentVariable('Path', (($prepend + $path + $append) -join ';'), $scope)
        Write-Host ('{0} {1}: prepend [{2}] append [{3}] variables [{4}]' -f $file.BaseName, $scope,
            ($prepend -join ';'), ($append -join ';'), (@($change.Variables.PSObject.Properties.Name) -join ','))
    }
}

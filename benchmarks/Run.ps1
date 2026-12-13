[CmdletBinding()]
param(
    [ValidateSet('d3d11', 'd3d12')]
    [string] $Backend = 'd3d11',
    [string] $Feather = $env:FEATHER_EXE
)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    if (!$Feather) {
        $local = '..\..\ProjectFeather\build\arch-test\feather.exe'
        $Feather = if (Test-Path -LiteralPath $local) { $local } else { 'feather.exe' }
    }
    $output = & $Feather run benchmarks/Scene.fe -- $Backend
    if ($LASTEXITCODE) { throw "Benchmark failed ($LASTEXITCODE)" }
    $report = [ordered]@{
        cpu = (Get-CimInstance Win32_Processor).Name
        adapters = @(Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion)
        result = $output | ConvertFrom-Json
    }
    $report | ConvertTo-Json -Depth 5
} finally { Pop-Location }

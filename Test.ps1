[CmdletBinding()]
param(
    [ValidateSet('d3d11', 'd3d12', 'noop')]
    [string[]] $Backend = @('d3d11', 'd3d12', 'noop'),
    [string] $Feather = $env:FEATHER_EXE
)

$ErrorActionPreference = 'Stop'
if (!$Feather) {
    $localBuild = Join-Path $PSScriptRoot '..\..\ProjectFeather\build\arch-test\feather.exe'
    $Feather = if (Test-Path -LiteralPath $localBuild) { $localBuild } else { 'feather.exe' }
}
$exe = (Get-Command -Name $Feather -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$driver = $env:SDL_VIDEO_DRIVER
Push-Location -LiteralPath $PSScriptRoot
try {
    $tests = @(Get-ChildItem -LiteralPath tests -Filter '*Tests.fe' -File | Sort-Object Name)
    if (!$tests.Count) { throw 'No RenderKit tests found' }
    $passed = 0
    foreach ($b in $Backend) {
        if ($b -eq 'noop') {
            $env:SDL_VIDEO_DRIVER = 'dummy'
            Write-Host 'noop (logic only, pixel checks skipped)'
        } else {
            $env:SDL_VIDEO_DRIVER = $driver
            Write-Host "$b (hidden window, GPU readback enabled)"
        }
        foreach ($test in $tests) {
            & $exe run $test.FullName -- $b
            if ($LASTEXITCODE) { throw "$($test.Name) failed on $b (exit $LASTEXITCODE)" }
            $passed += 1
        }
    }
    Write-Host "$passed RenderKit suites passed"
} finally {
    $env:SDL_VIDEO_DRIVER = $driver
    Pop-Location
}

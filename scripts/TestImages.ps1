[CmdletBinding()]
param([string] $Feather = $env:FEATHER_EXE)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/Project.ps1"
$exe = Get-RenderKitFeather $Feather
$previous = $env:FEATHER_EXE
$env:FEATHER_EXE = $exe
Push-Location -LiteralPath $Repository
try {
    $out = '.work/images'
    New-Item -ItemType Directory -Path $out -Force | Out-Null
    foreach ($name in 'Lagoon', 'Materials', 'Koi') {
        foreach ($backend in 'd3d11', 'd3d12') {
            & "$PSScriptRoot/Run.ps1" $name capture "$out/$name-$backend.png" $backend
            if ($LASTEXITCODE) { throw "$name capture failed on $backend (exit $LASTEXITCODE)" }
        }
        & $exe run tests/CompareImages.fe -- "$out/$name-d3d11.png" "$out/$name-d3d12.png" "$out/$name-backends.png"
        if ($LASTEXITCODE) { throw "$name backend comparison failed" }
        & $exe run tests/CompareImages.fe -- "$($name.ToLowerInvariant()).png" "$out/$name-d3d11.png" "$out/$name-reference.png"
        if ($LASTEXITCODE) { throw "$name reference comparison failed" }
    }
    $times = @('1','7','29','44','52')
    foreach ($backend in 'd3d11','d3d12') {
        & "$PSScriptRoot/Run.ps1" Sunshower preview "$out/port-$backend-" $backend @times
        if ($LASTEXITCODE) { throw "Sunshower capture failed on $backend" }
    }
    foreach ($t in $times) {
        & $exe run tests/CompareImages.fe -- "$out/port-d3d11-$t.png" "$out/port-d3d12-$t.png" "$out/port-diff-$t.png"
        if ($LASTEXITCODE) { throw "Sunshower backend comparison failed at $t seconds" }
    }
    & $exe run tests/CompareImages.fe -- examples/Sunshower/Overview.png "$out/port-d3d11-1.png" "$out/port-reference.png"
    if ($LASTEXITCODE) { throw "Sunshower reference comparison failed" }
} finally {
    $env:FEATHER_EXE = $previous
    Pop-Location
}

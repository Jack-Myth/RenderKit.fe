[CmdletBinding()]
param(
    [ValidateSet('d3d11', 'd3d12', 'noop')]
    [string[]] $Backend = @('d3d11', 'd3d12', 'noop'),
    [string] $Feather = $env:FEATHER_EXE,
    [string] $CodecDirectory = $env:FEATHER_RENDER_CODECS
)

$ErrorActionPreference = 'Stop'
if (!$Feather) {
    $localBuild = Join-Path $PSScriptRoot '..\..\ProjectFeather\build\arch-test\feather.exe'
    $Feather = if (Test-Path -LiteralPath $localBuild) { $localBuild } else { 'feather.exe' }
}
$exe = (Get-Command -Name $Feather -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$driver = $env:SDL_VIDEO_DRIVER
$codecs = $env:FEATHER_RENDER_CODECS
Push-Location -LiteralPath $PSScriptRoot
try {
    if ($CodecDirectory) {
        $env:FEATHER_RENDER_CODECS = (Resolve-Path -LiteralPath $CodecDirectory).Path
        Write-Host 'Testing Draco and KTX2 decoders'
    } else {
        Write-Host 'Testing missing decoder diagnostics. Pass -CodecDirectory to test Draco and KTX2 decoding.'
    }
    if (!(Test-Path -LiteralPath 'examples/vendor/FeatherWidget/fw/ui.fe')) {
        throw 'ViewerTests requires FeatherWidget. Run git submodule update --init --recursive'
    }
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
    $env:FEATHER_RENDER_CODECS = $codecs
    Pop-Location
}

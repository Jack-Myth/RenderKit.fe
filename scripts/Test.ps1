[CmdletBinding()]
param(
    [ValidateSet('d3d11', 'd3d12', 'noop')]
    [string[]] $Backend = @('d3d11', 'd3d12', 'noop'),
    [string] $Feather = $env:FEATHER_EXE,
    [string] $CodecDirectory = $env:FEATHER_RENDER_CODECS,
    [string] $Blender,
    [switch] $Images
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Project.ps1"
$exe = Get-RenderKitFeather $Feather
$driver = $env:SDL_VIDEO_DRIVER
$codecs = $env:FEATHER_RENDER_CODECS
Push-Location -LiteralPath $Repository
try {
    if ($CodecDirectory) {
        $env:FEATHER_RENDER_CODECS = (Resolve-Path -LiteralPath $CodecDirectory).Path
        Write-Host 'Testing Draco and KTX2 decoders'
    } else {
        Write-Host 'Testing missing decoder diagnostics. Pass -CodecDirectory to test Draco and KTX2 decoding.'
    }
    if (!(Test-Path -LiteralPath 'vendor/FeatherWidget/fw/ui.fe')) {
        throw 'ViewerTests requires FeatherWidget. Run git submodule update --init --recursive'
    }
    if ($Blender) {
        $blenderExe = (Get-Command -Name $Blender -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
        & $blenderExe --background --factory-startup --disable-autoexec examples/Koi/tools/Koi.blend --python-exit-code 1 --python scripts/blender/ExportRoundTrip.py
        if ($LASTEXITCODE) { throw "Blender export failed (exit $LASTEXITCODE)" }
    }
    $tests = @(Get-ChildItem -LiteralPath tests -Filter '*Tests.fe' -File | Sort-Object Name)
    if (!$tests.Count) { throw 'No RenderKit tests found' }
    if ($Blender) { $tests += Get-Item -LiteralPath tests/RoundTrip.fe }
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
    if ($Images) {
        $env:SDL_VIDEO_DRIVER = $driver
        & "$PSScriptRoot/TestImages.ps1" -Feather $exe
    }
} finally {
    $env:SDL_VIDEO_DRIVER = $driver
    $env:FEATHER_RENDER_CODECS = $codecs
    Pop-Location
}

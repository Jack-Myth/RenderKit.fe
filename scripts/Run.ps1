param([string] $Name = 'Orbit')

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Project.ps1"
$entry = Get-RenderKitProject $Name
$exe = Get-RenderKitFeather
$oldRoot = $env:RENDERKIT_ROOT
$oldAssets = $env:RENDERKIT_ASSETS
try {
    $env:RENDERKIT_ROOT = $Repository
    $env:RENDERKIT_ASSETS = Join-Path (Split-Path -Parent $entry) assets
    & $exe run $entry -- @args
    if ($LASTEXITCODE) { throw "$Name failed (exit $LASTEXITCODE)" }
} finally {
    $env:RENDERKIT_ROOT = $oldRoot
    $env:RENDERKIT_ASSETS = $oldAssets
}

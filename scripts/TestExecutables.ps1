[CmdletBinding()]
param(
    [string] $Directory = "$PSScriptRoot\..\dist",
    [ValidateSet('d3d11','d3d12')][string] $Backend = 'd3d11',
    [string[]] $Name
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Project.ps1"
$feather = Get-RenderKitFeather
$Directory = (Resolve-Path -LiteralPath $Directory).Path
if (!$Name) { $Name = @(Get-RenderKitProjects) }
$work = Join-Path ([IO.Path]::GetTempPath()) ("RenderKit smoke " + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null
Write-Host "Testing isolated EXEs in $work"
Add-Type -AssemblyName System.Drawing
Push-Location -LiteralPath $work
try {
    foreach ($id in $Name) {
        $null = Get-RenderKitProject $id
        $exe = "$work\$id.exe"
        Copy-Item -LiteralPath "$Directory\$id.exe" -Destination $exe
        $icon = [Drawing.Icon]::ExtractAssociatedIcon($exe)
        if (!$icon) { throw "No executable icon for $id" }
        $icon.Dispose()
        $source = "$id-source.png"
        $target = "$id-exe.png"
        $sourceArgs = @('capture',$source,$Backend)
        $targetArgs = @('capture',$target,$Backend)
        if ($id -eq 'Sunshower') {
            $sourceArgs = @('capture',"$id-source",$Backend,'7')
            $targetArgs = @('capture',"$id-exe",$Backend,'7')
            $source = "$id-source7.png"
            $target = "$id-exe7.png"
        }
        & "$PSScriptRoot\Run.ps1" $id @sourceArgs
        $process = Start-Process -FilePath $exe -ArgumentList $targetArgs -WorkingDirectory $work -PassThru -WindowStyle Hidden
        if (!$process.WaitForExit(60000)) {
            $process.Kill()
            throw "$id timed out. Rebuild with featherpack build examples/$id --console to see runtime diagnostics."
        }
        if ($process.ExitCode -ne 0 -or !(Test-Path -LiteralPath $target)) {
            throw "$id failed (exit $($process.ExitCode))"
        }
        if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $target).Hash) {
            & $feather run "$Repository\tests\CompareImages.fe" -- $source $target "$id-diff.png"
            if ($LASTEXITCODE) { throw "$id image mismatch" }
            Remove-Item -LiteralPath "$id-diff.png"
        }
        Write-Host "$id passed ($Backend)"
        Remove-Item -LiteralPath $exe, $source, $target
    }
} finally { Pop-Location }
[IO.Directory]::Delete($work, $false)
Write-Host "$($Name.Count) standalone packages passed"

$Repository = Split-Path -Parent $PSScriptRoot

function Get-RenderKitFeather([string] $Executable = $env:FEATHER_EXE) {
    if (!$Executable) {
        foreach ($variant in 'dist\release','build\release') {
            $candidate = Join-Path $Repository "..\..\ProjectFeather\$variant\feather.exe"
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { return (Resolve-Path -LiteralPath $candidate).Path }
        }
        $Executable = 'feather.exe'
    }
    (Get-Command -Name $Executable -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
}

function Get-RenderKitProjects {
    Get-ChildItem -LiteralPath "$Repository\examples" -Directory |
        Where-Object { Test-Path -LiteralPath "$($_.FullName)\Main.fe" -PathType Leaf } |
        Sort-Object Name | Select-Object -ExpandProperty Name
}

function Get-RenderKitProject([string] $Name) {
    if ($Name -notmatch '^[A-Za-z0-9_-]+$') { throw 'Specify a project name, e.g. Sunshower' }
    $file = Get-Item -LiteralPath "$Repository\examples\$Name\Main.fe" -ErrorAction Stop
    $file.FullName
}

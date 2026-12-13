@echo off
setlocal
pushd "%~dp0"
if not exist "examples\vendor\FeatherWidget\fw\ui.fe" (
    echo Missing FeatherWidget. Run git submodule update --init --recursive
    popd
    exit /b 1
)
if not defined FEATHER_EXE if exist "..\..\ProjectFeather\build\arch-test\feather.exe" set "FEATHER_EXE=..\..\ProjectFeather\build\arch-test\feather.exe"
if not defined FEATHER_EXE set "FEATHER_EXE=feather.exe"
"%FEATHER_EXE%" run examples\Viewer.fe -- %*
set "RESULT=%ERRORLEVEL%"
popd
exit /b %RESULT%

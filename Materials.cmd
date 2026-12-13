@echo off
setlocal
pushd "%~dp0"
if not defined FEATHER_EXE if exist "..\..\ProjectFeather\build\arch-test\feather.exe" set "FEATHER_EXE=..\..\ProjectFeather\build\arch-test\feather.exe"
if not defined FEATHER_EXE set "FEATHER_EXE=feather.exe"
"%FEATHER_EXE%" run examples\Materials.fe -- %*
set "RESULT=%ERRORLEVEL%"
popd
exit /b %RESULT%

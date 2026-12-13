@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\Run.ps1" Sunshower %*
exit /b %ERRORLEVEL%

@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\Run.ps1" Mixer %*
exit /b %ERRORLEVEL%

@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\Run.ps1" Valley %*
exit /b %ERRORLEVEL%

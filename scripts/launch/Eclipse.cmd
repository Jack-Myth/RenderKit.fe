@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\Run.ps1" Eclipse %*
exit /b %ERRORLEVEL%

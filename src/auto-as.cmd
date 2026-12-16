@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0auto-as.ps1" %*
exit /b %ERRORLEVEL%

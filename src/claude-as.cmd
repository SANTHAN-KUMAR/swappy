@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0claude-as.ps1" %*
exit /b %ERRORLEVEL%

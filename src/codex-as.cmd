@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0codex-as.ps1" %*
exit /b %ERRORLEVEL%

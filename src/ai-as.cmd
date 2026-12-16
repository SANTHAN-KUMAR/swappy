@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0ai-as.ps1" %*
exit /b %ERRORLEVEL%

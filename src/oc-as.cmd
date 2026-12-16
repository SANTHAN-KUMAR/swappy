@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0oc-as.ps1" %*
exit /b %ERRORLEVEL%

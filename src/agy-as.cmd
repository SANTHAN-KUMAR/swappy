@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0agy-as.ps1" %*
exit /b %ERRORLEVEL%

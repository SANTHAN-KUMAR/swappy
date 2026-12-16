@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
if errorlevel 1 goto :done
echo.
pause
:done
exit /b %ERRORLEVEL%

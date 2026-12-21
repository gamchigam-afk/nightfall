@echo off
setlocal
title NIGHTFALL 4.0 - BLACK EDITION
set "SCRIPT=%USERPROFILE%\.nightfall\nightfall-4.0.ps1"

if not exist "%SCRIPT%" (
  echo [ERROR] NIGHTFALL 4.0 script not found:
  echo %SCRIPT%
  echo.
  echo Copy NIGHTFALL-4.0.ps1 to:
  echo %USERPROFILE%\.nightfall\
  echo Rename it to: nightfall-4.0.ps1
  echo.
  pause
  exit /b 1
)

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -NoExit -Command ". '%SCRIPT%'; NIGHTFALL4"
endlocal

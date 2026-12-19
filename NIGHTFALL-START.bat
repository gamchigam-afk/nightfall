@echo off
setlocal
title NIGHTFALL 3.2 - REVENGE
set "NF_SCRIPT=%~dp0nightfall-3.2.ps1"

if not exist "%NF_SCRIPT%" (
  echo [ERROR] nightfall-3.2.ps1 was not found in this folder.
  echo Keep NIGHTFALL-START.bat and nightfall-3.2.ps1 together.
  pause
  exit /b 1
)

echo Starting NIGHTFALL 3.2...
powershell.exe -NoLogo -NoProfile -Command "& { . $env:NF_SCRIPT; NIGHTFALL32 }"
echo.
echo NIGHTFALL has closed.
pause
endlocal

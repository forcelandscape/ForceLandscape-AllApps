@echo off
chcp 65001 >nul
title CEVRIMDISI SURUCU INDIRICI
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\CevrimdisiIndirici.ps1"
echo.
pause

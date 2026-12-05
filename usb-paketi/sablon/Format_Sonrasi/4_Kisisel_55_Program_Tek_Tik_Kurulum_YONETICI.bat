@echo off
chcp 65001 >nul
net session >nul 2>&1
if %errorLevel% neq 0 (
    if "%~1"=="" (
        powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs -Wait"
    ) else (
        powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs -Wait"
    )
    exit /b
)
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Kisisel_Programlar_Kurulum.ps1" %*
set "RC=%errorLevel%"
if "%~1"=="" pause
exit /b %RC%

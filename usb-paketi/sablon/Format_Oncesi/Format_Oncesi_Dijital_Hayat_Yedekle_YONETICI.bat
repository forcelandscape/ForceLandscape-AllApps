@echo off
chcp 65001 >nul
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Format_Oncesi_Dijital_Hayat_Yedekle.ps1"
pause

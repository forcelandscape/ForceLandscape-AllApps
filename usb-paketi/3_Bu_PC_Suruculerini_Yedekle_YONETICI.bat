@echo off
chcp 65001 >nul
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo Yonetici izni isteniyor...
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\3_Surucu_Yedekle.ps1"
echo.
pause

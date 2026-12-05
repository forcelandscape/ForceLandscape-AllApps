@echo off
chcp 65001 >nul
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\2_Klasor_Kur.ps1"
echo.
pause

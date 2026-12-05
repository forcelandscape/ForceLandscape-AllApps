@echo off
chcp 65001 >nul
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\4_Indir.ps1"
echo.
pause

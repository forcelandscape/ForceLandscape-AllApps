@echo off
chcp 65001 >nul
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Ludusavi_Baslat.ps1"
if "%~1"=="" pause
exit /b 0

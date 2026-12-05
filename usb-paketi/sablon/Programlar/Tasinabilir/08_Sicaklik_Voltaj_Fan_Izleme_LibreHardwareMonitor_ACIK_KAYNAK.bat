@echo off
chcp 65001 >nul
rem LibreHardwareMonitor 0.9.6 [ACIK KAYNAK] - cift tikla calistir / yoksa SHA-256 dogrulamali indir
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\Tasinabilir_Araci_Baslat.ps1" -AracId "librehardwaremonitor"
if errorlevel 1 pause
exit /b 0

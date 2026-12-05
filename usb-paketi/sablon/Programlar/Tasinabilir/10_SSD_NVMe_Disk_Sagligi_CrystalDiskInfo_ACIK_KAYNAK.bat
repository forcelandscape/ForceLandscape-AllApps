@echo off
chcp 65001 >nul
rem CrystalDiskInfo 9.9.5 [ACIK KAYNAK] - cift tikla calistir / yoksa SHA-256 dogrulamali indir
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\Tasinabilir_Araci_Baslat.ps1" -AracId "crystaldiskinfo"
if errorlevel 1 pause
exit /b 0

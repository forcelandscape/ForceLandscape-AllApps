@echo off
chcp 65001 >nul
rem WinUtil 26.11.13 Guvenli Merkez [ACIK KAYNAK] - cift tikla calistir / yoksa SHA-256 dogrulamali indir
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\Tasinabilir_Araci_Baslat.ps1" -AracId "winutil_guvenli"
if errorlevel 1 pause
exit /b 0

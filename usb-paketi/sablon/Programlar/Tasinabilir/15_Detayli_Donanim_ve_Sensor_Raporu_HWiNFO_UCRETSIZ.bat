@echo off
chcp 65001 >nul
rem HWiNFO 8.60 Portable [UCRETSIZ] - cift tikla calistir / yoksa SHA-256 dogrulamali indir
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\Tasinabilir_Araci_Baslat.ps1" -AracId "hwinfo"
if errorlevel 1 pause
exit /b 0

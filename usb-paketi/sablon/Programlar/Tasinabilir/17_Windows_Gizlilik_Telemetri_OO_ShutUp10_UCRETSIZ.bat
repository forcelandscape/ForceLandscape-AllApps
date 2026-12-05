@echo off
chcp 65001 >nul
rem O&O ShutUp10++ 3.7.1143 [UCRETSIZ] - cift tikla calistir / yoksa SHA-256 dogrulamali indir
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\Tasinabilir_Araci_Baslat.ps1" -AracId "ooshutup10"
if errorlevel 1 pause
exit /b 0

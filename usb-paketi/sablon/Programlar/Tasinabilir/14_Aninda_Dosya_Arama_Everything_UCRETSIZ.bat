@echo off
chcp 65001 >nul
rem Everything 1.4.1 [UCRETSIZ] - cift tikla calistir / yoksa SHA-256 dogrulamali indir
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\Tasinabilir_Araci_Baslat.ps1" -AracId "everything"
if errorlevel 1 pause
exit /b 0

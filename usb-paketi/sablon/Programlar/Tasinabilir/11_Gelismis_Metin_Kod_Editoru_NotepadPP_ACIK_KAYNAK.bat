@echo off
chcp 65001 >nul
rem Notepad++ 8.9.9.1 [ACIK KAYNAK] - cift tikla calistir / yoksa SHA-256 dogrulamali indir
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\scripts\Tasinabilir_Araci_Baslat.ps1" -AracId "notepadpp"
if errorlevel 1 pause
exit /b 0

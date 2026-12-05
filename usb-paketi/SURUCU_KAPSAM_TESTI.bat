@echo off
chcp 65001 >nul
title SURUCU KAPSAM DOGRULAMASI (kanitli test)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Surucu_Kapsam_Dogrula.ps1"
echo.
pause

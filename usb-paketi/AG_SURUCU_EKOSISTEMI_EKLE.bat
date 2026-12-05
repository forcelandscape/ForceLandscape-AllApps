@echo off
chcp 65001 >nul
title SURUCU EKOSISTEMI - Mevcut Ventoy USB'sine EKLE (silme yok)
rem USB harfini sorar; mevcut 5 ISO / 67 INF / Yedekler klasorune DOKUNMAZ.
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Surucu_Ekosistemi_Topla.ps1"
echo.
pause

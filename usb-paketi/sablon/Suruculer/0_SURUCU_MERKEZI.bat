@echo off
chcp 65001 >nul
title SURUCU EKOSISTEMI - Evrensel Surucu Merkezi
rem Kurulum yapilacagi icin yonetici hakki gerekir; UAC onayi istenir.
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Suruculer_Menu.ps1"
echo.
echo Islem bitti. Bu pencereyi kapatabilirsin.
pause

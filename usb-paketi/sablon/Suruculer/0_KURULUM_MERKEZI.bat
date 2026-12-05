@echo off
chcp 65001 >nul
title KURULUM MERKEZI - Tek pencere, hepsi burada
rem GUI program. Yonetici hakki surucu/onarim icin gerekir; sorulur.
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0scripts\KurulumMerkezi.ps1"
if %errorLevel% neq 0 (
    echo.
    echo Program kapanirken hata verdi. Kodu: %errorLevel%
    pause
)

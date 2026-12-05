@echo off
chcp 65001 >nul
title Kurmadan USB'den Calistir - Tasinabilir Araclar
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Tasinabilir_Araclar_Menu.ps1"
exit /b 0

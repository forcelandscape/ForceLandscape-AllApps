@echo off
chcp 65001 >nul
title GHOST RESCUE USB - TURKCE ANA MENU
rem Menu yonetici GEREKTIRMEZ; sectigin alt islem gerekiyorsa kendi UAC onayini ister.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Menu\Usb_Ana_Menu.ps1"
exit /b 0

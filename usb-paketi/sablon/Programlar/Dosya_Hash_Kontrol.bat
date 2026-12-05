@echo off
chcp 65001 >nul
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Dosya_Hash_Kontrol.ps1"
pause

@echo off
chcp 65001 >nul
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\MSI_B550_Cevrimdisi_Suruculer.ps1" %*
pause

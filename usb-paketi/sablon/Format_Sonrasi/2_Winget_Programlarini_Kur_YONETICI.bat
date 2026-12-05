@echo off
chcp 65001 >nul
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
where winget.exe >nul 2>&1
if %errorLevel% neq 0 (
    echo [BILGI] winget bulunamadi.
    echo Ghost Spectre Superlite/SE'de Microsoft Store / App Installer kaldirilmis olabilir.
    echo 1^) Ghost Toolbox'tan Microsoft Store / App Installer'i geri ekleyin VEYA
    echo 2^) USB'deki Programlar\Tasinabilir klasorundeki kurulumsuz araclari dogrudan kullanin.
    pause
    exit /b 2
)
winget.exe import -i "%~dp0winget_temel.json" --accept-package-agreements --accept-source-agreements --disable-interactivity
echo.
echo Istersen listeden kurmak istemedigin programlari Programlar\Tasinabilir ile kurulumsuz da kullanabilirsin.
pause

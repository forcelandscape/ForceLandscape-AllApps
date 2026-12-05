@echo off
chcp 65001 >nul
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
pushd "%~dp0"
echo ============================================================
echo  Yedeklenmis suruculer Windows'a topluca yukleniyor...
echo ============================================================
if exist ".\00_Bu_PC_Yedek" (
    echo [1/2] 00_Bu_PC_Yedek taraniyor...
    pnputil.exe /add-driver ".\00_Bu_PC_Yedek\*.inf" /subdirs /install
) else (
    echo 00_Bu_PC_Yedek klasoru yok, atlaniyor.
)
echo.
echo Not: 01_Chipset / 02_LAN_WiFi / 04_Ses_Bluetooth icine resmi
echo siteden indirdigin setup.exe varsa onlari normal calistirman
echo daha guncel surum kurar. Bu betik acil durum yedegidir.
echo.
echo Bitti! Bilgisayari yeniden baslatman onerilir.
popd
pause

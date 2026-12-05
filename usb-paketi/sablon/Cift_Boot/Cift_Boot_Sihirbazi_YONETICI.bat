@echo off
chcp 65001 >nul
net session >nul 2>&1
if %errorLevel% neq 0 (
    if "%~1"=="" (
        powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs -Wait"
    ) else (
        powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs -Wait"
    )
    exit /b
)
:MENU
cls
echo ============================================================
echo   CIFT BOOT SIHIRBAZI v5.1  (Win10 + Win11 / Windows + Linux)
echo   Komut yazmadan sadece numara sec!
echo ============================================================
echo.
echo   [1] KURULUM ONCESI: Uyumluluk kontrolu + secilen bolumu kucultup
echo       Linux / 2. Windows icin AYRILMAMIS alan ac (silme/format YOK)
echo       (hiberfil.sys engellerse ekranda [E] ile otomatik kapatir)
echo.
echo   [2] SADECE RAPOR: Hicbir ayara dokunmadan disk/UEFI/BitLocker/
echo       TPM/Secure Boot/kucultme siniri raporu cikar
echo.
echo   [3] KURULUM SONRASI: Saat kaymasi (UTC), acilis menusu (15 sn),
echo       Hizli Baslat kapatma, eksik Windows/Linux giris onarimi
echo.
echo   [4] GHOST WIN11 OYUN ve UYUMLULUK: Vanguard (TPM/Secure Boot/UAC),
echo       WebView2 Runtime, Xbox/Store servisleri, Yazici (Spooler)
echo.
echo   [6] LINUX ONCESI HIZLI BASLAT / HAZIRBEKLETME KAPAT + BitLocker'i
echo       2 yeniden baslatma askiya al (NTFS salt-okunur sorununu cozer)
echo.
echo   [5] Rehberi ac (0_ONCE_OKU_CIFT_BOOT.txt)
echo   [0] Cikis
echo.
set "SEC="
set /p SEC=Secimin (0-6): 
if "%SEC%"=="1" (
    powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Cift_Boot_On_Kontrol_ve_Alan_Ayir.ps1"
    pause
    goto MENU
)
if "%SEC%"=="2" (
    powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Cift_Boot_On_Kontrol_ve_Alan_Ayir.ps1" -SadeceRapor
    pause
    goto MENU
)
if "%SEC%"=="3" (
    powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Cift_Boot_Kurulum_Sonrasi_Onarim.ps1"
    pause
    goto MENU
)
if "%SEC%"=="4" (
    powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Ghost_Win11_Oyun_ve_Uyumluluk_Onarimi.ps1"
    pause
    goto MENU
)
if "%SEC%"=="6" (
    powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Cift_Boot_Hizli_Baslat_ve_BitLocker_Kapat.ps1"
    pause
    goto MENU
)
if "%SEC%"=="5" (
    start notepad.exe "%~dp00_ONCE_OKU_CIFT_BOOT.txt"
    goto MENU
)
if "%SEC%"=="0" exit /b 0
goto MENU

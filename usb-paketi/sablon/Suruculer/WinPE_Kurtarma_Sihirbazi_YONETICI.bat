@echo off
setlocal EnableDelayedExpansion
chcp 65001 >nul
title WinPE / Siyah Ekran Kurtarma Sihirbazi (PowerShell gerektirmez)

set "WINDRV="
set "EFIDRV="
for %%L in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
    if not defined WINDRV (
        if /i not "%%L:"=="%~d0" (
            if /i not "%%L:"=="X:" (
                if exist "%%L:\Windows\System32\config\SOFTWARE" if exist "%%L:\Windows\System32\ntoskrnl.exe" set "WINDRV=%%L:"
            )
        )
    )
)
for %%L in (S Z Y W V U T R Q P O N M L K J H G F E D C) do (
    if not defined EFIDRV (
        if exist "%%L:\EFI\Microsoft\Boot\bootmgfw.efi" set "EFIDRV=%%L:"
    )
)

:MENU
cls
echo ============================================================
echo  WINPE / SIYAH EKRAN KURTARMA SIHIRBAZI v5.1
echo  Calisma ortami: %~d0  (USB/WinPE)  |  PowerShell gerekmez!
echo  Algilanan Windows surucusu : %WINDRV%
echo  Algilanan EFI surucusu     : %EFIDRV%
echo ============================================================
echo.
if not defined WINDRV echo  [!] Windows bolumu otomatik bulunamadi. [H] ile harf gir.
echo   [1] Guncelleme sonrasi acilmiyor: Bekleyen guncellemeyi GERI AL
echo       (DISM /RevertPendingActions - mavi ekran / 'islem geri aliniyor' dongusu)
echo.
echo   [2] Siyah ekran / explorer acilmiyor: ExplorerPatcher dxgi.dll'i devre disi birak
echo       (Windows\dxgi.dll -> dxgi.dll.yedek olarak yeniden adlandirir, SILMEZ!)
echo.
echo   [3] ExplorerPatcher geri almayi GERI CEVIR (dxgi.dll.yedek -> dxgi.dll)
echo.
echo   [4] Cevrimdisi Sistem Geri Yukleme'yi ac (rstrui /offline - varsa)
echo.
echo   [5] Bilgisayar hic boot etmiyor: UEFI acilis dosyalarini onar (bcdboot)
echo.
echo   [6] Cevrimdisi SFC + DISM bozuk sistem dosyasi taramasi
echo.
echo   [7] Disk hatasi suphesi: CHKDSK /f taramasi
echo.
echo   [H] Windows / EFI harfini elle sec veya EFI'ye S: harfi ver (diskpart)
echo   [R] Tum kurtarma komutlari rehberini Not Defteri'nde ac
echo   [0] Cikis
echo.
set "SEC="
set /p SEC=Secimin: 
if /i "%SEC%"=="0" exit /b 0
if /i "%SEC%"=="R" (
    if exist "%~dp0WinPE_ve_Siyah_Ekran_Kurtarma_Komutlari.txt" start notepad.exe "%~dp0WinPE_ve_Siyah_Ekran_Kurtarma_Komutlari.txt"
    goto MENU
)
if /i "%SEC%"=="H" goto HARF
if not defined WINDRV (
    echo [HATA] Once [H] ile Windows surucu harfini tanimla!
    pause
    goto MENU
)
set "ONAY="
set /p ONAY=Hedef %WINDRV%\Windows uzerinde islem [%SEC%] uygulansin mi? [E/H]: 
if /i not "%ONAY%"=="E" goto MENU

if "%SEC%"=="1" (
    echo Calistiriliyor: dism /Image:%WINDRV%\ /Cleanup-Image /RevertPendingActions
    dism /Image:%WINDRV%\ /Cleanup-Image /RevertPendingActions
    pause
    goto MENU
)
if "%SEC%"=="2" (
    if exist "%WINDRV%\Windows\dxgi.dll" (
        if exist "%WINDRV%\Windows\dxgi.dll.yedek" (
            echo [UYARI] dxgi.dll.yedek zaten var; uzerine yazmamak icin durdu.
        ) else (
            ren "%WINDRV%\Windows\dxgi.dll" "dxgi.dll.yedek" && echo [OK] ExplorerPatcher yukleyicisi devre disi birakildi. Yeniden baslat!
        )
    ) else (
        echo [BILGI] %WINDRV%\Windows\dxgi.dll bulunamadi (ExplorerPatcher kurulu olmayabilir).
    )
    pause
    goto MENU
)
if "%SEC%"=="3" (
    if exist "%WINDRV%\Windows\dxgi.dll.yedek" (
        if exist "%WINDRV%\Windows\dxgi.dll" del /f "%WINDRV%\Windows\dxgi.dll"
        ren "%WINDRV%\Windows\dxgi.dll.yedek" "dxgi.dll" && echo [OK] dxgi.dll geri yuklendi.
    ) else (
        echo [BILGI] dxgi.dll.yedek bulunamadi.
    )
    pause
    goto MENU
)
if "%SEC%"=="4" (
    if exist "%SystemRoot%\System32\rstrui.exe" (
        "%SystemRoot%\System32\rstrui.exe" /offline:%WINDRV%\Windows
    ) else if exist "%WINDRV%\Windows\System32\rstrui.exe" (
        "%WINDRV%\Windows\System32\rstrui.exe" /offline:%WINDRV%\Windows
    ) else (
        echo [UYARI] Bu WinPE ortaminda rstrui.exe yok. [1] veya [5] secenegini kullan.
    )
    pause
    goto MENU
)
if "%SEC%"=="5" (
    if not defined EFIDRV (
        echo [HATA] EFI bolumu harfi yok. Once [H] ile EFI bolumune S: harfi ata!
        pause
        goto MENU
    )
    echo Yedek alinip UEFI dosyalari yaziliyor: bcdboot %WINDRV%\Windows /s %EFIDRV% /f UEFI
    bcdboot %WINDRV%\Windows /s %EFIDRV% /f UEFI
    pause
    goto MENU
)
if "%SEC%"=="6" (
    sfc /scannow /offbootdir=%WINDRV%\ /offwindir=%WINDRV%\Windows
    dism /Image:%WINDRV%\ /Cleanup-Image /ScanHealth
    echo NOT: Cevrimdisi RestoreHealth icin ISO'daki install.wim/install.esd kaynak gosterilmelidir (rehber [R]).
    pause
    goto MENU
)
if "%SEC%"=="7" (
    echo Y | chkdsk %WINDRV% /f
    pause
    goto MENU
)
goto MENU

:HARF
echo.
set "YH="
set /p YH=Windows'un kurulu oldugu harf (ornek D - bos birakirsan %WINDRV% kalir): 
if defined YH set "WINDRV=%YH:~0,1%:"
if defined EFIDRV echo Mevcut EFI: %EFIDRV%
set "EFISEC="
set /p EFISEC=EFI bolumune harf vermek ister misin? [E] diskpart listele / [H] hayir: 
if /i not "%EFISEC%"=="E" goto MENU
echo list volume > "%TEMP%\usb_dp_list.txt"
diskpart /s "%TEMP%\usb_dp_list.txt"
echo.
echo FAT32 bicimli, genelde 100-600 MB boyutundaki SYSTEM/EFI bolumunun No'sunu sec.
echo DIKKAT: Sadece 'select volume' ve 'assign letter=S' yapilir; HICBIR SEY SILINMEZ!
set "VNO="
set /p VNO=EFI Volume No (iptal icin bos birak): 
if not defined VNO goto MENU
(
echo select volume %VNO%
echo assign letter=S
echo list volume
) > "%TEMP%\usb_dp_assign.txt"
diskpart /s "%TEMP%\usb_dp_assign.txt"
if exist "S:\EFI" set "EFIDRV=S:"
pause
goto MENU

@echo off
rem Hiren's BootCD PE (Mini Windows) icinde calistirmak icindir.
rem Kullanim: WinPE_DRVLOAD_Inf_Yukle.bat "G:\Suruculer\00_Bu_PC_Yedek\oem12.inf"
if "%~1"=="" (
    echo Kullanim: %~nx0 "TAM_YOL\surucu.inf"
    echo WinPE'de pnputil yerine drvload kullanilir (ag/depolama surucusu canli yukler).
    pause
    exit /b 1
)
where drvload.exe >nul 2>&1
if %errorLevel% neq 0 (
    echo drvload.exe bulunamadi. Normal Windows'ta Suruculeri_Topluca_Yukle_YONETICI.bat kullanin.
    pause
    exit /b 2
)
drvload.exe "%~1"
pause

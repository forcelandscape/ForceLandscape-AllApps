@echo off
chcp 65001 >nul
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
set "DEST=%~dp0Kritik_Yedek_%COMPUTERNAME%_%DATE:~6,4%%DATE:~3,2%%DATE:~0,2%"
mkdir "%DEST%" >nul 2>&1
echo [1/4] BCD acilis yapilandirmasi yedekleniyor...
bcdedit /export "%DEST%\BCD_Yedek.bcd" > "%DEST%\bcd_log.txt" 2>&1
echo [2/4] BitLocker kurtarma anahtarlari diske yaziliyor...
manage-bde -status > "%DEST%\BitLocker_Durum.txt" 2>&1
manage-bde -protectors -get C: > "%DEST%\BitLocker_C_Kurtarma_Anahtari.txt" 2>&1
echo [3/4] Registry (SYSTEM / SOFTWARE) kovanlari yedekleniyor...
reg export "HKLM\SYSTEM" "%DEST%\HKLM_SYSTEM.reg" /y >nul 2>&1
reg export "HKLM\SOFTWARE" "%DEST%\HKLM_SOFTWARE.reg" /y >nul 2>&1
echo [4/4] BIOS ve donanim ozeti...
powershell.exe -NoProfile -Command "Get-CimInstance Win32_BIOS | Format-List Manufacturer,SMBIOSBIOSVersion,ReleaseDate,SerialNumber | Out-File -Encoding utf8 '%DEST%\BIOS_Bilgisi.txt'"
echo.
echo TAMAM: %DEST%
echo Bu klasoru dual-boot / BIOS guncellemesi / Ghost Toolbox ince ayari oncesi sakla.
pause

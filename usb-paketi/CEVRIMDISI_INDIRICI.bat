@echo off
chcp 65001 >nul
title CEVRIMDISI SURUCU INDIRICI - USB'yi gercekten doldur
rem Sadece ekleme yapar; mevcut ISO/Yedeklere DOKUNMAZ.
echo.
echo  Bu arac USB'ye GERCEK surucu/runtime dosyalari indirir.
echo  Once KURU KOSU ile ne indirilecegini gor, sonra gercekten indir.
echo.
net session >nul 2>&1
if %errorLevel% neq 0 (
    powershell.exe -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
echo  [1] KURU KOSU  (indirmeden plan + boyut goster)
echo  [2] CEKIRDEK INDIR  (~1.2 GB: DirectX, VC++, 7-Zip, SDIO, LAN/WiFi/chipset/GPU)
echo  [3] HEPSI INDIR  (~3.7 GB: cekirdek + eski VC++ yillari + .NET + Intel Ethernet)
echo  [0] Cikis
echo.
set /p sec=" Secim: "
if "%sec%"=="0" exit /b
set ARG=
if "%sec%"=="1" set ARG=-KuruKosu
if "%sec%"=="2" set ARG=-SadeceCekirdek
if "%sec%"=="3" set ARG=
if "%ARG%"=="" if not "%sec%"=="3" goto :son
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0sablon\Suruculer\scripts\CevrimdisiIndirici.ps1" %ARG%
:son
echo.
pause

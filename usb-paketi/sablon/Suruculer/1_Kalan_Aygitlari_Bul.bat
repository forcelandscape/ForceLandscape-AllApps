@echo off
chcp 65001 >nul
title Kalan / Bilinmeyen Aygitlar (surucusu eksik olanlar)
rem Yonetici gerekmez: yalnizca okur ve rapor yazar.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "$p = Join-Path '%~dp0scripts' 'SurucuEkosistemi.ps1'; . $p; Import-SurucuKatalog -Kok (Split-Path -Parent '%~dp0') | Out-Null; $yol = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Surucu_Raporu.txt'; $t = Write-SurucuRapor -Yol $yol; Write-Host ''; $t"
echo.
echo Rapor: Masaustu\Surucu_Raporu.txt
pause

@echo off
chcp 65001 >nul
title KURULUM MERKEZI
rem USB kokunden de calisir: dogrudan Suruculer\0_KURULUM_MERKEZI.bat acar.
set "KM=%~dp0Suruculer\0_KURULUM_MERKEZI.bat"
if not exist "%KM%" set "KM=%~dp0..\Suruculer\0_KURULUM_MERKEZI.bat"
if not exist "%KM%" (
    echo [HATA] Kurulum Merkezi bulunamadi.
    echo Beklenen: Suruculer\0_KURULUM_MERKEZI.bat
    pause
    exit /b 1
)
call "%KM%"

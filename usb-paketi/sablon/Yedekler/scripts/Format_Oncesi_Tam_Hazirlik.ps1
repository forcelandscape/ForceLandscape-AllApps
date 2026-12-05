$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$usbKok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
while ($true) {
    Clear-Host
    Write-Host "================================================================" -ForegroundColor Cyan
    Write-Host "  FORMAT / CIFT BOOT ONCESI TAM HAZIRLIK MERKEZI (v5)" -ForegroundColor Cyan
    Write-Host "  USB kok: $usbKok" -ForegroundColor DarkGray
    Write-Host "================================================================" -ForegroundColor Cyan
    Write-Host "  [1] Dijital Hayat Yedegi (Wi-Fi, lisans, BitLocker 48 hane, yer imi/eklenti HTML, oyun/uygulama ayarlari)"
    Write-Host "  [2] Ludusavi — Oyun Kayit (Save) Yedegi Al"
    Write-Host "  [3] Acilis (BCD) + BitLocker + Registry Yedegi"
    Write-Host "  [4] Surucu Yedegi Kontrolu (Suruculer\00_Bu_PC_Yedek INF sayisi)"
    Write-Host "  [5] Cift Boot Sihirbazi (bolum kucult / on kontrol)"
    Write-Host "  [9] HEPSINI SIRAYLA CALISTIR (1 -> 2 -> 3 -> 4)"
    Write-Host "  [0] Cikis"
    Write-Host ""
    $s = Read-Host "Secimin"
    switch ($s.Trim()) {
        "1" { & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $usbKok "Format_Oncesi\scripts\Format_Oncesi_Dijital_Hayat_Yedekle.ps1"); pause }
        "2" { & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $usbKok "Format_Sonrasi\scripts\Ludusavi_Baslat.ps1"); pause }
        "3" { & (Join-Path $usbKok "Yedekler\Acilis_BitLocker_Registry_Yedekle_YONETICI.bat") }
        "4" {
            $inf = @(Get-ChildItem -Path (Join-Path $usbKok "Suruculer\00_Bu_PC_Yedek") -Filter "*.inf" -Recurse -ErrorAction SilentlyContinue).Count
            if ($inf -gt 0) { Write-Host "`n[OK] USB'de $inf adet surucu paketi (INF) yedegi mevcut." -ForegroundColor Green }
            else { Write-Host "`n[UYARI] 00_Bu_PC_Yedek bos! Paket icindeki scripts\3_Surucu_Yedekle.bat veya AG_Eksiksiz_Tamamla calistir." -ForegroundColor Yellow }
            pause
        }
        "5" { & (Join-Path $usbKok "Cift_Boot\Cift_Boot_Sihirbazi_YONETICI.bat") }
        "9" {
            & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $usbKok "Format_Oncesi\scripts\Format_Oncesi_Dijital_Hayat_Yedekle.ps1") -Etkilesimsiz
            & powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File (Join-Path $usbKok "Format_Sonrasi\scripts\Ludusavi_Baslat.ps1")
            & (Join-Path $usbKok "Yedekler\Acilis_BitLocker_Registry_Yedekle_YONETICI.bat")
            $inf = @(Get-ChildItem -Path (Join-Path $usbKok "Suruculer\00_Bu_PC_Yedek") -Filter "*.inf" -Recurse -ErrorAction SilentlyContinue).Count
            Write-Host "`nINF surucu yedegi: $inf adet" -ForegroundColor Cyan
            pause
        }
        "0" { exit 0 }
        "" { exit 0 }
        default { Write-Host "Gecersiz secim." -ForegroundColor Yellow; Start-Sleep -Seconds 1 }
    }
}

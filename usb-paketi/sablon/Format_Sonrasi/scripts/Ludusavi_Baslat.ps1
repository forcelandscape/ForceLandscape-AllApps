$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$kok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$exe = Join-Path $kok "Programlar\Tasinabilir\Ludusavi\ludusavi.exe"
if (-not (Test-Path -LiteralPath $exe)) {
    # USB uzerinden kopyalanmissa takili Ventoy USB'sini ara
    foreach ($d in (Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.FileSystemLabel -eq "Ventoy" -and $_.DriveLetter })) {
        $aday = "$($d.DriveLetter):\Programlar\Tasinabilir\Ludusavi\ludusavi.exe"
        if (Test-Path -LiteralPath $aday) { $exe = $aday; $kok = "$($d.DriveLetter):"; break }
    }
}
if (-not (Test-Path -LiteralPath $exe)) {
    Write-Host "[HATA] Ludusavi bulunamadi. Once AG_EKSIKSIZ_TAMAMLA_YONETICI.bat calistirilmali." -ForegroundColor Red
    exit 1
}
$hedef = Join-Path $kok "Yedekler\Oyun_Kayitlari_Ludusavi"
New-Item -ItemType Directory -Path $hedef -Force | Out-Null
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " LUDUSAVI — OYUN KAYIT DOSYALARI (SAVE) YEDEKLEME" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " FORMAT ONCESI:" -ForegroundColor Yellow
Write-Host "   1. Ustteki 'Backup' (Yedekleme) konumunu su klasore ayarla:" -ForegroundColor White
Write-Host "      $hedef" -ForegroundColor Green
Write-Host "   2. 'Preview' ile Steam/Epic/Riot/tek oyunculu oyun save'lerini gor -> 'Back up' de." -ForegroundColor White
Write-Host " FORMAT SONRASI (oyunlari kurduktan sonra):" -ForegroundColor Yellow
Write-Host "   1. 'Restore' sekmesine gec, ayni klasoru sec:" -ForegroundColor White
Write-Host "      $hedef" -ForegroundColor Green
Write-Host "   2. Oyunlar KAPALIYKEN 'Restore' de — kayitlarin geri gelir!" -ForegroundColor White
Write-Host " NOT: Riot/Valorant/LoL cevrimici ayarlari Riot sunucusunda tutulur;" -ForegroundColor DarkGray
Write-Host "      Steam Cloud kapali oyunlar ve emülator kayitlari icin Ludusavi hayat kurtarir." -ForegroundColor DarkGray
Start-Process -FilePath $exe -WorkingDirectory (Split-Path -Parent $exe)

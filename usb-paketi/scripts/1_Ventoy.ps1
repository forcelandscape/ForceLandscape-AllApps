. "$PSScriptRoot\Ortak.ps1"
Write-Baslik "ADIM 1 - Ventoy 1.1.19 Indir, Dogrula ve Ac"

$paketKok = Split-Path -Parent $PSScriptRoot
$indirKlasor = Join-Path $paketKok "indirilenler"
$ciktiKlasor = Join-Path $paketKok "Ventoy_Araci"

$zipYolu = Join-Path $indirKlasor "ventoy-1.1.19-windows.zip"
$url = "https://github.com/ventoy/Ventoy/releases/download/v1.1.19/ventoy-1.1.19-windows.zip"
$hash = "08c5b2ffabcb81da89eb24fc3607842cb58ada3ee67579f16682208aef685b00"

$ok = Get-VerifiedFile -Url $url -OutFile $zipYolu -Sha256 $hash
if (-not $ok) {
    Write-Host "Otomatik indirme basarisiz. Guncel surum sayfasi aciliyor..." -ForegroundColor Red
    Start-Process "https://github.com/ventoy/Ventoy/releases/latest"
    exit 1
}

if (Test-Path $ciktiKlasor) { Remove-Item -LiteralPath $ciktiKlasor -Recurse -Force }
Expand-Archive -LiteralPath $zipYolu -DestinationPath $ciktiKlasor -Force

$exe = Get-ChildItem -Path $ciktiKlasor -Filter "Ventoy2Disk.exe" -Recurse | Select-Object -First 1
if (-not $exe) {
    Write-Host "Ventoy2Disk.exe bulunamadi!" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "VENTOY PENCERESINDE YAPACAKLARIN:" -ForegroundColor Yellow
Write-Host "  1) Device: Dogru USB bellegi sec (ICINDEKI HER SEY SILINIR!)." -ForegroundColor Yellow
Write-Host "  2) Option (Secenek) -> 'Secure Boot Support' kutusunu ISARETLE." -ForegroundColor Yellow
Write-Host "  3) Option -> Partition Style: MBR kalsin (eski BIOS + UEFI uyumlu)." -ForegroundColor Yellow
Write-Host "  4) Install butonuna bas ve iki uyariyi onayla." -ForegroundColor Yellow
Write-Host ""
Write-Host "Islem bitince bu klasore donup '2_USB_Klasorlerini_Kur.bat' calistir." -ForegroundColor Green
Write-Host "(Ikonlu/tema menu ayari icin ayni klasordeki VentoyPlugson.exe hazir cikacaktir.)" -ForegroundColor DarkGray

Start-Process -FilePath $exe.FullName -Verb RunAs

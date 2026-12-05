$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$progDir = Split-Path -Parent $PSScriptRoot
$usbRoot = Split-Path -Parent $progDir
if ((Split-Path -Leaf $usbRoot) -ieq "sablon") {
    foreach ($v in (Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.FileSystemLabel -eq "Ventoy" -and $_.DriveLetter })) {
        $aday = "$($v.DriveLetter):"
        if (Test-Path -LiteralPath (Join-Path $aday "ventoy")) { $usbRoot = $aday; break }
    }
}
$katalog = Get-Content -LiteralPath (Join-Path $progDir "tasinabilir_araclar.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$baslatici = Join-Path $PSScriptRoot "Tasinabilir_Araci_Baslat.ps1"

function Test-AracHazir($a) {
    if ($a.kaynak -eq "special_winutil") {
        return (Test-Path -LiteralPath (Join-Path $usbRoot "Programlar\Tasinabilir\WinUtil\winutil.ps1"))
    }
    if ($a.dest_file) { return (Test-Path -LiteralPath (Join-Path $usbRoot ([string]$a.dest_file -replace "/", "\"))) }
    $dd = Join-Path $usbRoot ([string]$a.dest_dir -replace "/", "\")
    if (-not (Test-Path -LiteralPath $dd)) { return $false }
    return [bool](Get-ChildItem -LiteralPath $dd -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -like $a.exe_glob } | Select-Object -First 1)
}

while ($true) {
    Clear-Host
    Write-Host "======================================================================" -ForegroundColor Cyan
    Write-Host " KURMADAN USB'DEN CALISTIR — TASINABILIR ARACLAR (Windows)" -ForegroundColor Cyan
    Write-Host " Hedef: $usbRoot  |  Komut yazmana gerek yok: sadece numara yaz + ENTER" -ForegroundColor Cyan
    Write-Host " [AK] = Acik Kaynak   [U]  = Ucretsiz (kapali kaynak)   [Y] = Yonetici ister" -ForegroundColor DarkGray
    Write-Host "======================================================================" -ForegroundColor Cyan
    foreach ($a in ($katalog.windows | Sort-Object order)) {
        $hazir = Test-AracHazir $a
        $durum = if ($hazir) { "[USB'DE HAZIR]" } else { "[TIKLA-INDIR]" }
        $dRenk = if ($hazir) { "Green" } else { "Yellow" }
        $lk = if ($a.lisans -eq "ACIK KAYNAK") { "AK" } else { "U " }
        $ad = if ($a.yonetici_gerekli) { "Y" } else { " " }
        Write-Host (" [{0,-2}] " -f $a.order) -NoNewline -ForegroundColor White
        Write-Host ("{0} " -f $durum) -NoNewline -ForegroundColor $dRenk
        Write-Host ("[{0}][{1}] " -f $lk, $ad) -NoNewline -ForegroundColor $(if ($lk -eq "AK") { "Cyan" } else { "DarkGray" })
        Write-Host $a.tr_ad -ForegroundColor White
        Write-Host ("       -> " + $a.ne_ise_yarar) -ForegroundColor Gray
    }
    Write-Host ""
    Write-Host " [T] Eksik olan TUM tasınabilirleri indir + dogrula" -ForegroundColor Cyan
    Write-Host " [R] Aciklamali rehberi Not Defteri'nde ac   [K] Tasinabilir klasorunu ac" -ForegroundColor Gray
    Write-Host " [0] Geri / Cikis" -ForegroundColor Gray
    $sec = (Read-Host "`n Secimin").Trim()
    if ($sec -eq "0" -or $sec -eq "") { break }
    if ($sec -ieq "T") {
        foreach ($a in ($katalog.windows | Sort-Object order)) {
            if (-not (Test-AracHazir $a)) {
                Write-Host "`n>>> Indiriliyor: $($a.tr_ad)" -ForegroundColor Cyan
                & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $baslatici -AracId $a.id -SadeceIndir -EtkilesimsizIndir
            }
        }
        Write-Host "`nTamamlandi. Devam icin Enter..." -ForegroundColor Green
        [void](Read-Host)
        continue
    }
    if ($sec -ieq "R") {
        $reh = Join-Path $progDir "TASINABILIR_ARACLAR_NE_ISE_YARAR.txt"
        if (Test-Path -LiteralPath $reh) { Start-Process notepad.exe -ArgumentList "`"$reh`"" }
        continue
    }
    if ($sec -ieq "K") {
        Start-Process explorer.exe -ArgumentList (Join-Path $usbRoot "Programlar\Tasinabilir")
        continue
    }
    $n = 0
    if ([int]::TryParse($sec, [ref]$n)) {
        $secili = $katalog.windows | Where-Object { $_.order -eq $n } | Select-Object -First 1
        if ($secili) {
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $baslatici -AracId $secili.id
            if ($LASTEXITCODE -eq 1) { Write-Host "Devam icin Enter..."; [void](Read-Host) }
        }
    }
}

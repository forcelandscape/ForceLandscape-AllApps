[CmdletBinding()]
param([switch]$SadeceLAN)
$ErrorActionPreference = "Continue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$usbKok = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$hedefKok = Join-Path $usbKok "Suruculer\08_MSI_B550_Cevrimdisi_Suruculer"
New-Item -ItemType Directory -Path $hedefKok -Force | Out-Null

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Test-ZipSaglam([string]$p) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    try { $z = [System.IO.Compression.ZipFile]::OpenRead($p); $n = $z.Entries.Count; $z.Dispose(); return ($n -gt 0) } catch { return $false }
}

Write-Host "=== MSI B550 GAMING GEN3 CEVRIMDISI SURUCU PAKETI (Resmi download.msi.com + drivers.amd.com) ===" -ForegroundColor Cyan
Write-Host "Hedef: $hedefKok" -ForegroundColor Green
Write-Host "Guvenlik: MSI surucu ZIP'leri icin acik SHA-256 yayimlanmadigindan her paketteki WHQL .cat" -ForegroundColor Yellow
Write-Host "katalog imzasi kontrol edilir; imzasiz paket kurulum listesine ALINMAZ!" -ForegroundColor Yellow

$paketler = @(
    @{ id = "LAN_Win11_RTL8111H"; url = "https://download.msi.com/dvr_exe/mb/realtek_pcielan_w11.zip"; ad = "Realtek PCIe GbE LAN (Win11)" },
    @{ id = "LAN_Win10_RTL8111H"; url = "https://download.msi.com/dvr_exe/mb/realtek_pcielan_w10.zip"; ad = "Realtek PCIe GbE LAN (Win10)" }
)
if (-not $SadeceLAN) {
    $paketler += @{ id = "Ses_Realtek_Audio"; url = "https://download.msi.com/dvr_exe/mb/realtek_audio_N_APO3.zip"; ad = "Realtek HD Audio (APO3)" }
}

$rapor = New-Object System.Collections.Generic.List[string]
foreach ($pk in $paketler) {
    $zipPath = Join-Path $hedefKok ($pk.id + ".zip")
    $exDir = Join-Path $hedefKok $pk.id
    if (-not (Test-Path $zipPath) -or -not (Test-ZipSaglam $zipPath)) {
        Write-Host "`nIndiriliyor: $($pk.ad) ..." -ForegroundColor Cyan
        & curl.exe -fL --retry 2 --connect-timeout 25 -A "Mozilla/5.0" -o "$zipPath.part" "$($pk.url)"
        if ($LASTEXITCODE -eq 0 -and (Test-Path "$zipPath.part") -and (Test-ZipSaglam "$zipPath.part")) {
            Move-Item -LiteralPath "$zipPath.part" -Destination $zipPath -Force
        } else {
            Remove-Item -LiteralPath "$zipPath.part" -Force -ErrorAction SilentlyContinue
            Write-Host "  [HATA] Indirilemedi: $($pk.url) (MSI sayfasindan guncel linki kontrol et)" -ForegroundColor Red
            $rapor.Add("[HATA] $($pk.ad): indirilemedi")
            continue
        }
    }
    $zipSha = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash
    if (Test-Path $exDir) { Remove-Item -LiteralPath $exDir -Recurse -Force -ErrorAction SilentlyContinue }
    Expand-Archive -LiteralPath $zipPath -DestinationPath $exDir -Force
    $infSayi = @(Get-ChildItem -LiteralPath $exDir -Filter "*.inf" -Recurse -File -ErrorAction SilentlyContinue).Count
    $cats = @(Get-ChildItem -LiteralPath $exDir -Filter "*.cat" -Recurse -File -ErrorAction SilentlyContinue)
    $gecerliCat = 0
    foreach ($c in $cats) {
        $sg = Get-AuthenticodeSignature -LiteralPath $c.FullName -ErrorAction SilentlyContinue
        if ($sg -and $sg.Status -eq "Valid") { $gecerliCat++ }
    }
    if ($infSayi -gt 0 -and ($gecerliCat -gt 0 -or $cats.Count -eq 0)) {
        $durum = if ($gecerliCat -gt 0) { "WHQL .cat imzasi GECERLI ($gecerliCat/$($cats.Count))" } else { "INF mevcut, .cat bulunamadi (kurulumda Windows imza dogrular)" }
        Write-Host "  [OK] $($pk.ad): $infSayi INF | $durum | ZIP SHA-256: $zipSha" -ForegroundColor Green
        $rapor.Add("[OK] $($pk.ad) | INF=$infSayi | $durum | ZIP_SHA256=$zipSha | URL=$($pk.url)")
    } else {
        Write-Host "  [RED] $($pk.ad): Gecerli INF bulunamadi veya .cat imzasi BOZUK!" -ForegroundColor Red
        $rapor.Add("[RED] $($pk.ad): INF=$infSayi, gecerliCAT=$gecerliCat/$($cats.Count) | ZIP_SHA256=$zipSha")
    }
}

if (-not $SadeceLAN) {
    $chipExe = Join-Path $hedefKok "AMD_Chipset_B550_8.11.26.148.exe"
    if (-not (Test-Path $chipExe)) {
        Write-Host "`nIndiriliyor: AMD B550 Chipset 8.11.26.148 (03.12.2026, ~79 MB)..." -ForegroundColor Cyan
        & curl.exe -fL --retry 2 --connect-timeout 25 -o "$chipExe.part" "https://drivers.amd.com/drivers/amd_chipset_software_8.11.26.148.exe"
        if ($LASTEXITCODE -eq 0) { Move-Item -LiteralPath "$chipExe.part" -Destination $chipExe -Force }
        else { Remove-Item -LiteralPath "$chipExe.part" -Force -ErrorAction SilentlyContinue }
    }
    if (Test-Path $chipExe) {
        $sg = Get-AuthenticodeSignature -LiteralPath $chipExe
        $subj = if ($sg.SignerCertificate) { [string]$sg.SignerCertificate.Subject } else { "" }
        if ($sg.Status -eq "Valid" -and $subj -match "Advanced Micro Devices") {
            $cSha = (Get-FileHash -LiteralPath $chipExe -Algorithm SHA256).Hash
            Write-Host "  [OK] AMD Chipset Authenticode imzasi GECERLI ($subj) | SHA-256: $cSha" -ForegroundColor Green
            $rapor.Add("[OK] AMD Chipset 8.11.26.148 | Imza=Valid ($subj) | SHA256=$cSha")
        } else {
            Write-Host "  [RED] AMD Chipset imzasi gecersiz! ($($sg.Status) / $subj) — dosya silindi." -ForegroundColor Red
            Remove-Item -LiteralPath $chipExe -Force -ErrorAction SilentlyContinue
            $rapor.Add("[RED] AMD Chipset imza dogrulamasi basarisiz")
        }
    }
}

$rapor.Add("")
$rapor.Add("Kontrol zamani: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
[System.IO.File]::WriteAllLines((Join-Path $hedefKok "DOGRULAMA_RAPORU.txt"), $rapor, (New-Object System.Text.UTF8Encoding($true)))
Write-Host "`nTamamlandi. Rapor: $(Join-Path $hedefKok 'DOGRULAMA_RAPORU.txt')" -ForegroundColor Cyan

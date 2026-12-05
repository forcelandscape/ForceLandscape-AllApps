. "$PSScriptRoot\Ortak.ps1"
Write-Baslik "ADIM 4 - ISO ve Programlari Otomatik Indir (SHA-256 Dogrulamali)"

$usb = Get-USBDrive
if (-not $usb) { exit 1 }

$isoDir = Join-Path $usb "ISO"
$progDir = Join-Path $usb "Programlar\Kurulumlar"
$sdioDir = Join-Path $usb "Suruculer\06_SDIO_Offline"
New-Item -ItemType Directory -Path $isoDir -Force | Out-Null
New-Item -ItemType Directory -Path $progDir -Force | Out-Null

Write-Host ""
Write-Host "Neler hazirlansin? (Virgulle secebilirsin, ornek: 1,2,3,6 veya 9=hepsi)" -ForegroundColor Yellow
Write-Host "  [1] Mevcut Ghost Win10/Win11 arsivimi/ISO'mu sec -> RESMI MD5 dogrulamali ISO klasorune koy"
Write-Host "  [2] Linux Mint 22.3 Cinnamon indir (~2.9 GB) + SHA-256 dogrula"
Write-Host "  [3] Hiren's BootCD PE v1.0.8 indir (~3.06 GB) + SHA-256 dogrula"
Write-Host "  [4] Rescuezilla 2.6.2 indir (~1.3 GB) + SHA-256 dogrula"
Write-Host "  [5] GParted Live 1.8.1-6 indir (~687 MB) + SHA-256 dogrula"
Write-Host "  [6] 7-Zip 26.06 (guncel, guvenli) indir -> Programlar\Kurulumlar"
Write-Host "  [7] Snappy Driver Installer Origin (SDIO 2.0.8) indir -> Suruculer\06_SDIO_Offline"
Write-Host "  [8] Resmi Windows 10 / 11 ISO sayfalarini tarayicida ac"
Write-Host "  [10] netboot.xyz 3.0.3 (normal + Secure Boot, toplam ~6.6 MB) indir -> ISO"
Write-Host "  [11] v5.1 Tasinabilir Arac Seti (24 paket: Win + Linux + Android) + MSI B550 Cevrimdisi Suruculer"
Write-Host "  [9] HEPSINI HAZIRLA (1-7 + 10 + 11)"
Write-Host "  [0] Cikis"
$secim = Read-Host "Secimin"

if ($secim -eq "0") { exit 0 }
if ($secim -eq "9") { $liste = @("1","2","3","4","5","6","7","10","11") }
else { $liste = $secim -split ',' | ForEach-Object { $_.Trim() } }

$sonuclar = @()

foreach ($s in $liste) {
    switch ($s) {
        "1" {
            $hangi = Read-Host "Hangisi? [10] Ghost Win10 / [11] Ghost Win11 24H2 (Enter = 11)"
            if ($hangi -ne "10") { $hangi = "11" }
            Add-Type -AssemblyName System.Windows.Forms
            $ofd = New-Object System.Windows.Forms.OpenFileDialog
            $ofd.Title = "Ghost Windows $hangi arsivini (.7z/.rar/.WPE64) veya cikarilmis ISO dosyasini sec"
            $ofd.Filter = "Arsiv veya ISO (*.iso;*.7z;*.rar;*WPE64)|*.iso;*.7z;*.rar;*WPE64|Tum dosyalar (*.*)|*.*"
            if ($ofd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
                $pk = Split-Path -Parent $PSScriptRoot
                $stg = Join-Path $pk "indirilenler\_stage_4indir"
                $cch = Join-Path $pk "indirilenler\_cache_4indir"
                New-Item -ItemType Directory -Path $stg, $cch -Force | Out-Null
                $z7exe = Join-Path $usb "Programlar\7-Zip_Portable\x64\7za.exe"
                if (-not (Test-Path $z7exe)) { $z7exe = Join-Path $usb "Programlar\7-Zip_Portable\7za.exe" }
                if (-not (Test-Path $z7exe) -and (Test-Path "C:\Program Files\7-Zip\7z.exe")) { $z7exe = "C:\Program Files\7-Zip\7z.exe" }
                if (-not (Test-Path $z7exe)) {
                    $zr = Join-Path $cch "7zr.exe"; $ex7 = Join-Path $cch "7z2606-extra.7z"
                    $mAna = Get-Content -LiteralPath (Join-Path $pk "manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ((Get-VerifiedFile -Url $mAna.tools.seven_zr.urls[0] -OutFile $zr -Sha256 $mAna.tools.seven_zr.sha256) -and
                        (Get-VerifiedFile -Url $mAna.tools.seven_extra.urls[0] -OutFile $ex7 -Sha256 $mAna.tools.seven_extra.sha256)) {
                        & $zr x "$ex7" "-o$cch\7zex" -y | Out-Null
                        $z7exe = Join-Path $cch "7zex\x64\7za.exe"
                    }
                }
                if ($hangi -eq "10") {
                    $rs = (Get-Content -LiteralPath (Join-Path $pk "manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json).ghost_spectre_win10
                    $tIso = Join-Path $isoDir "Ghost_Win10.iso"; $tag = "Ghost_Win10"
                } else {
                    $rs = (Get-Content -LiteralPath (Join-Path $pk "v4_manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json).ghost_spectre_win11
                    $tIso = Join-Path $isoDir "Ghost_Win11.iso"; $tag = "Ghost_Win11"
                }
                $gr = Install-GhostFromSources -Tag $tag -ReleaseSet $rs -TargetIso $tIso -SevenZipExe $z7exe -StageDir $stg -CacheDir $cch -ExplicitPath $ofd.FileName
                if ($gr) { $sonuclar += "[OK] $tag dogrulandi ($($gr.release)) -> $tIso" }
                else { $sonuclar += "[HATA] $tag resmi MD5/SHA-256 dogrulamasini gecemedi; USB'ye yazilmadi." }
            } else {
                $sonuclar += "[ATLANDI] Ghost dosyasi secilmedi"
            }
        }
        "2" {
            $ok = Get-VerifiedFile -Url "https://pub.linuxmint.io/stable/22.3/linuxmint-22.3-cinnamon-64bit.iso" `
                -FallbackUrl "https://mirrors.kernel.org/linuxmint/stable/22.3/linuxmint-22.3-cinnamon-64bit.iso" `
                -OutFile (Join-Path $isoDir "LinuxMint_22.3.iso") `
                -Sha256 "a081ab202cfda17f6924128dbd2de8b63518ac0531bcfe3f1a1b88097c459bd4"
            if ($ok) { $sonuclar += "[OK] Linux Mint 22.3" } else { $sonuclar += "[HATA] Linux Mint 22.3" }
        }
        "3" {
            $ok = Get-VerifiedFile -Url "https://www.hirensbootcd.org/files/HBCD_PE_x64.iso" `
                -OutFile (Join-Path $isoDir "HBCD_PE_x64.iso") `
                -Sha256 "8c4c670c9c84d6c4b5a9c32e0aa5a55d8c23de851d259207d54679ea774c2498"
            if ($ok) { $sonuclar += "[OK] Hiren's BootCD PE" } else { $sonuclar += "[HATA] Hiren's BootCD PE" }
        }
        "4" {
            $ok = Get-VerifiedFile -Url "https://github.com/rescuezilla/rescuezilla/releases/download/2.6.2/rescuezilla-2.6.2-64bit.resolute.iso" `
                -OutFile (Join-Path $isoDir "rescuezilla-2.6.2-64bit.resolute.iso") `
                -Sha256 "20dfdad31d3da56b8dd3978159721f19071916f65e123003a850fdecec85ae3f"
            if ($ok) { $sonuclar += "[OK] Rescuezilla 2.6.2" } else { $sonuclar += "[HATA] Rescuezilla 2.6.2" }
        }
        "5" {
            $ok = Get-VerifiedFile -Url "https://downloads.sourceforge.net/project/gparted/gparted-live-stable/1.8.1-6/gparted-live-1.8.1-6-amd64.iso" `
                -OutFile (Join-Path $isoDir "gparted-live-1.8.1-6-amd64.iso") `
                -Sha256 "d789c38779f0d6f7026c12f44c2c52a04f66e28a1aea7d51f3045ad1bbf28411"
            if ($ok) { $sonuclar += "[OK] GParted Live 1.8.1-6" } else { $sonuclar += "[HATA] GParted Live 1.8.1-6" }
        }
        "6" {
            $ok = Get-VerifiedFile -Url "https://github.com/ip7z/7zip/releases/download/26.06/7z2606-x64.exe" `
                -OutFile (Join-Path $progDir "7z2606-x64.exe") `
                -Sha256 "9b697f65ecc2d9b0152f5ee96d72dde522a7827690349d9307935dacf40f42ec"
            if ($ok) { $sonuclar += "[OK] 7-Zip 26.06" } else { $sonuclar += "[HATA] 7-Zip 26.06" }
        }
        "7" {
            $paketKok = Split-Path -Parent $PSScriptRoot
            $sdioZip = Join-Path $paketKok "indirilenler\SDIO_2.0.8.891.zip"
            $ok = Get-VerifiedFile -Url "https://www.glenn.delahoy.com/downloads/sdio/SDIO_2.0.8.891.zip" -OutFile $sdioZip
            if ($ok) {
                try {
                    if (Test-Path $sdioDir) { Remove-Item -LiteralPath $sdioDir -Recurse -Force }
                    Expand-Archive -LiteralPath $sdioZip -DestinationPath $sdioDir -Force
                    $sonuclar += "[OK] SDIO 2.0.8 cikarildi (ilk acilista sadece Network/LAN-WiFi paketini sec!)"
                    Write-Host "  [OK] SDIO cikarildi: $sdioDir" -ForegroundColor Green
                } catch {
                    $sonuclar += "[HATA] SDIO zip acilamadi"
                    Write-Host "  [HATA] ZIP gecersiz veya bozuk indi." -ForegroundColor Red
                }
            } else { $sonuclar += "[HATA] SDIO indirilemedi" }
        }
        "10" {
            $v5m = Get-Content -LiteralPath (Join-Path (Split-Path -Parent $PSScriptRoot) "v5_manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
            $nb = $v5m.boot_isos.netboot_xyz
            $o1 = Get-VerifiedFile -Url $nb.urls[0] -OutFile (Join-Path $isoDir "netboot.xyz.iso") -Sha256 $nb.sha256
            $o2 = Get-VerifiedFile -Url $nb.secure_boot_variant.urls[0] -OutFile (Join-Path $isoDir "netboot.xyz-sb.iso") -Sha256 $nb.secure_boot_variant.sha256
            if ($o1 -and $o2) { $sonuclar += "[OK] netboot.xyz + Secure Boot surumu" } else { $sonuclar += "[HATA] netboot.xyz" }
        }
        "11" {
            $pk = Split-Path -Parent $PSScriptRoot
            Write-Host "v5 tasinabilir araclar + MSI B550 cevrimdisi suruculer icin AG_Eksiksiz_Tamamla (ISO indirmelerini atlayarak) calistiriliyor..." -ForegroundColor Cyan
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "AG_Eksiksiz_Tamamla.ps1") -UsbDrive $usb.TrimEnd(":", "\") -SkipOfficialWin10 -SkipOfficialWin11 -SkipGhostWin10 -SkipGhostWin11 -SkipBiosZip
            if ($LASTEXITCODE -eq 0) { $sonuclar += "[OK] v5 tasinabilir arac seti" } else { $sonuclar += "[UYARI] Bazi v5 araclari indirilemedi (rapora bak)" }
            $msiBat = Join-Path $usb "Suruculer\5_MSI_B550_Cevrimdisi_Suruculer_Indir_YONETICI.bat"
            if (Test-Path $msiBat) {
                $msiSec = Read-Host "MSI B550 cevrimdisi LAN/Ses/AMD Chipset suruculeri de indirilsin mi? (E/h)"
                if ($msiSec -ine "h") {
                    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $usb "Suruculer\scripts\MSI_B550_Cevrimdisi_Suruculer.ps1")
                    $sonuclar += "[OK] MSI B550 cevrimdisi suruculer kontrol edildi"
                }
            }
        }
        "8" {
            Start-Process "https://www.microsoft.com/tr-tr/software-download/windows10"
            Start-Process "https://www.microsoft.com/tr-tr/software-download/windows11"
            Write-Host "Windows resmi sayfalari acildi. Indirirsen Win11 dosyasini 'Win11_TR.iso' adiyla ISO klasorune at." -ForegroundColor Cyan
        }
        default {
            Write-Host "Bilinmeyen secim atlandi: $s" -ForegroundColor DarkYellow
        }
    }
}

# Bos alan ve ozet
Write-Baslik "ISLEM OZETI"
foreach ($satir in $sonuclar) { Write-Host "  $satir" }

try {
    $drives = Get-PSDrive -Name $usb.TrimEnd(':') -ErrorAction Stop
    $bosGB = [math]::Round($drives.Free / 1GB, 2)
    Write-Host ""
    Write-Host "USB'de kalan bos alan: $bosGB GB" -ForegroundColor Cyan
    if ($bosGB -lt 2) {
        Write-Host "UYARI: Bos alan cok az! Gerekirse kullanmadigin ISO'yu cikar." -ForegroundColor Red
    }
} catch {}

Write-Host ""
Write-Host "TEST: Bilgisayari USB'den ('UEFI: <USB adi>') baslat. Ventoy menusu gelince" -ForegroundColor Yellow
Write-Host "F5 -> Tools -> Check plugin json configuration hatasizsa USB kullanima hazir!" -ForegroundColor Yellow

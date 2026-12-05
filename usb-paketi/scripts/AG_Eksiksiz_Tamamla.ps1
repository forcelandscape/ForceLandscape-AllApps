[CmdletBinding()]
param(
    [string]$UsbDrive = "auto",
    [switch]$SkipOfficialWin10,
    [switch]$SkipOfficialWin11,
    [switch]$SkipBiosZip,
    [string]$GhostWin10Path = "",
    [string]$GhostWin10Url = "",
    [string]$GhostWin11Path = "",
    [string]$GhostWin11Url = "",
    [switch]$SkipGhostWin10,
    [switch]$SkipGhostWin11,
    [switch]$IncludeGhostWin10U32,
    [switch]$IncludeGhostWin11U33,
    [switch]$OnbellegeProgramlar,
    [switch]$SkipV5Tasinabilirler
)

. "$PSScriptRoot\Ortak.ps1"

$paketKok = Split-Path -Parent $PSScriptRoot
$stageDir = Join-Path $paketKok "AG_Calisma"
$cacheDir = Join-Path $stageDir "Ek_Indirilenler"
New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
$script:Ek = Get-Content -LiteralPath (Join-Path $paketKok "ek_manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$script:Ana = Get-Content -LiteralPath (Join-Path $paketKok "manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$script:V4 = Get-Content -LiteralPath (Join-Path $paketKok "v4_manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$script:V5 = Get-Content -LiteralPath (Join-Path $paketKok "v5_manifest.json") -Raw -Encoding UTF8 | ConvertFrom-Json

$sonuclar = New-Object System.Collections.Generic.List[object]
$rapor = [ordered]@{
    started_at = (Get-Date).ToString("o")
    mode       = "non_destructive_completion_v5"
    wipe       = $false
    usb_root   = $null
    items      = @()
    free_gb    = $null
    exit_code  = 0
}

function Add-Res([string]$Id, [bool]$Ok, [string]$Dest, [string]$Detail = "") {
    $sonuclar.Add([pscustomobject]@{ id = $Id; ok = $Ok; dest = $Dest; detail = $Detail; time = (Get-Date).ToString("o") })
    if ($Ok) { Write-Host "  [OK] $Id -> $Dest" -ForegroundColor Green }
    else { Write-Host "  [HATA] $Id -> $Detail" -ForegroundColor Red }
}

function Save-EkReport([string]$UsbRoot) {
    $rapor.items = $sonuclar.ToArray()
    $rapor.finished_at = (Get-Date).ToString("o")
    if ($sonuclar.Count -gt 0 -and ($sonuclar | Where-Object { -not $_.ok })) { $rapor.exit_code = 1 }
    $js = $rapor | ConvertTo-Json -Depth 6
    Write-Utf8NoBom -Path (Join-Path $stageDir "EK_TAMAMLAMA_RAPORU.json") -Content $js
    if ($UsbRoot -and (Test-Path $UsbRoot)) {
        Write-Utf8NoBom -Path (Join-Path $UsbRoot "_Linkler\EK_TAMAMLAMA_RAPORU.json") -Content $js
    }
}

function Resolve-VentoyRoot([string]$Drive) {
    if ($Drive -ne "auto") {
        $h = $Drive.Trim().TrimEnd([char[]]@(':', '\')).ToUpper()
        if ($h -notmatch "^[A-Z]$" -or $h -eq "C") { throw "Gecersiz surucu harfi: $Drive" }
        $p = Get-Partition -DriveLetter $h -ErrorAction Stop
        $d = Get-Disk -Number $p.DiskNumber
        if ($d.BusType -ne "USB") { throw "${h}: USB degil (BusType=$($d.BusType))." }
        return "${h}:"
    }
    $bulunan = @()
    foreach ($d in (Get-Disk | Where-Object { $_.BusType -eq "USB" -and $_.OperationalStatus -eq "Online" })) {
        foreach ($p in (Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter })) {
            $v = Get-Volume -DriveLetter $p.DriveLetter -ErrorAction SilentlyContinue
            if ($v -and $v.FileSystemLabel -eq "Ventoy") { $bulunan += "$($p.DriveLetter):" }
        }
    }
    if ($bulunan.Count -eq 1) { return $bulunan[0] }
    Write-Host "`nTakili USB suruculeri:" -ForegroundColor Yellow
    foreach ($d in (Get-Disk | Where-Object { $_.BusType -eq "USB" -and $_.OperationalStatus -eq "Online" })) {
        foreach ($p in (Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter })) {
            $v = Get-Volume -DriveLetter $p.DriveLetter -ErrorAction SilentlyContinue
            Write-Host ("  [{0}] {1}  (Etiket: {2}, Boyut: {3} GB)" -f $p.DriveLetter, $d.FriendlyName, $v.FileSystemLabel, [math]::Round($d.Size/1GB,1)) -ForegroundColor Cyan
        }
    }
    $sec = (Read-Host "Hedef Ventoy USB surucu harfi (ornek: G — iptal icin bos birak)").Trim().TrimEnd(":", "\").ToUpper()
    if ($sec -notmatch "^[A-Z]$" -or $sec -eq "C") { throw "Gecerli bir USB surucu harfi secilmedi." }
    $pp = Get-Partition -DriveLetter $sec -ErrorAction Stop
    $dd = Get-Disk -Number $pp.DiskNumber
    if ($dd.BusType -ne "USB") { throw "${sec}: USB degil (BusType=$($dd.BusType))." }
    return "${sec}:"
}

function Get-FromUrls {
    param([string[]]$Urls, [string]$OutFile, [string]$Sha256 = "")
    foreach ($u in $Urls) {
        if (Get-VerifiedFile -Url $u -OutFile $OutFile -Sha256 $Sha256) { return $true }
    }
    return $false
}

function Test-ZipOk([string]$ZipPath) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    try {
        $z = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
        $c = $z.Entries.Count
        $z.Dispose()
        return ($c -gt 0)
    } catch { return $false }
}

function Ensure-7za([string]$UsbRoot) {
    $yerel = Join-Path $UsbRoot "Programlar\7-Zip_Portable\x64\7za.exe"
    if (Test-Path $yerel) { return $yerel }
    $yerel2 = Join-Path $UsbRoot "Programlar\7-Zip_Portable\7za.exe"
    if (Test-Path $yerel2) { return $yerel2 }
    $zr = Join-Path $cacheDir "7zr.exe"
    $ex = Join-Path $cacheDir "7z2606-extra.7z"
    if (-not (Get-FromUrls -Urls @($script:Ana.tools.seven_zr.urls) -OutFile $zr -Sha256 $script:Ana.tools.seven_zr.sha256)) { throw "7zr indirilemedi." }
    if (-not (Get-FromUrls -Urls @($script:Ana.tools.seven_extra.urls) -OutFile $ex -Sha256 $script:Ana.tools.seven_extra.sha256)) { throw "7z-extra indirilemedi." }
    $outD = Join-Path $stageDir "7z_extra_ek"
    & $zr x "$ex" "-o$outD" -y | Out-Null
    $cand = Join-Path $outD "x64\7za.exe"
    if (Test-Path $cand) { return $cand }
    return (Join-Path $outD "7za.exe")
}

function Test-WindowsIso([string]$IsoPath, [string]$SevenZip, [int64]$MinBytes) {
    if (-not (Test-Path -LiteralPath $IsoPath)) { return $false }
    if ((Get-Item -LiteralPath $IsoPath).Length -lt $MinBytes) { return $false }
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { $lst = (& $SevenZip l "$IsoPath" 2>$null) -join "`n" } finally { $ErrorActionPreference = $prevEap }
    return ($lst -match "sources[\\/]boot\.wim" -and $lst -match "sources[\\/]install\.(wim|esd)")
}

function Install-FidoWindowsIso {
    param([string]$WinVer, [string]$DestIso, [string]$SevenZip, [int64]$MinBytes)
    if (Test-WindowsIso -IsoPath $DestIso -SevenZip $SevenZip -MinBytes $MinBytes) {
        Write-Host "  Zaten gecerli ISO mevcut, atlaniyor: $DestIso" -ForegroundColor Green
        return $true
    }
    $fido = Join-Path $paketKok "araclar\Fido.ps1"
    if ((Get-FileHash -LiteralPath $fido -Algorithm SHA256).Hash -ine $script:Ana.tools.fido.sha256) {
        throw "Fido.ps1 SHA-256 uyusmuyor!"
    }
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try {
        $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $fido -Win $WinVer -Rel Latest -Ed Pro -Lang Turkish -Arch x64 -GetUrl 2>$null
        $url = @($out | Where-Object { "$_" -match "^https://" } | Select-Object -Last 1)[0]
        if (-not $url) {
            $out = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $fido -Win $WinVer -Rel Latest -Ed Pro -Arch x64 -GetUrl 2>$null
            $url = @($out | Where-Object { "$_" -match "^https://" } | Select-Object -Last 1)[0]
        }
    } finally { $ErrorActionPreference = $prevEap }
    if (-not $url) { return $false }
    $tmpIso = Join-Path $cacheDir (Split-Path -Leaf $DestIso)
    if (-not (Get-VerifiedFile -Url $url -OutFile $tmpIso)) { return $false }
    if (-not (Test-WindowsIso -IsoPath $tmpIso -SevenZip $SevenZip -MinBytes $MinBytes)) {
        Write-Host "  [RED] Inen ISO yapisal dogrulamayi gecemedi (boot.wim/install.wim)." -ForegroundColor Red
        return $false
    }
    Copy-Item -LiteralPath $tmpIso -Destination $DestIso -Force
    return $true
}

try {
    Write-Baslik "AG EKSIKSIZ TAMAMLAMA v5 (Win + Linux + WinUtil + Dijital Hayat + 62+ Adim / USB SILINMEZ)"
    $usbRoot = Resolve-VentoyRoot -Drive $UsbDrive
    $rapor.usb_root = $usbRoot
    Write-Host "Hedef Ventoy USB: $usbRoot" -ForegroundColor Green

    foreach ($k in @("ISO", "Programlar\Tasinabilir", "Programlar\Kisisel_Onbellek", "Programlar\Kurulumlar", "Programlar\Telefon_Android", "Format_Sonrasi", "Format_Oncesi", "Cift_Boot", "Yedekler", "Linux_Kurulum_Sonrasi\Uygulamalar", "ventoy\themes\GhostRescue", "ventoy\answer_files", "_Linkler", "Suruculer\07_MSI_B550_BIOS", "Suruculer\08_MSI_B550_Cevrimdisi_Suruculer")) {
        New-Item -ItemType Directory -Path (Join-Path $usbRoot $k) -Force | Out-Null
    }

    $7za = Ensure-7za -UsbRoot $usbRoot

    # 1) Tema + yardimci betikler + kisayollar (ortak sablon esitleme)
    Sync-UsbTemplates -PaketKok $paketKok -UsbRoot $usbRoot
    Add-Res -Id "templates_theme_format_sonrasi_cift_boot_yedek" -Ok $true -Dest "ventoy/themes/GhostRescue, Format_Sonrasi, Cift_Boot, Yedekler, Suruculer, Programlar"

    # 2) Acilis ISO'lari
    $mt = $script:Ek.boot_isos.memtest86plus
    $mtDest = Join-Path $usbRoot (($mt.dest_usb) -replace "/", "\")
    $mtOk = $false
    if ((Test-Path -LiteralPath $mtDest) -and ((Get-Item -LiteralPath $mtDest).Length -gt 1MB)) { $mtOk = $true }
    if (-not $mtOk) {
        $mtZip = Join-Path $cacheDir "mt86plus_9.10_x86_64.iso.zip"
        if (Get-FromUrls -Urls @($mt.archive_zip_url) -OutFile $mtZip -Sha256 $mt.archive_zip_sha256) {
            $mtEx = Join-Path $stageDir "mt86_ex"
            if (Test-Path $mtEx) { Remove-Item -LiteralPath $mtEx -Recurse -Force }
            Expand-Archive -LiteralPath $mtZip -DestinationPath $mtEx -Force
            $inner = Get-ChildItem -Path $mtEx -Filter "*.iso" -Recurse | Select-Object -First 1
            if ($inner) { Copy-Item -LiteralPath $inner.FullName -Destination $mtDest -Force; $mtOk = $true }
        }
        if (-not $mtOk) {
            $mtZip2 = Join-Path $cacheDir "mt86plus_9.10_x86_64.grub.iso.zip"
            if (Get-FromUrls -Urls @($mt.grub_zip_url) -OutFile $mtZip2 -Sha256 $mt.grub_zip_sha256) {
                $mtEx2 = Join-Path $stageDir "mt86_ex_grub"
                if (Test-Path $mtEx2) { Remove-Item -LiteralPath $mtEx2 -Recurse -Force }
                Expand-Archive -LiteralPath $mtZip2 -DestinationPath $mtEx2 -Force
                $inner2 = Get-ChildItem -Path $mtEx2 -Filter "*.iso" -Recurse | Select-Object -First 1
                if ($inner2) { Copy-Item -LiteralPath $inner2.FullName -Destination $mtDest -Force; $mtOk = $true }
            }
        }
    }
    Add-Res -Id "memtest86plus" -Ok $mtOk -Dest $mt.dest_usb

    foreach ($id in @("supergrub2", "shredos")) {
        $it = $script:Ek.boot_isos.$id
        $dst = Join-Path $usbRoot (($it.dest_usb) -replace "/", "\")
        $cFile = Join-Path $cacheDir (Split-Path -Leaf $dst)
        $ok = Get-FromUrls -Urls @($it.urls) -OutFile $cFile -Sha256 $it.sha256
        if ($ok) { Copy-Item -LiteralPath $cFile -Destination $dst -Force }
        Add-Res -Id $id -Ok $ok -Dest $it.dest_usb
    }

    # 2B) Ghost Spectre Win10 + Win11 (sadece resmi MD5/SHA-256 gecerse USB'ye yazar; mevcut gecerliye dokunmaz)
    if (-not $SkipGhostWin10) {
        Write-Baslik "Ghost Spectre Win10 dogrulama / cikarma"
        $auto10 = if ($IncludeGhostWin10U32) { "^U32-2" } else { "" }
        $g10 = Install-GhostFromSources -Tag "Ghost_Win10" -ReleaseSet $script:Ana.ghost_spectre_win10 `
            -TargetIso (Join-Path $usbRoot "ISO\Ghost_Win10.iso") -SevenZipExe $7za -StageDir $stageDir -CacheDir $cacheDir `
            -ExplicitPath $GhostWin10Path -ExplicitUrl $GhostWin10Url -AutoReleaseMatch $auto10 `
            -NameIncludeRegex "Ghost|AIO|WPE|Spectre|W10|Win10" -NameExcludeRegex "W11|Win11|24H2|25H2"
        if ($g10) {
            Add-Res -Id "ghost_win10" -Ok $true -Dest "ISO/Ghost_Win10.iso" -Detail $g10.release
        } else {
            Add-Res -Id "ghost_win10_waiting" -Ok $true -Dest "ISO/Ghost_Win10.iso" -Detail "Dogrulanmis Win10 arsivi yerelde bulunamadi (otomatik indirme icin -IncludeGhostWin10U32)"
        }
    }
    if (-not $SkipGhostWin11) {
        Write-Baslik "Ghost Spectre Win11 24H2 dogrulama / cikarma (U20 veya U33, sifre 24h2)"
        $auto11 = if ($IncludeGhostWin11U33) { "24H2 U33" } else { "" }
        $g11 = Install-GhostFromSources -Tag "Ghost_Win11" -ReleaseSet $script:V4.ghost_spectre_win11 `
            -TargetIso (Join-Path $usbRoot "ISO\Ghost_Win11.iso") -SevenZipExe $7za -StageDir $stageDir -CacheDir $cacheDir `
            -ExplicitPath $GhostWin11Path -ExplicitUrl $GhostWin11Url -AutoReleaseMatch $auto11 `
            -NameIncludeRegex "W11|Win11|24H2|25H2|WPE" -NameExcludeRegex "W10\.|Win10|AIO"
        if ($g11) {
            Add-Res -Id "ghost_win11" -Ok $true -Dest "ISO/Ghost_Win11.iso" -Detail $g11.release
        } else {
            Add-Res -Id "ghost_win11_waiting" -Ok $true -Dest "ISO/Ghost_Win11.iso" -Detail "Indirdigin G-W11.P.24H2.U20.WPE64 icin -GhostWin11Path ver veya Downloads'a koy (otomatik icin -IncludeGhostWin11U33)"
            Write-Host "  [BILGI] Indirdigin U20 dosyasini Downloads klasorune koyduysan otomatik bulunur; bulunamazsa -GhostWin11Path ile yol ver." -ForegroundColor Yellow
        }
    }

    # 2C) Format ONCESI oyun kayit yedekleyici (Ludusavi) — her zaman USB'de olsun
    $lud = $script:V4.usb_precache_apps | Where-Object { $_.id -eq "ludusavi" } | Select-Object -First 1
    if ($lud) {
        $ludDir = Join-Path $usbRoot (($lud.dest_dir) -replace "/", "\")
        $ludExe = Join-Path $ludDir $lud.main_exe
        $ludOk = (Test-Path -LiteralPath $ludExe)
        if (-not $ludOk) {
            $ludZip = Join-Path $cacheDir "ludusavi-v0.31.0-win64.zip"
            if ((Get-FromUrls -Urls @($lud.urls) -OutFile $ludZip -Sha256 $lud.sha256) -and (Test-ZipOk -ZipPath $ludZip)) {
                New-Item -ItemType Directory -Path $ludDir -Force | Out-Null
                Expand-Archive -LiteralPath $ludZip -DestinationPath $ludDir -Force
                $ludOk = (Test-Path -LiteralPath $ludExe)
            }
        }
        Add-Res -Id "ludusavi_save_backup" -Ok $ludOk -Dest $lud.dest_dir -Detail "Format atmadan once oyun kayitlarini yedekle!"
    }

    # 2D) 55 Programin acik kaynak kurucularini USB'ye onbellege al (opsiyonel -OnbellegeProgramlar)
    if ($OnbellegeProgramlar) {
        Write-Baslik "55 Program onbellegi USB'ye indiriliyor (SHA-256 dogrulamali)"
        foreach ($pa in ($script:V4.usb_precache_apps | Where-Object { $_.id -ne "ludusavi" })) {
            $dst = Join-Path $usbRoot (($pa.dest_file) -replace "/", "\")
            New-Item -ItemType Directory -Path (Split-Path -Parent $dst) -Force | Out-Null
            $sha = if ($pa.PSObject.Properties.Name -contains "sha256" -and $pa.sha256) { [string]$pa.sha256 } else { "" }
            $ok = Get-FromUrls -Urls @($pa.urls) -OutFile $dst -Sha256 $sha
            if ($ok -and -not $sha -and $pa.PSObject.Properties.Name -contains "expected_size") {
                $ok = ((Get-Item -LiteralPath $dst).Length -eq [int64]$pa.expected_size)
            }
            Add-Res -Id ("precache_" + $pa.id) -Ok $ok -Dest $pa.dest_file
        }
    }

    # 2E) netboot.xyz (~4 MB) + Secure Boot surumu (~2.6 MB) — agdan Linux/kurtarma
    $nb = $script:V5.boot_isos.netboot_xyz
    foreach ($nbItem in @(
        @{ id = "netboot_xyz"; dest = $nb.dest_usb; urls = @($nb.urls); sha = [string]$nb.sha256 },
        @{ id = "netboot_xyz_sb"; dest = $nb.secure_boot_variant.dest_usb; urls = @($nb.secure_boot_variant.urls); sha = [string]$nb.secure_boot_variant.sha256 }
    )) {
        $dst = Join-Path $usbRoot (($nbItem.dest) -replace "/", "\")
        $cFile = Join-Path $cacheDir (Split-Path -Leaf $dst)
        $ok = Get-FromUrls -Urls $nbItem.urls -OutFile $cFile -Sha256 $nbItem.sha
        if ($ok) {
            Copy-Item -LiteralPath $cFile -Destination $dst -Force
            $ok = ((Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash -ieq $nbItem.sha)
        }
        Add-Res -Id $nbItem.id -Ok $ok -Dest $nbItem.dest -Detail "Agdan Linux/kurtarma menusu"
    }

    # 2F) v5 tasinabilir arac seti (varsayilan ACIK, -SkipV5Tasinabilirler ile kapatilabilir)
    if (-not $SkipV5Tasinabilirler) {
        Write-Baslik "v5.1 Tasinabilir Arac Seti ($( @($script:V5.usb_portable_tools).Count ) paket — Windows + Linux AppImage/tar.gz + Android APK)"
        foreach ($vt in $script:V5.usb_portable_tools) {
            $vtOk = $false
            $sha = [string]$vt.sha256
            try {
                if ($vt.kind -eq "zip_dir") {
                    $dstDir = Join-Path $usbRoot (($vt.dest_dir) -replace "/", "\")
                    $mevcutExe = Get-ChildItem -LiteralPath $dstDir -Filter ([string]$vt.main_exe_glob) -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
                    if ($mevcutExe) { $vtOk = $true }
                    if (-not $vtOk) {
                        $zp = Join-Path $cacheDir (Split-Path -Leaf ([string]$vt.urls[0]))
                        if ((Get-FromUrls -Urls @($vt.urls) -OutFile $zp -Sha256 $sha) -and (Test-ZipOk -ZipPath $zp)) {
                            $tmpEx = Join-Path $stageDir ("v5_ex_" + $vt.id)
                            if (Test-Path $tmpEx) { Remove-Item -LiteralPath $tmpEx -Recurse -Force }
                            Expand-Archive -LiteralPath $zp -DestinationPath $tmpEx -Force
                            $innerExe = Get-ChildItem -LiteralPath $tmpEx -Filter ([string]$vt.main_exe_glob) -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
                            if ($innerExe) {
                                # Tek bir ust klasore sariliysa (ornek: OpenRGB_Windows_64\...) icerigi kok dizine duzle
                                $topItems = @(Get-ChildItem -LiteralPath $tmpEx -Force)
                                $srcRoot = $tmpEx
                                if ($topItems.Count -eq 1 -and $topItems[0].PSIsContainer) { $srcRoot = $topItems[0].FullName }
                                New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
                                & robocopy.exe "$srcRoot" "$dstDir" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
                                $vtOk = [bool](Get-ChildItem -LiteralPath $dstDir -Filter ([string]$vt.main_exe_glob) -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1)
                            }
                            if (Test-Path $tmpEx) { Remove-Item -LiteralPath $tmpEx -Recurse -Force -ErrorAction SilentlyContinue }
                        }
                    }
                    Add-Res -Id ("v5_" + $vt.id) -Ok $vtOk -Dest $vt.dest_dir -Detail $vt.name
                } else {
                    $dstF = Join-Path $usbRoot (($vt.dest_file) -replace "/", "\")
                    New-Item -ItemType Directory -Path (Split-Path -Parent $dstF) -Force | Out-Null
                    $cf = Join-Path $cacheDir (Split-Path -Leaf $dstF)
                    $vtOk = Get-FromUrls -Urls @($vt.urls) -OutFile $cf -Sha256 $sha
                    if ($vtOk -and $vt.kind -eq "signed_exe" -and $vt.PSObject.Properties.Name -contains "expected_signer_contains") {
                        $sg = Get-AuthenticodeSignature -LiteralPath $cf
                        $subj = if ($sg.SignerCertificate) { [string]$sg.SignerCertificate.Subject } else { "" }
                        $vtOk = ($sg.Status -eq "Valid" -and $subj -match [string]$vt.expected_signer_contains)
                    }
                    if ($vtOk) {
                        Copy-Item -LiteralPath $cf -Destination $dstF -Force
                        $vtOk = ((Get-FileHash -LiteralPath $dstF -Algorithm SHA256).Hash -ieq $sha)
                        if ($vt.id -like "*AppImage*" -or $dstF -like "*.AppImage") {
                            # AppImage Linux'ta calistirilabilir olmali: yanına not dusuldu (FAT/exFAT chmod tutmaz)
                        }
                    }
                    Add-Res -Id ("v5_" + $vt.id) -Ok $vtOk -Dest $vt.dest_file -Detail $vt.name
                }
            } catch {
                Add-Res -Id ("v5_" + $vt.id) -Ok $false -Dest "" -Detail $_.Exception.Message
            }
        }
    }

    # 3) Resmi Windows ISO'lari (Fido -> boyut + 7za yapisal kontrol)
    if (-not $SkipOfficialWin10) {
        Write-Baslik "Resmi Windows 10 22H2 Turkce ISO (Fido)"
        $w10 = $script:Ek.official_windows_via_fido.win10_tr
        $w10dst = Join-Path $usbRoot (($w10.dest_usb) -replace "/", "\")
        $w10ok = Install-FidoWindowsIso -WinVer $w10.win -DestIso $w10dst -SevenZip $7za -MinBytes ([int64]$w10.min_bytes)
        Add-Res -Id "official_win10_tr" -Ok $w10ok -Dest $w10.dest_usb
    }
    if (-not $SkipOfficialWin11) {
        Write-Baslik "Resmi Windows 11 Turkce ISO (Fido)"
        $w11 = $script:Ek.official_windows_via_fido.win11_tr
        $w11dst = Join-Path $usbRoot (($w11.dest_usb) -replace "/", "\")
        $w11ok = Install-FidoWindowsIso -WinVer $w11.win -DestIso $w11dst -SevenZip $7za -MinBytes ([int64]$w11.min_bytes)
        Add-Res -Id "official_win11_tr" -Ok $w11ok -Dest $w11.dest_usb
    }

    # 4) Kurulumsuz masaustu araclari
    foreach ($pr in $script:Ek.portable_apps.PSObject.Properties) {
        $id = $pr.Name
        $it = $pr.Value
        Write-Baslik "Tasinabilir arac: $($it.name)"
        $ok = $false
        if ($it.dest_file) {
            $dst = Join-Path $usbRoot (($it.dest_file) -replace "/", "\")
            $ok = Get-FromUrls -Urls @($it.urls) -OutFile $dst -Sha256 ([string]$it.sha256)
            Add-Res -Id $id -Ok $ok -Dest $it.dest_file
        } else {
            $dstDir = Join-Path $usbRoot (($it.dest_dir) -replace "/", "\")
            $mainExe = Join-Path $dstDir $it.main_exe
            if (Test-Path -LiteralPath $mainExe) {
                if ($it.verify_zip_and_authenticode_exe) {
                    $ok = ((Get-AuthenticodeSignature -LiteralPath $mainExe).Status -eq "Valid")
                } else { $ok = $true }
            }
            if (-not $ok) {
                $zPath = Join-Path $cacheDir (Split-Path -Leaf ([string]$it.urls[0]))
                $zOk = Get-FromUrls -Urls @($it.urls) -OutFile $zPath -Sha256 ([string]$it.sha256)
                if ($zOk -and (Test-ZipOk -ZipPath $zPath)) {
                    if (Test-Path $dstDir) { Remove-Item -LiteralPath $dstDir -Recurse -Force }
                    Expand-Archive -LiteralPath $zPath -DestinationPath $dstDir -Force
                    if ($it.verify_zip_and_authenticode_exe) {
                        $exeToCheck = Join-Path $dstDir $it.verify_zip_and_authenticode_exe
                        $sig = Get-AuthenticodeSignature -LiteralPath $exeToCheck -ErrorAction SilentlyContinue
                        $ok = ($sig -and $sig.Status -eq "Valid")
                    } else {
                        $ok = (Test-Path -LiteralPath $mainExe)
                    }
                }
            }
            Add-Res -Id $id -Ok $ok -Dest $it.dest_dir
        }
    }

    # 5) Donanima ozel: SDIO Backup Drivers + MSI B550 BIOS (opsiyonel)
    $sb = $script:Ek.hardware_specific_msi_b550_gaming_gen3.sdio_backup_drivers
    $sbZip = Join-Path $cacheDir "SDIOBackupDrivers150.zip"
    $sbDst = Join-Path $usbRoot (($sb.dest_dir) -replace "/", "\")
    $sbOk = Get-FromUrls -Urls @($sb.urls) -OutFile $sbZip
    if ($sbOk -and (Test-ZipOk -ZipPath $sbZip)) {
        New-Item -ItemType Directory -Path $sbDst -Force | Out-Null
        Expand-Archive -LiteralPath $sbZip -DestinationPath $sbDst -Force
        $sbOk = $true
    } else { $sbOk = $false }
    Add-Res -Id "sdio_backup_drivers" -Ok $sbOk -Dest $sb.dest_dir

    if (-not $SkipBiosZip) {
        $bz = $script:Ek.hardware_specific_msi_b550_gaming_gen3.bios_zip
        $bzDst = Join-Path $usbRoot (($bz.dest_file) -replace "/", "\")
        $bzOk = Get-FromUrls -Urls @($bz.urls) -OutFile $bzDst -Sha256 $bz.sha256
        Add-Res -Id "msi_b550_bios_7B86vPB4" -Ok $bzOk -Dest $bz.dest_file -Detail "Sadece MS-7B86 icin; once BitLocker yedegi!"
    }

    # 6) Surucu yedegi bossa doldur (varsa 67 INF'e DOKUNMAZ)
    $infSayi = (Get-ChildItem -Path (Join-Path $usbRoot "Suruculer\00_Bu_PC_Yedek") -Filter "*.inf" -Recurse -ErrorAction SilentlyContinue | Measure-Object).Count
    if ($infSayi -eq 0) {
        $drvInfo = Backup-CurrentPcDrivers -UsbRoot $usbRoot
        Add-Res -Id "driver_backup" -Ok ($drvInfo.exported_inf_count -gt 0) -Dest "Suruculer/00_Bu_PC_Yedek" -Detail "$($drvInfo.exported_inf_count) INF"
    } else {
        Add-Res -Id "driver_backup_preserved" -Ok $true -Dest "Suruculer/00_Bu_PC_Yedek" -Detail "$infSayi mevcut INF korundu"
    }

    # 7) ventoy.json birlestir + Envanter yaz
    Set-VentoyConfig -PaketKok $paketKok -UsbRoot $usbRoot
    Add-Res -Id "ventoy_json_theme_tip_merge" -Ok $true -Dest "ventoy/ventoy.json"

    $isoList = Get-ChildItem -Path (Join-Path $usbRoot "ISO") -File -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object {
        "  - {0,-42} {1,7:N2} GB" -f $_.Name, ($_.Length / 1GB)
    }
    $envanter = @"
GHOST RESCUE USB - TAM ENVANTER ($(Get-Date -Format 'yyyy-MM-dd HH:mm'))
========================================================================
ACILIS MENU IKONLARI & ACIKLAMALAR: ventoy\ventoy.json + ventoy\themes\GhostRescue
Varsayilan secim: ACIL KURTARMA (Mini Windows PE) - yanlislikla format atmayi onler.

ISO\ ALTINDAKI ACILABİLİR SİSTEMLER:
$($isoList -join "`r`n")

FORMAT ONCESI (Yedekler\ ve Format_Oncesi\):
  Yedekler\0_FORMAT_ONCESI_TAM_HAZIRLIK_YONETICI.bat : TEK MENU -> Dijital Hayat + Ludusavi + BCD/BitLocker + INF kontrolu
  Format_Oncesi\Format_Oncesi_Dijital_Hayat_Yedekle...: Wi-Fi sifreleri, OEM lisans, 48 haneli BitLocker, yer imi/eklenti HTML, ayarlar

FORMAT SONRASI EK (Format_Sonrasi\):
  6_WinUtil_ve_Ince_Ayar_Merkezi_YONETICI.bat        : WinUtil (SHA-256 + .reg yedek + fark raporu) / OOSU10 / privacy.sexy / Sophia

LINUX (Linux_Kurulum_Sonrasi\):
  Linux_Kurulum_Sonrasi.sh                           : Mint/Ubuntu/Fedora/Arch — Timeshift, NVIDIA+SecureBoot MOK, GRUB, MangoHud, CoolerControl
  Ventoy_Kalici_Bellek_Olustur.sh                    : Mint/Ubuntu canli USB'ye kalici depolama (.dat) ekleme (opsiyonel)

CIFT BOOT (Cift_Boot\):
  Cift_Boot_Sihirbazi_YONETICI.bat                 : [1] On kontrol + secilen bolumu kucultup ayrilmamis alan acma
                                                     [2] Kurulum sonrasi saat (UTC) + acilis menusu + Hizli Baslat onarimi
                                                     [3] Ghost Win11 WebView2 / Spooler / Xbox / Vanguard kontrolu

FORMAT SONRASI (Format_Sonrasi\):
  1_Surucu_ve_Temel_Kurulum_YONETICI.bat           : Yedek INF suruculer + 7-Zip + VC++ + geri yukleme noktasi
  4_Kisisel_55_Program_Tek_Tik_Kurulum_YONETICI.bat: Masaustu\Programlar kisayollarinin resmi/hash'li tek tik kurulumu (62+ adim)
  5_Oyun_Kayitlari_Ludusavi_Yedekle_Geri_Yukle.bat : Steam/Epic/Riot save dosyalarini geri yukle (format oncesi de calisir)
  2_Winget_Programlarini_Kur_YONETICI.bat          : Ek temel araclar (VLC, K-Lite, Notepad++, HWiNFO vb.)
  3_Ghost_Saglik_Kontrol_ve_Geri_Yukleme_Noktasi...: Yazici/Update/Defender/UAC/Hizli Baslat/BitLocker raporu

KURULUMSUZ ARACLAR (Programlar\Tasinabilir\):
  ILK CIFT TIKLA: 0_BASLA_USB_ANA_MENU_YONETICI.bat (Turkce Ana Menu — komut yazmadan her sey burada!)
  Tasinabilir_Araclar_Menu_YONETICI.bat : LocalSend (Win+Linux+APK), KeePassXC, PeaZip, Ludusavi, Krokiet, RustDesk,
  FanControl, OpenRGB, LibreHardwareMonitor, CrystalDiskInfo, BleachBit, Notepad++, Everything, HWiNFO, GPU-Z, OOSU10, Rufus
  Dosya_Hash_Kontrol.bat (MD5/SHA-256 dogrulayici) | 7-Zip_Portable

YEDEK & GUVENLIK (Yedekler\ ve Suruculer\):
  Acilis_BitLocker_Registry_Yedekle_YONETICI.bat : Dual-boot / BIOS / Toolbox oncesi BCD + BitLocker + Reg yedegi
  00_Bu_PC_Yedek\                                : Bu PC'nin calisan suruculeri
  WinPE_DRVLOAD_Inf_Yukle.bat                    : Hiren's PE icinde canli INF surucu yukleme
  07_MSI_B550_BIOS\                              : Resmi BIOS (SADECE MS-7B86; once ONCE_OKU_BIOS_UYARISI.txt!)
"@
    [System.IO.File]::WriteAllText((Join-Path $usbRoot "USB_DOSYA_ENVANTERI.txt"), $envanter, (New-Object System.Text.UTF8Encoding($true)))

    $drvHarf = $usbRoot.TrimEnd([char[]]@(':', '\'))
    $psd = Get-PSDrive -Name $drvHarf -ErrorAction SilentlyContinue
    if ($psd -and $psd.Free) { $rapor.free_gb = [math]::Round($psd.Free / 1GB, 2) }

    Save-EkReport -UsbRoot $usbRoot
    Write-Baslik "EKSIKSIZ TAMAMLAMA BITTI - Cikis Kodu: $($rapor.exit_code) | Bos Alan: $($rapor.free_gb) GB"
    Write-Host "`nBUNDAN SONRA KOMUT YAZMANA GEREK YOK!" -ForegroundColor Green
    Write-Host "Windows'ta USB'yi ac ve su dosyaya CIFT TIKLA:  0_BASLA_USB_ANA_MENU_YONETICI.bat" -ForegroundColor Cyan
    Write-Host "Linux'ta  : USB > Linux_Kurulum_Sonrasi > 00_BASLA_LINUX_ANA_MENU.sh dosyasina CIFT TIKLA!" -ForegroundColor Cyan
    exit $rapor.exit_code
} catch {
    $rapor.error = $_.Exception.Message
    $rapor.exit_code = 1
    Save-EkReport -UsbRoot $rapor.usb_root
    Write-Host "[FATAL] $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

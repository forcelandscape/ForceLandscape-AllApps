[CmdletBinding()]
param(
    [string]$UsbDrive = "auto",
    [string]$GhostPath = "",
    [string]$GhostUrl = "",
    [string]$GhostWin11Path = "",
    [string]$GhostWin11Url = "",
    [switch]$SkipGhostWin11,
    [switch]$IncludeGhostWin11U33,
    [switch]$IncludeGhostU32,
    [ValidateSet("none", "10tr", "11tr")]
    [string]$OfficialWin = "none",
    [switch]$IncludeUbuntu,
    [switch]$SkipGParted,
    [switch]$NoUsbWrite,
    [switch]$ConfirmUsbWipe
)

. "$PSScriptRoot\Ortak.ps1"

$paketKok = Split-Path -Parent $PSScriptRoot
$stageDir = Join-Path $paketKok "AG_Calisma"
$cacheDir = Join-Path $stageDir "Indirilenler"
New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null

$manifestPath = Join-Path $paketKok "manifest.json"
$script:Manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

$rapor = [ordered]@{
    started_at       = (Get-Date).ToString("o")
    mode             = if ($NoUsbWrite) { "local_stage_only" } else { "usb_write" }
    wipe_performed   = $false
    usb_root         = $null
    items            = @()
    ghost            = [ordered]@{ status = "pending"; release = $null; md5 = $null; detail = "" }
    drivers          = $null
    official_windows = $OfficialWin
    free_gb_after    = $null
    exit_code        = 0
}
$sonuclar = New-Object System.Collections.Generic.List[object]

function Add-ItemResult([string]$Id, [bool]$Ok, [string]$Dest, [string]$Detail = "") {
    $sonuclar.Add([pscustomobject]@{
        id     = $Id
        ok     = $Ok
        dest   = $Dest
        detail = $Detail
        time   = (Get-Date).ToString("o")
    })
}

function Save-Report([string]$TargetRoot) {
    $rapor.items = $sonuclar.ToArray()
    $rapor.finished_at = (Get-Date).ToString("o")
    $json = $rapor | ConvertTo-Json -Depth 6
    Write-Utf8NoBom -Path (Join-Path $stageDir "USB_HAZIRLIK_RAPORU.json") -Content $json
    if ($TargetRoot -and (Test-Path $TargetRoot)) {
        Write-Utf8NoBom -Path (Join-Path $TargetRoot "_Linkler\USB_HAZIRLIK_RAPORU.json") -Content $json
    }
}

function Get-FromManifest {
    param($Item, [string]$OutFile)
    $dir = Split-Path -Parent $OutFile
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $hash = ""
    if ($Item.PSObject.Properties.Name -contains "sha256" -and $Item.sha256) { $hash = [string]$Item.sha256 }

    foreach ($u in $Item.urls) {
        try {
            $ok = Get-VerifiedFile -Url ([string]$u) -OutFile $OutFile -Sha256 $hash
            if (-not $ok) { continue }
            if ($Item.PSObject.Properties.Name -contains "verify_authenticode_microsoft" -and $Item.verify_authenticode_microsoft) {
                $sig = Get-AuthenticodeSignature -LiteralPath $OutFile
                if ($sig.Status -eq "Valid" -and $sig.SignerCertificate.Subject -match "Microsoft Corporation") {
                    Write-Host "  [OK] Microsoft Authenticode imzasi dogrulandi." -ForegroundColor Green
                    return $true
                }
                Write-Host "  [HATA] Microsoft imzasi gecersiz: $($sig.Status)" -ForegroundColor Red
                Remove-Item -LiteralPath $OutFile -Force -ErrorAction SilentlyContinue
                continue
            }
            if ($Item.PSObject.Properties.Name -contains "verify_zip_open" -and $Item.verify_zip_open) {
                Add-Type -AssemblyName System.IO.Compression.FileSystem
                $z = [System.IO.Compression.ZipFile]::OpenRead($OutFile)
                $cnt = $z.Entries.Count
                $z.Dispose()
                if ($cnt -lt 1) { continue }
                Write-Host "  [OK] ZIP arsiv butunlugu dogrulandi ($cnt oge)." -ForegroundColor Green
            }
            return $true
        } catch {
            Write-Host "  Ayna denemesi basarisiz: $u -> $($_.Exception.Message)" -ForegroundColor DarkYellow
        }
    }
    return $false
}

function Get-Portable7Zip {
    $zr = Join-Path $cacheDir "7zr.exe"
    $extra = Join-Path $cacheDir "7z2606-extra.7z"
    if (-not (Get-FromManifest -Item $script:Manifest.tools.seven_zr -OutFile $zr)) { throw "7zr.exe indirilemedi." }
    if (-not (Get-FromManifest -Item $script:Manifest.tools.seven_extra -OutFile $extra)) { throw "7z2606-extra.7z indirilemedi." }
    $exDir = Join-Path $stageDir "7z_extra"
    if (-not (Test-Path (Join-Path $exDir "x64\7za.exe"))) {
        & $zr x "$extra" "-o$exDir" -y | Out-Null
    }
    $p = Join-Path $exDir "x64\7za.exe"
    if (-not (Test-Path $p)) { $p = Join-Path $exDir "7za.exe" }
    if (-not (Test-Path $p)) { throw "7za.exe cikarilamadi." }
    return $p
}

function Resolve-UsbDisk([string]$Drive) {
    $usbDisks = @(Get-Disk | Where-Object { $_.BusType -eq "USB" -and $_.OperationalStatus -eq "Online" })
    if ($Drive -eq "auto") {
        if ($usbDisks.Count -eq 1) { return $usbDisks[0] }
        if ($usbDisks.Count -eq 0) { throw "Takili USB disk bulunamadi." }
        throw "Birden fazla USB disk takili ($($usbDisks.Count)). Yanlis diski silmemek icin -UsbDrive E parametresi zorunlu."
    }
    $harf = $Drive.Trim().TrimEnd(":").ToUpper()
    if ($harf -notmatch "^[A-Z]$" -or $harf -eq "C") { throw "Gecersiz veya guvensiz surucu harfi: $Drive" }
    $part = Get-Partition -DriveLetter $harf -ErrorAction Stop
    $disk = Get-Disk -Number $part.DiskNumber
    if ($disk.BusType -ne "USB") { throw "${harf}: USB disk degil (BusType=$($disk.BusType)). Guvenlik icin durduruldu." }
    return $disk
}

function Install-VentoyAndBuildUsb {
    param([object]$Disk, [bool]$AllowWipe)
    if ($Disk.Size -lt 14GB) { throw "USB kapasitesi yetersiz ($([math]::Round($Disk.Size/1GB,1)) GB). En az 16 GB gerekli." }

    $etiketler = @(Get-Partition -DiskNumber $Disk.Number -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter } | ForEach-Object {
        (Get-Volume -DriveLetter $_.DriveLetter -ErrorAction SilentlyContinue).FileSystemLabel
    })
    $ventoyVar = $etiketler -contains "Ventoy"

    if (-not $ventoyVar -and -not $AllowWipe) {
        throw "USB'de Ventoy yok. USB'nin SILINIP Ventoy kurulmasi icin acikca -ConfirmUsbWipe parametresi verilmelidir (guvenlik kilidi)."
    }

    if ($AllowWipe) {
        Write-Baslik "Ventoy USB'ye arayuzsuz (CLI) kuruluyor - DISK #$($Disk.Number) SILINECEK"
        $ventoyZip = Join-Path $cacheDir "ventoy-1.1.19-windows.zip"
        if (-not (Get-FromManifest -Item $script:Manifest.downloads.ventoy -OutFile $ventoyZip)) {
            throw "Ventoy ZIP indirilemedi/dogrulanamadi."
        }
        $vDir = Join-Path $stageDir "Ventoy_Araci"
        if (Test-Path $vDir) { Remove-Item -LiteralPath $vDir -Recurse -Force }
        Expand-Archive -LiteralPath $ventoyZip -DestinationPath $vDir -Force
        $exe = (Get-ChildItem -Path $vDir -Filter "Ventoy2Disk.exe" -Recurse | Select-Object -First 1).FullName
        if (-not $exe) { throw "Ventoy2Disk.exe bulunamadi." }

        $cliDir = Join-Path $stageDir "ventoy_cli_log"
        if (Test-Path $cliDir) { Remove-Item -LiteralPath $cliDir -Recurse -Force }
        New-Item -ItemType Directory -Path $cliDir -Force | Out-Null

        $proc = Start-Process -FilePath $exe -ArgumentList @("VTOYCLI", "/I", "/PhyDrive:$($Disk.Number)") -WorkingDirectory $cliDir -Wait -PassThru
        $deadline = (Get-Date).AddSeconds(180)
        $doneFile = Join-Path $cliDir "cli_done.txt"
        while (-not (Test-Path $doneFile) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 2 }
        if (-not (Test-Path $doneFile)) { throw "Ventoy CLI zaman asimina ugradi. Log: $cliDir\cli_log.txt" }
        $code = (Get-Content -LiteralPath $doneFile -Raw).Trim()
        if ($code -ne "0") { throw "Ventoy CLI hata verdi (cli_done=$code). Log: $cliDir\cli_log.txt" }
        $script:rapor.wipe_performed = $true

        $usbRoot = $null
        for ($i = 0; $i -lt 30; $i++) {
            Start-Sleep -Seconds 2
            $parts = Get-Partition -DiskNumber $Disk.Number -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter }
            foreach ($pt in $parts) {
                $vl = Get-Volume -DriveLetter $pt.DriveLetter -ErrorAction SilentlyContinue
                if ($vl -and $vl.FileSystemLabel -eq "Ventoy") { $usbRoot = "$($pt.DriveLetter):"; break }
            }
            if ($usbRoot) { break }
        }
        if (-not $usbRoot) {
            $bigPart = Get-Partition -DiskNumber $Disk.Number | Sort-Object Size -Descending | Select-Object -First 1
            if (-not $bigPart.DriveLetter) {
                $freeLetter = @([char[]](70..90)) | Where-Object { -not (Get-PSDrive -Name $_ -ErrorAction SilentlyContinue) } | Select-Object -First 1
                if (-not $freeLetter) { throw "Yeni Ventoy bolumu icin bos surucu harfi bulunamadi." }
                $bigPart | Set-Partition -NewDriveLetter $freeLetter
                Start-Sleep -Seconds 2
            }
            $usbRoot = "$($bigPart.DriveLetter):"
        }
        return $usbRoot
    } else {
        $vpart = Get-Partition -DiskNumber $Disk.Number | Where-Object { $_.DriveLetter } | Where-Object {
            (Get-Volume -DriveLetter $_.DriveLetter -ErrorAction SilentlyContinue).FileSystemLabel -eq "Ventoy"
        } | Select-Object -First 1
        return "$($vpart.DriveLetter):"
    }
}

function Get-GoogleDriveFile([string]$UrlOrId, [string]$OutFile) {
    $m = [regex]::Match($UrlOrId, "[-\w]{25,}")
    if (-not $m.Success) { return $false }
    $fid = $m.Value
    $base = "https://drive.google.com/uc?export=download&id=$fid"
    $jar = Join-Path $stageDir "gdrive_cookies.txt"
    try {
        $resp = Invoke-WebRequest -Uri $base -SessionVariable sess -UseBasicParsing -TimeoutSec 30
        $ct = "$($resp.Headers['Content-Type'])"
        if ($ct -match "text/html") {
            $html = "$($resp.Content)"
            if ($html -match "Google Drive - Quota exceeded|Too many users have viewed") {
                Write-Host "  [HATA] Google Drive gunluk kota/virus tarama kisitlamasi." -ForegroundColor Red
                return $false
            }
            $action = [System.Net.WebUtility]::HtmlDecode([regex]::Match($html, '<form[^>]+action="([^"]+)"').Groups[1].Value)
            $fields = @{}
            foreach ($im in [regex]::Matches($html, '<input[^>]+type="hidden"[^>]*>')) {
                $nm = [regex]::Match($im.Value, 'name="([^"]+)"').Groups[1].Value
                $vl = [System.Net.WebUtility]::HtmlDecode([regex]::Match($im.Value, 'value="([^"]*)"').Groups[1].Value)
                if ($nm) { $fields[$nm] = $vl }
            }
            if ($action -and $fields.Count -gt 0) {
                $qs = ($fields.GetEnumerator() | ForEach-Object { "$([uri]::EscapeDataString($_.Key))=$([uri]::EscapeDataString($_.Value))" }) -join "&"
                $dl = "${action}?${qs}"
                foreach ($ck in $sess.Cookies.GetCookies("https://drive.google.com")) {
                    Add-Content -LiteralPath $jar -Value "drive.google.com`tFALSE`t/`tTRUE`t$([int64]($ck.Expires.ToUniversalTime() - [datetime]'1970-01-01').TotalSeconds)`t$($ck.Name)`t$($ck.Value)" -Encoding ascii
                }
                & curl.exe -fL --retry 2 -b "$jar" -c "$jar" -o "$OutFile" "$dl"
                return ($LASTEXITCODE -eq 0)
            }
            return $false
        } else {
            & curl.exe -fL --retry 2 -o "$OutFile" "$base"
            return ($LASTEXITCODE -eq 0)
        }
    } catch {
        Write-Host "  Google Drive indirme hatasi: $($_.Exception.Message)" -ForegroundColor DarkYellow
        return $false
    }
}

function Test-GhostAndExtract {
    param([string]$CandidateFile, [string]$SevenZipExe, [string]$TargetIso)
    return Test-GhostReleaseAndExtract -CandidateFile $CandidateFile -SevenZipExe $SevenZipExe -TargetIso $TargetIso -ReleaseSet $script:Manifest.ghost_spectre_win10 -StageDir $stageDir -Tag "Ghost_Win10"
}

try {
    Write-Baslik "AG TAM OTOMATIK USB HAZIRLIK (Etkilesimsiz Mod)"
    $kimlik = [Security.Principal.WindowsIdentity]::GetCurrent()
    $asama = New-Object Security.Principal.WindowsPrincipal($kimlik)
    if (-not $asama.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "Yonetici yetkisi gerekli. AG_TAM_OTOMATIK_YONETICI.bat uzerinden calistir."
    }

    $usbRoot = $null
    if ($NoUsbWrite) {
        $usbRoot = Join-Path $stageDir "USB_Hazir_Agac"
        New-Item -ItemType Directory -Path $usbRoot -Force | Out-Null
        Write-Host "NoUsbWrite aktif: USB'ye dokunulmuyor, agac hazirlaniyor -> $usbRoot" -ForegroundColor Yellow
    } else {
        $disk = Resolve-UsbDisk -Drive $UsbDrive
        $usbRoot = Install-VentoyAndBuildUsb -Disk $disk -AllowWipe ([bool]$ConfirmUsbWipe)
    }
    $rapor.usb_root = $usbRoot
    Write-Host "Hedef kok: $usbRoot" -ForegroundColor Green

    # Klasorler + sablonlar
    $sablon = Join-Path $paketKok "sablon"
    $klasorler = @(
        "ISO", "Suruculer\00_Bu_PC_Yedek", "Suruculer\01_Chipset", "Suruculer\02_LAN_WiFi",
        "Suruculer\03_Ekran_Karti", "Suruculer\04_Ses_Bluetooth", "Suruculer\05_RST_VMD",
        "Suruculer\06_SDIO_Offline", "Programlar\7-Zip_Portable", "Programlar\Kurulumlar",
        "Yedekler", "ventoy\themes", "_Linkler"
    )
    foreach ($k in $klasorler) { New-Item -ItemType Directory -Path (Join-Path $usbRoot $k) -Force | Out-Null }
    Sync-UsbTemplates -PaketKok $paketKok -UsbRoot $usbRoot
    Copy-Item -LiteralPath (Join-Path $paketKok "AG_TALIMATI.md") -Destination (Join-Path $usbRoot "AG_TALIMATI.md") -Force
    Copy-Item -LiteralPath (Join-Path $paketKok "0_ONCE_BUNU_OKU.txt") -Destination (Join-Path $usbRoot "BENI_OKU.txt") -Force
    Copy-Item -LiteralPath $manifestPath -Destination (Join-Path $usbRoot "_Linkler\manifest.json") -Force

    # Kurulumsuz 7-Zip
    $7za = Get-Portable7Zip
    Copy-Item -Path (Join-Path $stageDir "7z_extra\*") -Destination (Join-Path $usbRoot "Programlar\7-Zip_Portable") -Recurse -Force
    Add-ItemResult -Id "seven_zip_portable" -Ok $true -Dest "Programlar/7-Zip_Portable"

    # Manifest indirmeleri
    $zorunluHata = $false
    foreach ($prop in $script:Manifest.downloads.PSObject.Properties) {
        $id = $prop.Name
        $item = $prop.Value
        if ($id -eq "ventoy") {
            if ($NoUsbWrite) {
                $vz = Join-Path $cacheDir "ventoy-1.1.19-windows.zip"
                $vok = Get-FromManifest -Item $item -OutFile $vz
                Add-ItemResult -Id "ventoy_cached" -Ok $vok -Dest "AG_Calisma/Indirilenler/ventoy-1.1.19-windows.zip"
            } elseif ($rapor.wipe_performed) {
                Add-ItemResult -Id "ventoy_installed_by_cli" -Ok $true -Dest "USB MBR/ESP (VTOYCLI)"
            } else {
                Add-ItemResult -Id "ventoy_already_installed" -Ok $true -Dest "USB MBR/ESP"
            }
            continue
        }
        if ($id -eq "gparted" -and $SkipGParted) { continue }
        if ($id -eq "ubuntu" -and -not $IncludeUbuntu) { continue }

        $destRel = ([string]$item.dest_usb) -replace "/", "\"
        $cacheFile = Join-Path $cacheDir ([System.IO.Path]::GetFileName($destRel))
        if ($item.kind -eq "unzip_to") { $cacheFile = Join-Path $cacheDir "SDIO_2.0.8.891.zip" }

        Write-Baslik "Indiriliyor: $($item.name)"
        $ok = Get-FromManifest -Item $item -OutFile $cacheFile
        if ($ok) {
            $destFull = Join-Path $usbRoot $destRel
            if ($item.kind -eq "unzip_to") {
                if (Test-Path $destFull) { Remove-Item -LiteralPath $destFull -Recurse -Force }
                Expand-Archive -LiteralPath $cacheFile -DestinationPath $destFull -Force
            } else {
                New-Item -ItemType Directory -Path (Split-Path -Parent $destFull) -Force | Out-Null
                Copy-Item -LiteralPath $cacheFile -Destination $destFull -Force
            }
            Add-ItemResult -Id $id -Ok $true -Dest ([string]$item.dest_usb)
        } else {
            Add-ItemResult -Id $id -Ok $false -Dest ([string]$item.dest_usb) -Detail "Tum aynalar basarisiz veya dogrulama hatasi"
            if ($item.required) { $zorunluHata = $true }
        }
    }

    # Opsiyonel resmi Windows (pakete gomulu Fido v1.72)
    if ($OfficialWin -ne "none") {
        Write-Baslik "Resmi Microsoft Windows ISO URL'si Fido ile aliniyor ($OfficialWin)"
        $fido = Join-Path $paketKok "araclar\Fido.ps1"
        $fh = (Get-FileHash -LiteralPath $fido -Algorithm SHA256).Hash
        if ($fh -ine $script:Manifest.tools.fido.sha256) { throw "Fido.ps1 SHA-256 uyusmuyor!" }
        $winVer = if ($OfficialWin -eq "10tr") { "10" } else { "11" }
        $destName = if ($OfficialWin -eq "10tr") { "Win10_22H2_TR.iso" } else { "Win11_TR.iso" }
        $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        try {
            $fOut = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $fido -Win $winVer -Rel Latest -Ed Pro -Lang Turkish -Arch x64 -GetUrl 2>$null
            $msUrl = @($fOut | Where-Object { "$_" -match "^https://" } | Select-Object -Last 1)[0]
            if (-not $msUrl) {
                $fOut = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $fido -Win $winVer -Rel Latest -Ed Pro -Arch x64 -GetUrl 2>$null
                $msUrl = @($fOut | Where-Object { "$_" -match "^https://" } | Select-Object -Last 1)[0]
            }
        } finally { $ErrorActionPreference = $prevEap }
        if ($msUrl) {
            $msCache = Join-Path $cacheDir $destName
            $msOk = Get-VerifiedFile -Url $msUrl -OutFile $msCache
            if ($msOk) {
                Copy-Item -LiteralPath $msCache -Destination (Join-Path $usbRoot "ISO\$destName") -Force
                Add-ItemResult -Id "official_win_$OfficialWin" -Ok $true -Dest "ISO/$destName"
            } else {
                Add-ItemResult -Id "official_win_$OfficialWin" -Ok $false -Dest "ISO/$destName"
            }
        } else {
            Add-ItemResult -Id "official_win_$OfficialWin" -Ok $false -Dest "ISO/$destName" -Detail "Fido URL uretemedi"
        }
    }

    # Ghost Spectre Win10 (resmi MD5 kilidi)
    Write-Baslik "Ghost Spectre Windows 10 kontrolu"
    $ghostTarget = Join-Path $usbRoot "ISO\Ghost_Win10.iso"
    $autoU32 = if ($IncludeGhostU32) { "^U32-2" } else { "" }
    $gRes = Install-GhostFromSources -Tag "Ghost_Win10" -ReleaseSet $script:Manifest.ghost_spectre_win10 `
        -TargetIso $ghostTarget -SevenZipExe $7za -StageDir $stageDir -CacheDir $cacheDir `
        -ExplicitPath $GhostPath -ExplicitUrl $GhostUrl -AutoReleaseMatch $autoU32 `
        -NameIncludeRegex "Ghost|AIO|WPE|Spectre|W10|Win10" -NameExcludeRegex "W11|Win11|24H2|25H2"

    if ($gRes) {
        $rapor.ghost.status = "ok"
        $rapor.ghost.release = $gRes.release
        $rapor.ghost.md5 = $gRes.md5
        $rapor.ghost.detail = $gRes.detail
        Add-ItemResult -Id "ghost_win10" -Ok $true -Dest "ISO/Ghost_Win10.iso" -Detail $gRes.release
        Write-Host "  [OK] Ghost_Win10.iso hazir: $($gRes.release)" -ForegroundColor Green
    } else {
        $rapor.ghost.status = "waiting_official_file"
        $rapor.ghost.detail = "Resmi MD5 eslesen Ghost Win10 ISO/7z bulunamadi. -IncludeGhostU32, -GhostPath veya -GhostUrl kullan."
        Add-ItemResult -Id "ghost_win10" -Ok $false -Dest "ISO/Ghost_Win10.iso" -Detail $rapor.ghost.detail
        Write-Host "  [BEKLIYOR] Ghost Win10 dosyasi henuz yok / MD5 eslesmedi." -ForegroundColor Yellow
    }

    # Ghost Spectre Win11 24H2 (v4: U20 + U33 cift katmanli dogrulama)
    if (-not $SkipGhostWin11) {
        Write-Baslik "Ghost Spectre Windows 11 24H2 kontrolu (v4)"
        $ghost11Target = Join-Path $usbRoot "ISO\Ghost_Win11.iso"
        $autoU33 = if ($IncludeGhostWin11U33) { "24H2 U33" } else { "" }
        $g11Res = Install-GhostFromSources -Tag "Ghost_Win11" -ReleaseSet $script:Manifest.ghost_spectre_win11 `
            -TargetIso $ghost11Target -SevenZipExe $7za -StageDir $stageDir -CacheDir $cacheDir `
            -ExplicitPath $GhostWin11Path -ExplicitUrl $GhostWin11Url -AutoReleaseMatch $autoU33 `
            -NameIncludeRegex "W11|Win11|24H2|25H2|WPE" -NameExcludeRegex "W10\.|Win10|AIO"

        if ($g11Res) {
            $rapor.ghost_win11.status = "ok"
            $rapor.ghost_win11.release = $g11Res.release
            $rapor.ghost_win11.md5 = $g11Res.md5
            $rapor.ghost_win11.detail = $g11Res.detail
            Add-ItemResult -Id "ghost_win11" -Ok $true -Dest "ISO/Ghost_Win11.iso" -Detail $g11Res.release
            Write-Host "  [OK] Ghost_Win11.iso hazir: $($g11Res.release)" -ForegroundColor Green
        } else {
            $rapor.ghost_win11.status = "waiting_official_file"
            $rapor.ghost_win11.detail = "Indirdigin G-W11.P.24H2.U20.WPE64 dosyasi Downloads/Masaustu klasorunde bulunamadi veya hash eslesmedi. -GhostWin11Path 'C:\...\G-W11.P.24H2.U20.WPE64' ver veya en guncel icin -IncludeGhostWin11U33 kullan (Pixeldrain 6 GB/gun limiti!)."
            Add-ItemResult -Id "ghost_win11" -Ok $false -Dest "ISO/Ghost_Win11.iso" -Detail $rapor.ghost_win11.detail
            Write-Host "  [BEKLIYOR] Ghost Win11: indirdigin U20 dosyasini -GhostWin11Path ile gosterebilirsin." -ForegroundColor Yellow
        }
    } else {
        $rapor.ghost_win11.status = "skipped"
    }

    # Mevcut PC surucu yedegi
    Write-Baslik "Bu bilgisayarin suruculeri yedekleniyor"
    $rapor.drivers = Backup-CurrentPcDrivers -UsbRoot $usbRoot
    Write-Host "  [OK] Yedeklenen INF paketi: $($rapor.drivers.exported_inf_count)" -ForegroundColor Green

    # Sablonlar (Format_Sonrasi + Cift_Boot + v4 dokumanlari) + mevcut ISO'lara gore ventoy.json birlestirme
    Sync-UsbTemplates -PaketKok $paketKok -UsbRoot $usbRoot
    Set-VentoyConfig -PaketKok $paketKok -UsbRoot $usbRoot

    # Bos alan ve rapor
    $drvHarf = $usbRoot.TrimEnd(":", "\")
    try {
        $psd = Get-PSDrive -Name $drvHarf -ErrorAction Stop
        if ($psd.Free) { $rapor.free_gb_after = [math]::Round($psd.Free / 1GB, 2) }
    } catch {}

    if ($zorunluHata) { $rapor.exit_code = 1 }
    elseif ($rapor.ghost.status -ne "ok" -or ($rapor.ghost_win11.status -ne "ok" -and $rapor.ghost_win11.status -ne "skipped")) { $rapor.exit_code = 2 }
    else { $rapor.exit_code = 0 }

    Save-Report -TargetRoot $usbRoot
    Write-Baslik "TAMAMLANDI - Cikis Kodu: $($rapor.exit_code)"
    Write-Host "Rapor: $(Join-Path $stageDir 'USB_HAZIRLIK_RAPORU.json')" -ForegroundColor Cyan
    Write-Host "0 = Tamami hazir | 2 = Yalnizca Ghost ISO bekleniyor | 1 = Zorunlu indirme hatasi" -ForegroundColor Yellow
    exit $rapor.exit_code
} catch {
    $rapor.exit_code = 1
    $rapor.error = $_.Exception.Message
    Save-Report -TargetRoot $usbRoot
    Write-Host "[FATAL] $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

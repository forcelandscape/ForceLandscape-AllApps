$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Baslik([string]$Metin) {
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host " $Metin" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
}

function Get-USBDrive {
    Write-Host ""
    Write-Host "=== Takili USB Diskler ===" -ForegroundColor Cyan
    $secenekler = @()
    try {
        $usbDisks = Get-Disk | Where-Object { $_.BusType -eq 'USB' -and $_.OperationalStatus -eq 'Online' }
        foreach ($d in $usbDisks) {
            $parts = Get-Partition -DiskNumber $d.Number -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter }
            foreach ($p in $parts) {
                $vol = Get-Volume -DriveLetter $p.DriveLetter -ErrorAction SilentlyContinue
                $gb = [math]::Round($p.Size / 1GB, 1)
                $label = if ($vol) { $vol.FileSystemLabel } else { "" }
                $harfStr = [string]$p.DriveLetter
                Write-Host ("  [{0}:]  {1}  |  {2} GB  |  Etiket: {3}" -f $harfStr, $d.FriendlyName, $gb, $label) -ForegroundColor Yellow
                $secenekler += $harfStr
            }
        }
    } catch {
        Write-Host "Otomatik disk listesi alinamadi, manuel harf girebilirsin." -ForegroundColor DarkYellow
    }

    if ($secenekler.Count -eq 0) {
        Write-Host "Listede USB disk gorunmuyor (USB takili degilse tak!)." -ForegroundColor Red
    }
    $giris = Read-Host "Ventoy USB surucu harfini yaz (sadece harf, ornek: E)"
    if ([string]::IsNullOrWhiteSpace($giris)) { return $null }
    $harf = $giris.Trim().TrimEnd(':').ToUpper()
    if ($harf -notmatch '^[A-Z]$') {
        Write-Host "Gecersiz surucu harfi." -ForegroundColor Red
        return $null
    }
    if (-not (Test-Path "${harf}:\")) {
        Write-Host "Boyle bir surucu yok: ${harf}:" -ForegroundColor Red
        return $null
    }
    if ($harf -eq "C") {
        Write-Host "C: sistem surucusu! Isleme devam edilmedi." -ForegroundColor Red
        return $null
    }
    if ($secenekler.Count -gt 0 -and ($secenekler -notcontains $harf)) {
        $onay = Read-Host "${harf}: USB listesinde gorunmuyor. Devam etmek icin buyuk harfle EVET yaz"
        if ($onay -cne "EVET") { return $null }
    }
    return "${harf}:"
}

function Write-Utf8NoBom([string]$Path, [string]$Content) {
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function New-UrlShortcut([string]$Path, [string]$Url) {
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $icerik = "[InternetShortcut]`r`nURL=$Url`r`n"
    [System.IO.File]::WriteAllText($Path, $icerik, [System.Text.Encoding]::ASCII)
}

function Get-VerifiedFile {
    param(
        [Parameter(Mandatory=$true)][string]$Url,
        [Parameter(Mandatory=$true)][string]$OutFile,
        [string]$Sha256 = "",
        [string]$FallbackUrl = ""
    )
    $dir = Split-Path -Parent $OutFile
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $ad = Split-Path -Leaf $OutFile

    if ((Test-Path -LiteralPath $OutFile) -and $Sha256) {
        Write-Host "Dosya zaten var, SHA-256 kontrol ediliyor: $ad" -ForegroundColor Cyan
        $mevcut = (Get-FileHash -LiteralPath $OutFile -Algorithm SHA256).Hash
        if ($mevcut -ieq $Sha256) {
            Write-Host "  [OK] Dosya zaten inmis ve saglam, atlaniyor." -ForegroundColor Green
            return $true
        }
    }

    $hedefler = @($Url)
    if ($FallbackUrl) { $hedefler += $FallbackUrl }
    $indirildi = $false
    foreach ($u in $hedefler) {
        Write-Host "Indiriliyor: $ad" -ForegroundColor Cyan
        Write-Host "  Kaynak: $u" -ForegroundColor DarkGray
        & curl.exe -fL --retry 2 --connect-timeout 20 -C - -o "$OutFile" "$u"
        if ($LASTEXITCODE -eq 0) { $indirildi = $true; break }
        Write-Host "  Devam ettirme (resume) basarisiz, temizden deneniyor..." -ForegroundColor Yellow
        & curl.exe -fL --retry 2 --connect-timeout 20 -o "$OutFile" "$u"
        if ($LASTEXITCODE -eq 0) { $indirildi = $true; break }
    }
    if (-not $indirildi) {
        Write-Host "  [HATA] Indirilemedi: $ad" -ForegroundColor Red
        return $false
    }
    if ($Sha256) {
        Write-Host "  SHA-256 dogrulaniyor..." -ForegroundColor Cyan
        $hash = (Get-FileHash -LiteralPath $OutFile -Algorithm SHA256).Hash
        if ($hash -ine $Sha256) {
            Write-Host "  [HATA] SHA-256 uyusmadi! Bozuk/eksik inme. Dosya .bozuk olarak ayrildi: $ad" -ForegroundColor Red
            Move-Item -LiteralPath $OutFile -Destination "${OutFile}.bozuk" -Force
            return $false
        }
        Write-Host "  [OK] SHA-256 dogrulandi!" -ForegroundColor Green
    }
    return $true
}

function Backup-CurrentPcDrivers {
    param([Parameter(Mandatory=$true)][string]$UsbRoot)
    $hedefKok = Join-Path $UsbRoot "Suruculer"
    $yedekDizin = Join-Path $hedefKok "00_Bu_PC_Yedek"
    New-Item -ItemType Directory -Path $yedekDizin -Force | Out-Null

    $cs = Get-CimInstance Win32_ComputerSystem
    $bb = Get-CimInstance Win32_BaseBoard
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $gpu = Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }
    $net = Get-CimInstance Win32_NetworkAdapter | Where-Object { $_.PhysicalAdapter -and $_.PNPDeviceID } | ForEach-Object { "$($_.Name) [$($_.PNPDeviceID)]" }
    $ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)

    $uretici = "$($cs.Manufacturer)".Trim()
    $model = "$($cs.Model)".Trim()
    if ($model -match 'To Be Filled|Default string|System Product Name' -or [string]::IsNullOrWhiteSpace($model)) {
        $model = "$($bb.Product)".Trim()
    }
    $anakart = "$($bb.Manufacturer) $($bb.Product)".Trim()

    $resmiUrl = ""
    $uLow = "$uretici $anakart".ToLower()
    if ($uLow -match 'dell') { $resmiUrl = "https://www.dell.com/support/home/tr-tr?app=drivers" }
    elseif ($uLow -match 'hewlett|hp inc|\bhp\b') { $resmiUrl = "https://support.hp.com/tr-tr/drivers" }
    elseif ($uLow -match 'lenovo') { $resmiUrl = "https://pcsupport.lenovo.com/tr/tr/" }
    elseif ($uLow -match 'asus') { $resmiUrl = "https://www.asus.com/tr/support/download-center/" }
    elseif ($uLow -match 'micro-star|msi') { $resmiUrl = "https://www.msi.com/support/download" }
    elseif ($uLow -match 'gigabyte') { $resmiUrl = "https://www.gigabyte.com/tr/Support" }
    elseif ($uLow -match 'asrock') { $resmiUrl = "https://www.asrock.com/support/index.tr.asp" }
    elseif ($uLow -match 'acer') { $resmiUrl = "https://www.acer.com/tr-tr/support/drivers-and-manuals" }
    elseif ($uLow -match 'monster') { $resmiUrl = "https://www.monsternotebook.com.tr/" }
    elseif ($uLow -match 'casper') { $resmiUrl = "https://www.casper.com.tr/" }
    elseif ($uLow -match 'huawei|matebook') { $resmiUrl = "https://consumer.huawei.com/tr/support/" }

    $aramaSorgu = [uri]::EscapeDataString("$uretici $model official drivers download")
    $aramaUrl = "https://www.google.com/search?q=$aramaSorgu"
    if (-not $resmiUrl) { $resmiUrl = $aramaUrl }

    New-UrlShortcut -Path (Join-Path $hedefKok "BU_PC_RESMI_SURUCU_SAYFASI.url") -Url $resmiUrl
    New-UrlShortcut -Path (Join-Path $hedefKok "BU_PC_MODEL_ARAMA_YEDEK.url") -Url $aramaUrl

    $netLines = ($net | ForEach-Object { "  - $_" }) -join "`r`n"
    $rapor = @"
BU BILGISAYARIN DONANIM RAPORU
Tarih: $(Get-Date -Format "yyyy-MM-dd HH:mm")
==================================================
Uretici / Marka : $uretici
Model           : $model
Anakart         : $anakart
Islemci         : $($cpu.Name)
RAM             : $ramGB GB
Ekran Kartlari  : $($gpu -join ' | ')

Ag Kartlari (Wi-Fi / LAN - PCI ID'leri ile):
$netLines

Resmi Surucu Sayfasi: $resmiUrl
Model Arama Linki   : $aramaUrl

FORMAT SONRASI:
1) 'Suruculeri_Topluca_Yukle_YONETICI.bat' dosyasini yonetici calistir.
2) Ekran kartini resmi sitesinden guncel kur.
3) Eksik kalirsa BU_PC_RESMI_SURUCU_SAYFASI.url ac ve modeli arat.
"@
    [System.IO.File]::WriteAllText((Join-Path $hedefKok "Donanim_Bilgisi.txt"), $rapor, (New-Object System.Text.UTF8Encoding($true)))

    $logYolu = Join-Path $hedefKok "Surucu_Yedekleme_Log.txt"
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { & pnputil.exe /export-driver "*" "$yedekDizin" 2>&1 | Out-File -FilePath $logYolu -Encoding utf8 } finally { $ErrorActionPreference = $prevEap }
    $sayac = (Get-ChildItem -Path $yedekDizin -Filter "*.inf" -Recurse -ErrorAction SilentlyContinue | Measure-Object).Count
    return @{
        exported_inf_count = $sayac
        manufacturer       = $uretici
        model              = $model
        motherboard        = $anakart
        official_url       = $resmiUrl
    }
}

function Sync-UsbTemplates {
    param(
        [Parameter(Mandatory=$true)][string]$PaketKok,
        [Parameter(Mandatory=$true)][string]$UsbRoot
    )
    $sablon = Join-Path $PaketKok "sablon"
    foreach ($alt in @("_Menu", "Format_Sonrasi", "Format_Oncesi", "Cift_Boot", "Yedekler", "Suruculer", "Linux_Kurulum_Sonrasi", "_Linkler", "ventoy\themes\GhostRescue", "ventoy\answer_files")) {
        $kaynak = Join-Path $sablon $alt
        if (Test-Path -LiteralPath $kaynak) {
            $hedef = Join-Path $UsbRoot $alt
            New-Item -ItemType Directory -Path $hedef -Force | Out-Null
            Copy-Item -Path (Join-Path $kaynak "*") -Destination $hedef -Recurse -Force
        }
    }
    # Programlar altindaki katalog/baslaticilar birlestirilir; indirilmis ikili klasorler (Tasinabilir\FanControl vb.) SILINMEZ!
    $progSablon = Join-Path $sablon "Programlar"
    if (Test-Path -LiteralPath $progSablon) {
        New-Item -ItemType Directory -Path (Join-Path $UsbRoot "Programlar") -Force | Out-Null
        Copy-Item -Path (Join-Path $progSablon "*") -Destination (Join-Path $UsbRoot "Programlar") -Recurse -Force
    }
    $anaMenu = Join-Path $sablon "0_BASLA_USB_ANA_MENU_YONETICI.bat"
    if (Test-Path -LiteralPath $anaMenu) {
        Copy-Item -LiteralPath $anaMenu -Destination (Join-Path $UsbRoot "0_BASLA_USB_ANA_MENU_YONETICI.bat") -Force
    }
    foreach ($doc in @(
        @{ s = "AG_TALIMATI.md"; d = "AG_TALIMATI.md" },
        @{ s = "0_ONCE_BUNU_OKU.txt"; d = "BENI_OKU.txt" },
        @{ s = "manifest.json"; d = "_Linkler\manifest.json" },
        @{ s = "ek_manifest.json"; d = "_Linkler\ek_manifest.json" },
        @{ s = "v4_manifest.json"; d = "_Linkler\v4_manifest.json" },
        @{ s = "v5_manifest.json"; d = "_Linkler\v5_manifest.json" },
        @{ s = "OKU_V5_YENI_SENARYOLAR_VE_WINUTIL.txt"; d = "OKU_V5_YENI_SENARYOLAR_VE_WINUTIL.txt" },
        @{ s = "OKU_GHOST_WIN11_VE_CIFT_BOOT.txt"; d = "OKU_GHOST_WIN11_VE_CIFT_BOOT.txt" },
        @{ s = "AG_PROMPT_KOPYALA.txt"; d = "_Linkler\AG_PROMPT_KOPYALA.txt" }
    )) {
        $src = Join-Path $PaketKok $doc.s
        if (Test-Path -LiteralPath $src) {
            $dst = Join-Path $UsbRoot $doc.d
            New-Item -ItemType Directory -Path (Split-Path -Parent $dst) -Force | Out-Null
            Copy-Item -LiteralPath $src -Destination $dst -Force
        }
    }
}

function Set-VentoyConfig {
    param(
        [Parameter(Mandatory=$true)][string]$PaketKok,
        [Parameter(Mandatory=$true)][string]$UsbRoot
    )
    $hedef = Join-Path $UsbRoot "ventoy\ventoy.json"
    New-Item -ItemType Directory -Path (Split-Path -Parent $hedef) -Force | Out-Null
    $sablonTxt = [System.IO.File]::ReadAllText((Join-Path $PaketKok "sablon\ventoy.json"), [System.Text.Encoding]::UTF8)
    $sablon = $sablonTxt | ConvertFrom-Json

    function Test-UsbRelFile([string]$VentoyPath) {
        if ([string]::IsNullOrWhiteSpace($VentoyPath)) { return $false }
        $rel = $VentoyPath.TrimStart("/").Replace("/", "\")
        return (Test-Path -LiteralPath (Join-Path $UsbRoot $rel) -PathType Leaf)
    }

    $mevcut = $null
    if (Test-Path -LiteralPath $hedef) {
        Copy-Item -LiteralPath $hedef -Destination ($hedef + ".yedek_" + (Get-Date -Format "yyyyMMdd_HHmmss")) -Force
        try { $mevcut = [System.IO.File]::ReadAllText($hedef, [System.Text.Encoding]::UTF8) | ConvertFrom-Json } catch { $mevcut = $null }
    }

    $birlesik = [ordered]@{}
    if ($mevcut) {
        foreach ($pr in $mevcut.PSObject.Properties) { $birlesik[$pr.Name] = $pr.Value }
    }

    $ctrlMap = [ordered]@{}
    if ($birlesik.Contains("control")) {
        foreach ($c in @($birlesik["control"])) {
            foreach ($pr in $c.PSObject.Properties) {
                if ($pr.Name -ne "VTOY_TIMEOUT") { $ctrlMap[$pr.Name] = [string]$pr.Value }
            }
        }
    }
    foreach ($c in $sablon.control) {
        foreach ($pr in $c.PSObject.Properties) { $ctrlMap[$pr.Name] = [string]$pr.Value }
    }
    if ($ctrlMap.Contains("VTOY_DEFAULT_IMAGE") -and -not (Test-UsbRelFile $ctrlMap["VTOY_DEFAULT_IMAGE"])) {
        $ctrlMap.Remove("VTOY_DEFAULT_IMAGE")
    }
    $ctrlList = New-Object System.Collections.Generic.List[object]
    foreach ($k in $ctrlMap.Keys) { $ctrlList.Add([ordered]@{ $k = $ctrlMap[$k] }) }
    $birlesik["control"] = [object[]]$ctrlList.ToArray()

    $temaYolu = [string]$sablon.theme.file
    if (Test-UsbRelFile $temaYolu) {
        $birlesik["theme"] = $sablon.theme
    } elseif ($birlesik.Contains("theme") -and "$($birlesik['theme'].file)" -like "*GhostRescue*") {
        $birlesik.Remove("theme")
    }

    $tipMap = [ordered]@{}
    if ($birlesik.Contains("menu_tip") -and $birlesik["menu_tip"].tips) {
        foreach ($t in @($birlesik["menu_tip"].tips)) {
            if ($t.image -and (Test-UsbRelFile ([string]$t.image))) { $tipMap[[string]$t.image] = $t }
        }
    }
    foreach ($t in $sablon.menu_tip.tips) {
        if (Test-UsbRelFile ([string]$t.image)) { $tipMap[[string]$t.image] = $t }
    }
    if ($tipMap.Count -gt 0) {
        $birlesik["menu_tip"] = [ordered]@{
            left  = [string]$sablon.menu_tip.left
            top   = [string]$sablon.menu_tip.top
            color = [string]$sablon.menu_tip.color
            tips  = [object[]]@($tipMap.Values)
        }
    } else {
        $birlesik.Remove("menu_tip")
    }

    $aliasMap = [ordered]@{}
    foreach ($t in $sablon.menu_alias) {
        if (Test-UsbRelFile ([string]$t.image)) { $aliasMap[[string]$t.image] = $t }
    }
    if ($birlesik.Contains("menu_alias")) {
        foreach ($t in @($birlesik["menu_alias"])) {
            if ($t.image -and (Test-UsbRelFile ([string]$t.image)) -and -not $aliasMap.Contains([string]$t.image)) {
                $aliasMap[[string]$t.image] = $t
            }
        }
    }
    if ($aliasMap.Count -gt 0) { $birlesik["menu_alias"] = [object[]]@($aliasMap.Values) } else { $birlesik.Remove("menu_alias") }

    $classMap = [ordered]@{}
    if ($birlesik.Contains("menu_class")) {
        foreach ($t in @($birlesik["menu_class"])) { if ($t.key) { $classMap[[string]$t.key] = $t } }
    }
    foreach ($t in $sablon.menu_class) { $classMap[[string]$t.key] = $t }
    $birlesik["menu_class"] = [object[]]@($classMap.Values)

    # ================= v5: auto_install & persistence GUVENLI birlestirme =================
    # KURAL 1: Sadece USB'de gercekten VAR OLAN ISO + sablon/backend dosyalari baglanir.
    # KURAL 2: autosel HER ZAMAN 0 (varsayilan secenek = sablon/persistence OLMADAN normal acilis).
    # KURAL 3: timeout HER ZAMAN 0 (menude suresiz bekler; asla kendi kendine cevap dosyasi secmez).
    $v5Man = $null
    $v5Yol = Join-Path $PaketKok "v5_manifest.json"
    if (Test-Path -LiteralPath $v5Yol) {
        try { $v5Man = [System.IO.File]::ReadAllText($v5Yol, [System.Text.Encoding]::UTF8) | ConvertFrom-Json } catch { $v5Man = $null }
    }

    $aiMap = [ordered]@{}
    if ($birlesik.Contains("auto_install")) {
        foreach ($ai in @($birlesik["auto_install"])) {
            $imgs = @($ai.image | Where-Object { $_ -and (Test-UsbRelFile ([string]$_)) })
            if ($ai.image -is [string]) { $imgs = if (Test-UsbRelFile ([string]$ai.image)) { @([string]$ai.image) } else { @() } }
            $tmpls = @($ai.template | Where-Object { $_ -and (Test-UsbRelFile ([string]$_)) })
            if ($imgs.Count -gt 0 -and $tmpls.Count -gt 0) {
                $imgKey = if ($ai.image -is [string]) { [string]$ai.image } else { ($imgs -join "|") }
                $aiMap[$imgKey] = [ordered]@{
                    image    = $(if ($ai.image -is [string]) { [string]$ai.image } else { [object[]]$imgs })
                    template = [object[]]$tmpls
                    autosel  = 0
                    timeout  = 0
                }
            }
        }
    }
    if ($v5Man -and $v5Man.ventoy_answer_files) {
        $byIso = [ordered]@{}
        foreach ($af in $v5Man.ventoy_answer_files) {
            if (-not (Test-UsbRelFile ([string]$af.path))) { continue }
            foreach ($iso in @($af.applies_to)) {
                if (-not (Test-UsbRelFile ([string]$iso))) { continue }
                if (-not $byIso.Contains([string]$iso)) { $byIso[[string]$iso] = New-Object System.Collections.Generic.List[string] }
                if (-not $byIso[[string]$iso].Contains([string]$af.path)) { $byIso[[string]$iso].Add([string]$af.path) }
            }
        }
        foreach ($iso in $byIso.Keys) {
            $aiMap[$iso] = [ordered]@{
                image    = [string]$iso
                template = [object[]]@($byIso[$iso].ToArray())
                autosel  = 0
                timeout  = 0
            }
        }
    }
    if ($aiMap.Count -gt 0) { $birlesik["auto_install"] = [object[]]@($aiMap.Values) } else { $birlesik.Remove("auto_install") }

    $persList = New-Object System.Collections.Generic.List[object]
    if ($birlesik.Contains("persistence")) {
        foreach ($pe in @($birlesik["persistence"])) {
            $bkOk = $false
            foreach ($bk in @($pe.backend)) { if ($bk -and (Test-UsbRelFile ([string]$bk))) { $bkOk = $true } }
            if ($pe.image -and (Test-UsbRelFile ([string]$pe.image)) -and $bkOk) {
                $persList.Add([ordered]@{ image = [string]$pe.image; backend = $pe.backend; autosel = 0; timeout = 0 })
            }
        }
    }
    if ($v5Man -and $v5Man.ventoy_persistence_optional) {
        $po = $v5Man.ventoy_persistence_optional
        if ((Test-UsbRelFile ([string]$po.image)) -and (Test-UsbRelFile ([string]$po.backend))) {
            $zaten = @($persList | Where-Object { $_.image -eq [string]$po.image }).Count -gt 0
            if (-not $zaten) {
                $persList.Add([ordered]@{ image = [string]$po.image; backend = [string]$po.backend; autosel = 0; timeout = 0 })
            }
        }
    }
    if ($persList.Count -gt 0) { $birlesik["persistence"] = [object[]]$persList.ToArray() } else { $birlesik.Remove("persistence") }

    $jsonOut = $birlesik | ConvertTo-Json -Depth 10
    $check = $jsonOut | ConvertFrom-Json
    if ($check.control -isnot [array] -or $check.menu_class -isnot [array]) {
        throw "ventoy.json dizi dogrulamasi basarisiz; eski dosyaya dokunulmadi."
    }
    if ($birlesik.Contains("menu_tip") -and ($check.menu_tip.tips -isnot [array])) {
        throw "ventoy.json menu_tip.tips dizi degil; eski dosyaya dokunulmadi."
    }
    if ($birlesik.Contains("menu_alias") -and ($check.menu_alias -isnot [array])) {
        throw "ventoy.json menu_alias dizi degil; eski dosyaya dokunulmadi."
    }
    if ($birlesik.Contains("auto_install")) {
        if ($check.auto_install -isnot [array]) { throw "ventoy.json auto_install dizi degil." }
        foreach ($cai in @($check.auto_install)) {
            if ([int]$cai.autosel -ne 0 -or [int]$cai.timeout -ne 0) { throw "auto_install guvenlik kilidi (autosel=0, timeout=0) bozuldu!" }
        }
    }
    if ($birlesik.Contains("persistence")) {
        if ($check.persistence -isnot [array]) { throw "ventoy.json persistence dizi degil." }
        foreach ($cpe in @($check.persistence)) {
            if ([int]$cpe.autosel -ne 0 -or [int]$cpe.timeout -ne 0) { throw "persistence guvenlik kilidi (autosel=0, timeout=0) bozuldu!" }
        }
    }
    Write-Utf8NoBom -Path $hedef -Content $jsonOut
}
# ================= v4: Ghost Win10 + Win11 ortak dogrulama =================
function Get-PixeldrainFile {
    param([string]$UrlOrId, [string]$OutFile, [object]$ExpectedInfo)
    $m = [regex]::Match($UrlOrId, "(?:pixeldrain\.com/(?:u|api/file|l)/)?([A-Za-z0-9]{6,})")
    if (-not $m.Success) { return $false }
    $fid = $m.Groups[1].Value
    $infoUrl = "https://pixeldrain.com/api/file/$fid/info"
    $dlUrl = "https://pixeldrain.com/api/file/$fid"
    try {
        $info = Invoke-RestMethod -Uri $infoUrl -TimeoutSec 30 -UseBasicParsing
        if (-not $info.success -or -not $info.can_download) {
            Write-Host "  [HATA] Pixeldrain dosyasi indirilemiyor: $($info.availability_message)" -ForegroundColor Red
            return $false
        }
        if ($ExpectedInfo) {
            if ([int64]$info.size -ne [int64]$ExpectedInfo.expected_size -or "$($info.hash_sha256)".ToLower() -ne "$($ExpectedInfo.expected_sha256)".ToLower()) {
                Write-Host "  [RED] Pixeldrain /info SHA-256 veya boyut beklenen degerden farkli!" -ForegroundColor Red
                return $false
            }
        }
        Write-Host "  Pixeldrain dogrudan API indiriliyor: $($info.name) ($([math]::Round($info.size/1GB,2)) GB)" -ForegroundColor Cyan
        return (Get-VerifiedFile -Url $dlUrl -OutFile $OutFile -Sha256 "$($info.hash_sha256)")
    } catch {
        Write-Host "  Pixeldrain hatasi (gunluk 6 GB/IP limiti dolmus olabilir): $($_.Exception.Message)" -ForegroundColor DarkYellow
        return $false
    }
}

function Get-GhostPasswords {
    param([object]$Rel, [object]$ReleaseSet)
    if ($Rel -and ($Rel.PSObject.Properties.Name -contains "extract_password_candidates") -and $Rel.extract_password_candidates) {
        return @($Rel.extract_password_candidates | ForEach-Object { [string]$_ })
    }
    if ($ReleaseSet -and ($ReleaseSet.PSObject.Properties.Name -contains "extract_password_candidates") -and $ReleaseSet.extract_password_candidates) {
        return @($ReleaseSet.extract_password_candidates | ForEach-Object { [string]$_ })
    }
    $rName = if ($Rel) { [string]$Rel.release } else { "" }
    if ($rName -match "W11|24H2|25H2") { return @("", "24h2", "25h2") }
    if ($rName -match "^U44") { return @("", "aiou44") }
    if ($rName -match "^U43") { return @("", "aiou43") }
    if ($rName -match "^U32") { return @("", "aiou32", "aiou32-2") }
    return @("", "aiou44", "aiou43", "aiou32", "24h2")
}

function Expand-7zWithCandidates {
    param([string]$SevenZipExe, [string]$Archive, [string]$OutDir, [object]$Rel, [object]$ReleaseSet = $null)
    $passes = Get-GhostPasswords -Rel $Rel -ReleaseSet $ReleaseSet
    foreach ($pw in $passes) {
        if (Test-Path -LiteralPath $OutDir) { Remove-Item -LiteralPath $OutDir -Recurse -Force -ErrorAction SilentlyContinue }
        New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
        if ([string]::IsNullOrEmpty($pw)) {
            & $SevenZipExe x "$Archive" "-o$OutDir" -y | Out-Null
        } else {
            & $SevenZipExe x "$Archive" "-o$OutDir" "-p$pw" -y | Out-Null
        }
        if ($LASTEXITCODE -eq 0 -and (Get-ChildItem -Path $OutDir -Filter "*.iso" -Recurse -ErrorAction SilentlyContinue)) {
            return $true
        }
    }
    return $false
}

function Test-GhostIsoMd5 {
    param([string]$IsoPath, [object]$ReleaseSet)
    if (-not (Test-Path -LiteralPath $IsoPath)) { return $null }
    $fi = Get-Item -LiteralPath $IsoPath
    if ($fi.Length -lt 2GB) { return $null }
    $md5 = (Get-FileHash -LiteralPath $IsoPath -Algorithm MD5).Hash.ToLower()
    foreach ($rel in $ReleaseSet.accepted_releases) {
        $valid = @(([string]$rel.iso_md5).ToLower())
        if ($rel.PSObject.Properties.Name -contains "iso_md5_home" -and $rel.iso_md5_home) {
            $valid += ([string]$rel.iso_md5_home).ToLower()
        }
        if ($valid -contains $md5) {
            return @{ release = [string]$rel.release; md5 = $md5; detail = "Resmi ISO MD5 dogrulandi." }
        }
    }
    return $null
}

function Protect-UnverifiedGhostTarget {
    param([string]$TargetIso)
    if (-not (Test-Path -LiteralPath $TargetIso)) { return }
    $yedek = "$TargetIso.REDDEDILDI_MD5_YEDEK"
    Write-Host "  [UYARI] Hedefte MD5'i resmi olmayan eski bir dosya var. SILINMIYOR; Ventoy acmasin diye yedek adina tasiniyor:" -ForegroundColor Yellow
    Write-Host "          $yedek" -ForegroundColor Yellow
    Move-Item -LiteralPath $TargetIso -Destination $yedek -Force
}

function Test-GhostReleaseAndExtract {
    param(
        [string]$CandidateFile,
        [string]$SevenZipExe,
        [string]$TargetIso,
        [object]$ReleaseSet,
        [string]$StageDir,
        [string]$Tag = "Ghost"
    )
    if (-not (Test-Path -LiteralPath $CandidateFile)) { return $null }
    if ($CandidateFile -like "*.REDDEDILDI_MD5_YEDEK") { return $null }
    $fi = Get-Item -LiteralPath $CandidateFile
    if ($fi.Length -lt 2GB) {
        Write-Host "  [RED] Dosya 2 GB'tan kucuk (HTML veya sahte indirici olabilir): $($fi.Name)" -ForegroundColor Red
        return $null
    }
    Write-Host "  $Tag MD5 hesaplaniyor: $($fi.Name) ($([math]::Round($fi.Length/1GB,2)) GB)" -ForegroundColor Cyan
    $md5 = (Get-FileHash -LiteralPath $CandidateFile -Algorithm MD5).Hash.ToLower()
    $releases = $ReleaseSet.accepted_releases

    foreach ($rel in $releases) {
        $validIsos = @(([string]$rel.iso_md5).ToLower())
        if ($rel.PSObject.Properties.Name -contains "iso_md5_home" -and $rel.iso_md5_home) {
            $validIsos += ([string]$rel.iso_md5_home).ToLower()
        }
        if ($validIsos -contains $md5) {
            if ([System.IO.Path]::GetFullPath($CandidateFile) -ne [System.IO.Path]::GetFullPath($TargetIso)) {
                if (Test-Path -LiteralPath $TargetIso) { Protect-UnverifiedGhostTarget -TargetIso $TargetIso }
                Copy-Item -LiteralPath $CandidateFile -Destination $TargetIso -Force
            }
            $dstMd5 = (Get-FileHash -LiteralPath $TargetIso -Algorithm MD5).Hash.ToLower()
            if ($dstMd5 -ne $md5) { throw "Kopya sonrasi hedef ISO MD5 dogrulamasi basarisiz: $TargetIso" }
            return @{ release = [string]$rel.release; md5 = $md5; detail = "Resmi ISO MD5 eslesti." }
        }
    }

    $matchedRel = $null
    $matchWhy = ""
    foreach ($rel in $releases) {
        $valid7z = @(([string]$rel.archive_7z_md5).ToLower())
        if ($rel.PSObject.Properties.Name -contains "extra_archive_7z_md5" -and $rel.extra_archive_7z_md5) {
            foreach ($x in @($rel.extra_archive_7z_md5)) { $valid7z += ([string]$x).ToLower() }
        }
        if ($valid7z -contains $md5) {
            $matchedRel = $rel
            $matchWhy = "Resmi 7z MD5 eslesti"
            break
        }
        if ($rel.PSObject.Properties.Name -contains "pixeldrain_mirror" -and $rel.pixeldrain_mirror) {
            $pm = $rel.pixeldrain_mirror
            if ($fi.Length -eq [int64]$pm.expected_size) {
                Write-Host "  Boyut eslesti, Pixeldrain SHA-256 dogrulaniyor..." -ForegroundColor Cyan
                $sha = (Get-FileHash -LiteralPath $CandidateFile -Algorithm SHA256).Hash.ToLower()
                if ($sha -eq ([string]$pm.expected_sha256).ToLower()) {
                    $matchedRel = $rel
                    $matchWhy = "Pixeldrain SHA-256 + boyut eslesti (icindeki ISO ayrica resmi MD5 ile dogrulanacak)"
                    break
                }
            }
        }
    }

    if (-not $matchedRel) {
        Write-Host "  [RED] MD5 ($md5) bilinen resmi/Pixeldrain $Tag degerleriyle ESLESMIYOR. USB'ye kopyalanmadi!" -ForegroundColor Red
        return $null
    }

    Write-Host "  [OK] $matchWhy ($($matchedRel.release)). Sifre adaylari denenerek ISO cikariliyor..." -ForegroundColor Green
    $needBytes = [int64]([math]::Max($fi.Length, 5GB) + 1GB)
    $usbRootPath = [System.IO.Path]::GetPathRoot($TargetIso)
    $usbFree = 0
    try { $usbFree = (Get-PSDrive -Name $usbRootPath.TrimEnd(":", "\") -ErrorAction Stop).Free } catch { $usbFree = 0 }
    if ($usbFree -gt 0 -and $usbFree -lt $needBytes) {
        Write-Host "  [HATA] USB uzerinde yeterli bos alan yok! Gereken: $([math]::Round($needBytes/1GB,1)) GB, Bos: $([math]::Round($usbFree/1GB,1)) GB" -ForegroundColor Red
        return $null
    }
    $stageFree = 0
    try { $stageFree = (Get-PSDrive -Name ([System.IO.Path]::GetPathRoot($StageDir)).TrimEnd(":", "\") -ErrorAction Stop).Free } catch { $stageFree = 0 }
    $exBase = $StageDir
    if ($stageFree -gt 0 -and $stageFree -lt $needBytes -and $usbFree -gt ($needBytes * 2)) {
        Write-Host "  [BILGI] Sistem diskinde yer az ($([math]::Round($stageFree/1GB,1)) GB); gecici cikarma USB uzerinde yapilacak." -ForegroundColor Yellow
        $exBase = Join-Path $usbRootPath "_AG_Gecici_Cikarma"
    }
    $exDir = Join-Path $exBase ($Tag + "_Extract")
    try {
        $extOk = Expand-7zWithCandidates -SevenZipExe $SevenZipExe -Archive $CandidateFile -OutDir $exDir -Rel $matchedRel -ReleaseSet $ReleaseSet
        $iso = Get-ChildItem -Path $exDir -Filter "*.iso" -Recurse -ErrorAction SilentlyContinue | Sort-Object Length -Descending | Select-Object -First 1
        if (-not $extOk -or -not $iso) {
            Write-Host "  [HATA] Arsivden ISO cikmadi (yanlis/bozuk arsiv veya sifre)." -ForegroundColor Red
            return $null
        }
        $isoMd5 = (Get-FileHash -LiteralPath $iso.FullName -Algorithm MD5).Hash.ToLower()
        $validInner = @(([string]$matchedRel.iso_md5).ToLower())
        if ($matchedRel.PSObject.Properties.Name -contains "iso_md5_home" -and $matchedRel.iso_md5_home) {
            $validInner += ([string]$matchedRel.iso_md5_home).ToLower()
        }
        if ($validInner -notcontains $isoMd5) {
            Write-Host "  [RED] Cikan ISO'nun MD5'i ($isoMd5) resmi Ghost Spectre degeriyle uyusmadi! USB'ye kopyalanmadi." -ForegroundColor Red
            return $null
        }
        if (Test-Path -LiteralPath $TargetIso) { Protect-UnverifiedGhostTarget -TargetIso $TargetIso }
        Copy-Item -LiteralPath $iso.FullName -Destination $TargetIso -Force
        $finalMd5 = (Get-FileHash -LiteralPath $TargetIso -Algorithm MD5).Hash.ToLower()
        if ($finalMd5 -ne $isoMd5) { throw "USB'ye kopyalanan ISO MD5'i bozuldu! ($finalMd5 != $isoMd5)" }
        return @{ release = [string]$matchedRel.release; md5 = $isoMd5; detail = "Arsiv -> ISO cikarildi; arsiv hash + ic ISO MD5 + USB kopya MD5 dogrulandi." }
    } finally {
        # 5 GB gecici cikarimi sadece basarili kopyadan sonra veya hata durumunda temizle (disk dolmasin)
        if (Test-Path -LiteralPath $exDir) {
            Remove-Item -LiteralPath $exDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        if ($exBase -like "*_AG_Gecici_Cikarma" -and (Test-Path -LiteralPath $exBase) -and -not (Get-ChildItem -LiteralPath $exBase -Force -ErrorAction SilentlyContinue)) {
            Remove-Item -LiteralPath $exBase -Force -ErrorAction SilentlyContinue
        }
    }
}

function Install-GhostFromSources {
    param(
        [Parameter(Mandatory=$true)][string]$Tag,
        [Parameter(Mandatory=$true)][object]$ReleaseSet,
        [Parameter(Mandatory=$true)][string]$TargetIso,
        [Parameter(Mandatory=$true)][string]$SevenZipExe,
        [Parameter(Mandatory=$true)][string]$StageDir,
        [string]$CacheDir,
        [string]$ExplicitPath = "",
        [string]$ExplicitUrl = "",
        [string]$AutoReleaseMatch = "",
        [string]$NameIncludeRegex = "",
        [string]$NameExcludeRegex = "",
        [string[]]$ExtraSearchDirs = @()
    )
    if (-not $CacheDir) { $CacheDir = Join-Path $StageDir "Indirilenler" }
    New-Item -ItemType Directory -Path $CacheDir -Force | Out-Null
    New-Item -ItemType Directory -Path (Split-Path -Parent $TargetIso) -Force | Out-Null

    # 0) USB'de zaten dogrulanmis surum var mi?
    if (Test-Path -LiteralPath $TargetIso) {
        $mevcut = Test-GhostIsoMd5 -IsoPath $TargetIso -ReleaseSet $ReleaseSet
        if ($mevcut) {
            Write-Host "  [OK] USB'de zaten dogrulanmis $Tag var: $($mevcut.release)" -ForegroundColor Green
            return $mevcut
        }
    }

    $denenen = @{}
    # 1) Acik yol
    if ($ExplicitPath -and (Test-Path -LiteralPath $ExplicitPath)) {
        $denenen[$ExplicitPath] = $true
        $r = Test-GhostReleaseAndExtract -CandidateFile $ExplicitPath -SevenZipExe $SevenZipExe -TargetIso $TargetIso -ReleaseSet $ReleaseSet -StageDir $StageDir -Tag $Tag
        if ($r) { return $r }
    }

    # 2) Acik URL
    if ($ExplicitUrl) {
        $gDl = Join-Path $CacheDir ($Tag + "_Indirilen.bin")
        $got = $false
        if ($ExplicitUrl -match "drive\.google\.com|docs\.google\.com") {
            if (Get-Command Get-GoogleDriveFile -ErrorAction SilentlyContinue) {
                $got = Get-GoogleDriveFile -UrlOrId $ExplicitUrl -OutFile $gDl
            }
        } elseif ($ExplicitUrl -match "pixeldrain\.com") {
            $expPm = $null
            foreach ($rel in $ReleaseSet.accepted_releases) {
                if ($rel.PSObject.Properties.Name -contains "pixeldrain_mirror" -and $rel.pixeldrain_mirror -and $ExplicitUrl -match [regex]::Escape($rel.pixeldrain_mirror.page.Split("/")[-1])) {
                    $expPm = $rel.pixeldrain_mirror
                }
            }
            $got = Get-PixeldrainFile -UrlOrId $ExplicitUrl -OutFile $gDl -ExpectedInfo $expPm
        } else {
            $got = Get-VerifiedFile -Url $ExplicitUrl -OutFile $gDl
        }
        if ($got) {
            $r = Test-GhostReleaseAndExtract -CandidateFile $gDl -SevenZipExe $SevenZipExe -TargetIso $TargetIso -ReleaseSet $ReleaseSet -StageDir $StageDir -Tag $Tag
            if ($r) { return $r }
        }
    }

    # 3) Acik istenen otomatik Pixeldrain surumu (ornek: U32-2 veya U33)
    if ($AutoReleaseMatch) {
        $autoRel = $ReleaseSet.accepted_releases | Where-Object { $_.release -match $AutoReleaseMatch -and ($_.PSObject.Properties.Name -contains "pixeldrain_mirror") } | Select-Object -First 1
        if ($autoRel) {
            Write-Baslik "$Tag otomatik Pixeldrain indirmesi: $($autoRel.release)"
            $gDl = Join-Path $CacheDir ([string]$autoRel.archive_filename)
            if (Get-PixeldrainFile -UrlOrId $autoRel.pixeldrain_mirror.direct_api -OutFile $gDl -ExpectedInfo $autoRel.pixeldrain_mirror) {
                $r = Test-GhostReleaseAndExtract -CandidateFile $gDl -SevenZipExe $SevenZipExe -TargetIso $TargetIso -ReleaseSet $ReleaseSet -StageDir $StageDir -Tag $Tag
                if ($r) { return $r }
            }
        }
    }

    # 4) Yerel indirilenler taramasi (indirilmis dosyayi bastan indirmemek icin)
    $up = [Environment]::GetFolderPath("UserProfile")
    $usbKok = [System.IO.Path]::GetPathRoot($TargetIso)
    $aramaYerleri = @((Split-Path -Parent $StageDir), $CacheDir, $usbKok) + @($ExtraSearchDirs)
    if ($up) {
        $aramaYerleri += (Join-Path $up "Downloads")
        $aramaYerleri += (Join-Path $up "Desktop")
        $aramaYerleri += (Join-Path $up "Desktop\Programlar")
    }
    $adaylar = New-Object System.Collections.Generic.List[object]
    foreach ($yer in ($aramaYerleri | Select-Object -Unique)) {
        if ($yer -and (Test-Path -LiteralPath $yer)) {
            foreach ($f in (Get-ChildItem -LiteralPath $yer -File -ErrorAction SilentlyContinue)) {
                if ($f.Length -lt 2GB) { continue }
                if ($denenen.ContainsKey($f.FullName)) { continue }
                $isExt = ($f.Extension -in @(".iso", ".7z", ".rar", ".zip")) -or ($f.Name -match "WPE64$")
                if (-not $isExt) { continue }
                if ($NameIncludeRegex -and ($f.Name -notmatch $NameIncludeRegex)) { continue }
                if ($NameExcludeRegex -and ($f.Name -match $NameExcludeRegex)) { continue }
                $adaylar.Add($f)
            }
        }
    }
    # Once dosya adinda WPE / Ghost / 24H2 / U20 / U33 gecenleri dene
    $sirali = $adaylar | Sort-Object @{ Expression = { if ($_.Name -match "Ghost|WPE|24H2|AIO|U20|U33|U32|U43|U44") { 0 } else { 1 } }; Descending = $false }, @{ Expression = { $_.LastWriteTime }; Descending = $true }
    foreach ($aday in $sirali) {
        $r = Test-GhostReleaseAndExtract -CandidateFile $aday.FullName -SevenZipExe $SevenZipExe -TargetIso $TargetIso -ReleaseSet $ReleaseSet -StageDir $StageDir -Tag $Tag
        if ($r) { return $r }
    }
    return $null
}

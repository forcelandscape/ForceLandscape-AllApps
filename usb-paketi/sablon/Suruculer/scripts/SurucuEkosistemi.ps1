# ============================================================================
#  SurucuEkosistemi.ps1  -  suruculer.json katalog motoru  (surucu-ekosistemi/v1)
#
#  Ortak.ps1'deki Get-VerifiedFile / Write-Utf8NoBom gibi yardimcilari kullanir
#  ama tek basina da calisir (kendi kucuk yardimcilari vardir).
#
#  Bu dosya "surucu var mi yok mu" sorusunu YALAN soylemeden cevaplar:
#    - indirme  -> curl.exe (resume'li), SHA-256 verildiyse zorunlu dogrulama
#    - EXE/MSI  -> Authenticode imza kontrolu + imzaci adi
#    - kurulum  -> pnputil /add-driver ... /install  (INF'ler)
#                  INF yoksa kurucu kendi sessiz parametresiyle
#    - dogrulama-> pnputil /enum-drivers + Get-PnpDevice ile GERCEK durum
# ============================================================================

$script:SurucuKok = $null
$script:Katalog = $null

function Get-SurucuSablonKok {
    # Bu dosya: <paket>\sablon\Suruculer\scripts\SurucuEkosistemi.ps1
    #           veya USB : <usb>\Suruculer\scripts\SurucuEkosistemi.ps1
    return (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
}

function Import-SurucuKatalog {
    param([string]$Kok = "")
    if (-not $Kok) { $Kok = Get-SurucuSablonKok }
    $json = Join-Path $Kok "Suruculer\suruculer.json"
    if (-not (Test-Path -LiteralPath $json)) { $json = Join-Path $Kok "suruculer.json" }
    if (-not (Test-Path -LiteralPath $json)) {
        throw "suruculer.json bulunamadi: $json"
    }
    $script:SurucuKok = $Kok
    $script:SurucuJsonYolu = $json
    $txt = [System.IO.File]::ReadAllText($json, [System.Text.Encoding]::UTF8)
    $script:Katalog = $txt | ConvertFrom-Json
    $script:SurucuDizin = Join-Path $Kok "Suruculer"
    return $script:Katalog
}

function Get-SurucuDizin { return $script:SurucuDizin }

function Get-SurucuKategori {
    param([string]$Id)
    if (-not $script:Katalog) { Import-SurucuKatalog | Out-Null }
    return ($script:Katalog.kategoriler | Where-Object { $_.id -eq $Id } | Select-Object -First 1)
}

function Get-SurucuKayit {
    param([string]$Id)
    if (-not $script:Katalog) { Import-SurucuKatalog | Out-Null }
    return ($script:Katalog.suruculer | Where-Object { $_.id -eq $Id } | Select-Object -First 1)
}

function Get-SurucuKategoriListe { return $script:Katalog.kategoriler }
function Get-SurucuKayitlar { param([string]$Kategori = "")
    if (-not $script:Katalog) { Import-SurucuKatalog | Out-Null }
    if ($Kategori) { return @($script:Katalog.suruculer | Where-Object { $_.kategori -eq $Kategori }) }
    return @($script:Katalog.suruculer)
}

# ---------------------------------------------------------------- yardimcilar
function Write-SurucuSatir([string]$Metin, [string]$Renk = "Gray") {
    Write-Host $Metin -ForegroundColor $Renk
}

function Get-SurucuKayitIzi([object]$Kayit) {
    # Elle kaydedilen dosyanin izini tutar: <id>.kayit.json
    $d = Join-Path $script:SurucuDizin $Kayit.kategori
    return (Join-Path $d ($Kayit.id + ".kayit.json"))
}

function Get-SurucuHedef([object]$Kayit) {
    $d = Join-Path $script:SurucuDizin $Kayit.kategori
    if ($Kayit.PSObject.Properties.Name -contains "dosya" -and $Kayit.dosya) {
        return (Join-Path $d $Kayit.dosya)
    }
    # "page"/"yerel" kayitlarinda dosya adi bilinmez; elle kaydedildiyse izinden okunur
    $iz = Join-Path $d ($Kayit.id + ".kayit.json")
    if (Test-Path -LiteralPath $iz) {
        try {
            $j = [System.IO.File]::ReadAllText($iz, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
            if ($j.dosya) {
                $aday = Join-Path $d $j.dosya
                if (Test-Path -LiteralPath $aday) { return $aday }
            }
        } catch { }
    }
    if ($Kayit.yontem -eq "github" -and $Kayit.PSObject.Properties.Name -contains "github_asset") {
        return (Join-Path $d $Kayit.github_asset)
    }
    $ad = ($Kayit.url -split '/')[-1]
    if (-not $ad -or $ad -notmatch '\.') { $ad = ($Kayit.id + ".url") }
    return (Join-Path $d ($Kayit.id + "_" + $ad))
}

function Test-SurucuImza {
    param([string]$Yol)
    if (-not (Test-Path -LiteralPath $Yol)) { return @{ ok = $false; durum = "yok"; imzaci = "" } }
    if ($Yol -notmatch '(?i)\.(exe|msi|msu|dll|sys|cat)$') {
        return @{ ok = $true; durum = "imza-dogrulanamaz-uzanti"; imzaci = "" }
    }
    try {
        $s = Get-AuthenticodeSignature -LiteralPath $Yol
        $imzaci = ""
        if ($s.SignerCertificate) { $imzaci = [string]$s.SignerCertificate.Subject }
        return @{ ok = ($s.Status -eq "Valid"); durum = [string]$s.Status; imzaci = $imzaci }
    } catch {
        return @{ ok = $false; durum = "hata:" + $_.Exception.Message; imzaci = "" }
    }
}

function Resolve-SurucuGithubAsset {
    # GitHub API'den (token gerekmez) son surumun asset adini/hash'ini bulur.
    param([object]$Kayit)
    $repo = $Kayit.github_repo
    if (-not $repo) { return $null }
    $api = "https://api.github.com/repos/$repo/releases/latest"
    try {
        $js = Invoke-RestMethod -Uri $api -Headers @{ "User-Agent" = "surucu-ekosistemi/6.0"; "Accept" = "application/vnd.github+json" } -TimeoutSec 25
    } catch {
        Write-SurucuSatir ("  [UYARI] GitHub API'ye ulasilamadi (" + $repo + "): " + $_.Exception.Message) "Yellow"
        return $null
    }
    $asset = $null
    if ($Kayit.PSObject.Properties.Name -contains "github_asset" -and $Kayit.github_asset) {
        $asset = $js.assets | Where-Object { $_.name -ieq $Kayit.github_asset } | Select-Object -First 1
    }
    if (-not $asset) { $asset = $js.assets | Where-Object { $_.name -match '(?i)\.(exe|msi|zip)$' } | Select-Object -First 1 }
    if (-not $asset) { return $null }
    return [pscustomobject]@{
        url    = $asset.browser_download_url
        ad     = $asset.name
        boyut  = $asset.size
        sha256 = ($asset.digest -replace '^sha256:', '')
    }
}

function Test-GitHubUlasim {
    try {
        $null = Invoke-RestMethod -Uri "https://api.github.com/rate_limit" -Headers @{ "User-Agent" = "surucu-ekosistemi/6.0" } -TimeoutSec 10
        return $true
    } catch { return $false }
}

# ---------------------------------------------------------------- indirme
function Save-SurucuDosya {
    param(
        [Parameter(Mandatory = $true)][object]$Kayit,
        [switch]$Zorla
    )
    $hedef = Get-SurucuHedef $Kayit
    $dir = Split-Path -Parent $hedef
    New-Item -ItemType Directory -Path $dir -Force | Out-Null

    # --- DURUSTLUK KAPISI -------------------------------------------------
    # "page" = ureticinin indirme SAYFASI (dosya degil). Buradan dosya indirmek
    # HTML'i surucu diye kaydetmek olur; onun yerine sayfa acilir ve gercek soylenir.
    if ($Kayit.yontem -eq "page") {
        Write-SurucuSatir "  [BILGI] Bu kayit bir SAYFA adresi (ureticinin indirme merkezi)." "Yellow"
        Write-SurucuSatir "  [BILGI] Otomatik dosya adi/hash'i yok; surucu surumunu uretici menusunden sececeksin." "Yellow"
        Write-SurucuSatir ("  [BILGI] Aciliyor: " + $Kayit.url) "DarkGray"
        try { Start-Process $Kayit.url } catch { Write-SurucuSatir "  [HATA] Tarayici acilamadi." "Red" }
        return $false
    }
    if ($Kayit.yontem -eq "yerel") {
        # Bu kayitlar dosya degil, paketin ICINDEKI gercek bir eylemdir.
        Invoke-SurucuYerelEylem -Kayit $Kayit
        return $true
    }

    $sha = ""
    if ($Kayit.PSObject.Properties.Name -contains "sha256") { $sha = [string]$Kayit.sha256 }
    $url = $Kayit.url

    if ($sha -and ($Kayit.PSObject.Properties.Name -contains "dosya") -and $Kayit.dosya) {
        # sha256 kilidi varsa dosya adi katalogdaki addir (URL'den tahmin edilmez)
        $hedef = Join-Path $dir $Kayit.dosya
    }

    if ($Kayit.yontem -eq "github") {
        $ga = Resolve-SurucuGithubAsset $Kayit
        if (-not $ga) {
            Write-SurucuSatir ("  [HATA] " + $Kayit.ad + " - GitHub asset bulunamadi.") "Red"
            return $false
        }
        $url = $ga.url
        # KILIT ONCELIGI: katalogdaki sha256 > GitHub API digest > yok
        if (-not ($Kayit.PSObject.Properties.Name -contains "sha256") -or -not $sha) {
            if ($ga.sha256) { $sha = $ga.sha256 }
        }
        $hedef = Join-Path $dir $ga.ad
    }

    if ((Test-Path -LiteralPath $hedef) -and -not $Zorla) {
        $ok = $true
        if ($sha) {
            $mev = (Get-FileHash -LiteralPath $hedef -Algorithm SHA256).Hash
            $ok = ($mev -ieq $sha)
        }
        if ($ok) {
            Write-SurucuSatir ("  [OK] Zaten var: " + (Split-Path -Leaf $hedef)) "Green"
            return $true
        }
        Write-SurucuSatir ("  [UYARI] Mevcut dosya hash tutmuyor, yeniden indirilecek: " + (Split-Path -Leaf $hedef)) "Yellow"
    }

    # Dizin listesi korumasi: "/" ile biten adres bir DOSYA degil, klasor listesidir
    if ($url -match '/$' -or $url -match '(?i)/(latest|stable-virtio)/?$') {
        Write-SurucuSatir "  [BILGI] Bu adres bir KLASOR LISTESI (surum secmen gerekiyor), dosya degil." "Yellow"
        Write-SurucuSatir ("  [BILGI] Aciliyor: " + $url) "DarkGray"
        try { Start-Process $url } catch { Write-SurucuSatir "  [HATA] Tarayici acilamadi." "Red" }
        return $false
    }

    Write-SurucuSatir ("  Indiriliyor: " + (Split-Path -Leaf $hedef)) "Cyan"
    Write-SurucuSatir ("    Kaynak: " + $url) "DarkGray"
    $indirildi = $false
    foreach ($u in @($url) + @($Kayit.aynalar)) {
        if (-not $u) { continue }
        & curl.exe -fL --retry 2 --connect-timeout 25 -C - -o "$hedef" "$u" 2>$null
        if ($LASTEXITCODE -ne 0) {
            & curl.exe -fL --retry 2 --connect-timeout 25 -o "$hedef" "$u" 2>$null
        }
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $hedef)) { $indirildi = $true; break }
    }
    if (-not $indirildi) {
        Write-SurucuSatir ("  [HATA] Indirilemedi: " + (Split-Path -Leaf $hedef)) "Red"
        return $false
    }

    # HTML avi: sunucu 404/yonlendirme sayfasi dondurduyse bunu "surucu" diye birakma
    if ((Test-Path -LiteralPath $hedef) -and ((Get-Item -LiteralPath $hedef).Length -lt 5MB)) {
        $ilk = ""
        try {
            $fs = [System.IO.File]::OpenRead($hedef)
            $buf = New-Object byte[] 512
            $n = $fs.Read($buf, 0, 512)
            $fs.Close()
            $ilk = ([System.Text.Encoding]::ASCII.GetString($buf, 0, $n)).TrimStart()
        } catch { }
        if ($ilk -match '^(?i)<(!doctype|html|\?xml)') {
            $html = $hedef + ".REDDEDILDI_HTML"
            Move-Item -LiteralPath $hedef -Destination $html -Force
            Write-SurucuSatir "  [RED] Sunucu SURUCU degil WEB SAYFASI dondurdu. Dosya reddedildi." "Red"
            Write-SurucuSatir ("  [RED] Adres artik gecersiz olabilir; resmi sayfadan elle indir ([7]).") "Red"
            return $false
        }
    }

    if ($sha) {
        $mev = (Get-FileHash -LiteralPath $hedef -Algorithm SHA256).Hash
        if ($mev -ine $sha) {
            $red = $hedef + ".REDDEDILDI_SHA256"
            Move-Item -LiteralPath $hedef -Destination $red -Force
            Write-SurucuSatir ("  [RED] SHA-256 TUTMADI! Dosya reddedildi: " + (Split-Path -Leaf $red)) "Red"
            return $false
        }
        Write-SurucuSatir "  [OK] SHA-256 dogrulandi." "Green"
    }

    if ($Kayit.PSObject.Properties.Name -contains "authenticode" -and $Kayit.authenticode) {
        $imza = Test-SurucuImza $hedef
        if (-not $imza.ok) {
            Write-SurucuSatir ("  [RED] Authenticode GECERSIZ (" + $imza.durum + "). Dosya calistirilmayacak.") "Red"
            return $false
        }
        Write-SurucuSatir ("  [OK] Imza gecerli: " + $imza.imzaci) "Green"
    }
    return $true
}

# ---------------------------------------------------------------- kurulum


# ============================================================================
#  YEREL EYLEMLER  ("yerel" yontemli kayitlar gercek bir is yapar, suslemez)
#  Her eylem ya olcumu gosterir ya da tek bir guvenli islem yapar.
# ============================================================================
function Get-YerelEylemAdi {
    param([string]$Anahtar)
    switch ($Anahtar) {
        "hwid-kopyala" { "HWID kopyalayici (bilinmeyen aygit -> Update Catalog)" }
        "linux-firmware-yukle" { "Linux firmware yardimci betigi uret" }
        "tpm-durum" { "TPM 2.0 + Secure Boot durum olcumu" }
        "wu-surucu-tara" { "Windows Update'te surucu guncellemelerini ARA (kurmez)" }
        "oem-asistan" { "Bu markanin resmi destek sayfasini ac" }
        "surucu-depo-temizle" { "Surucu deposunu listele (silme onayli)" }
        "geri-yukleme-noktasi" { "Geri yukleme noktasi olustur" }
        "ag-teshis" { "Ag katman katman teshis (kablo/DNS/internet)" }
        "bekleyen-islemler" { "Bekleyen yeniden baslatma / pending islem denetimi" }
        "msi-b550-indirici" { "MSI B550 cevrimdisi surucu indiriciyi ac" }
        "netfx3-ac" { ".NET Framework 3.5 durumu / acma" }
        "gaming-services-onar" { "Xbox / Gaming Services durum kontrolu" }
        "ms-settings:windowsupdate-optionalupdates" { "Windows Update - Istege bagli guncellemeleri ac" }
        default { $Anahtar }
    }
}

function Invoke-SurucuYerelEylem {
    param([object]$Kayit)
    $a = [string]$Kayit.url
    Write-SurucuSatir ("  >> " + (Get-YerelEylemAdi $a)) "Cyan"
    switch ($a) {

        "hwid-kopyala" {
            $aday = @(Get-PnpDevice -ErrorAction SilentlyContinue |
                Where-Object { $_.Status -eq "Error" -or $_.Status -eq "Unknown" })
            if ($aday.Count -eq 0) {
                Write-SurucuSatir "  Bu makinede surucusu tanimsiz aygit YOK." "Green"
                return
            }
            $i = 0
            foreach ($d in $aday) { $i++; Write-SurucuSatir ("   [" + $i + "] " + $d.Class + " | " + $d.FriendlyName + " | " + $d.Status) "White" }
            $sec = (Read-Host "  Hangi aygitin HWID'si kopyalanacak? (numara)").Trim()
            $ix = 0
            if (-not [int]::TryParse($sec, [ref]$ix) -or $ix -lt 1 -or $ix -gt $aday.Count) { Write-SurucuSatir "  Gecersiz secim." "Red"; return }
            $secili = $aday[$ix - 1]
            $kimlikler = @()
            try {
                $kimlikler = @((Get-PnpDeviceProperty -InstanceId $secili.InstanceId -ErrorAction Stop |
                    Where-Object { $_.KeyName -match 'HardwareIds|CompatibleIds' }).Data)
            } catch { $kimlikler = @($secili.InstanceId) }
            $metin = ($kimlikler -join "`r`n")
            try { Set-Clipboard -Value $metin } catch { }
            Write-SurucuSatir "  [OK] Panoya kopyalandi:" "Green"
            Write-SurucuSatir ("  " + ($kimlikler -join " | ")) "DarkGray"
            Write-SurucuSatir "  Simdi: https://www.catalog.update.microsoft.com/ -> yapistir -> ara." "Cyan"
            Start-Process "https://www.catalog.update.microsoft.com/"
        }

        "linux-firmware-yukle" {
            $yol = Export-LinuxSurucuBetigi
            Write-SurucuSatir ("  [OK] Betik hazir: " + $yol) "Green"
            Write-SurucuSatir "  Bu betik LINUX icin; Windows'ta calismaz. Linux'a gecince:" "Yellow"
            Write-SurucuSatir "     sudo bash 00_LINUX_SURUCU_YARDIMCISI.sh durum" "DarkGray"
            Write-SurucuSatir "     sudo bash 00_LINUX_SURUCU_YARDIMCISI.sh kur" "DarkGray"
            try { Start-Process explorer.exe -ArgumentList (Split-Path -Parent $yol) } catch { }
        }

        "tpm-durum" {
            $tpm = $null
            try { $tpm = Get-Tpm -ErrorAction Stop } catch { $tpm = $null }
            if ($tpm) {
                Write-SurucuSatir ("  TPM var mi        : " + $tpm.TpmPresent) "White"
                Write-SurucuSatir ("  TPM hazir mi      : " + $tpm.TpmReady) "White"
                Write-SurucuSatir ("  TPM etkin mi      : " + $tpm.TpmEnabled) "White"
                Write-SurucuSatir ("  TPM etkinlestirildi: " + $tpm.TpmActivated) "White"
                if ($tpm.TpmPresent -and $tpm.TpmReady) { Write-SurucuSatir "  -> Windows 11 sartini karsiliyor." "Green" }
                else { Write-SurucuSatir "  -> BIOS'ta fTPM (AMD) / PTT (Intel) acilmali." "Yellow" }
            } else {
                Write-SurucuSatir "  Get-Tpm cagrilamadi (yalnizca Windows'ta, yonetici olarak calisir)." "Yellow"
            }
            $sb = $null
            try { $sb = Confirm-SecureBootUEFI -ErrorAction Stop } catch { $sb = $null }
            if ($null -eq $sb) { Write-SurucuSatir "  Secure Boot      : okunamadi (BIOS'ta UEFI mi?)" "Yellow" }
            elseif ($sb) { Write-SurucuSatir "  Secure Boot      : ACIK" "Green" }
            else { Write-SurucuSatir "  Secure Boot      : KAPALI  -> Valorant/Vanguard icin acilmali" "Yellow" }
            $b = Get-CimInstance Win32_BIOS -ErrorAction SilentlyContinue
            Write-SurucuSatir ("  BIOS             : " + $b.SMBIOSBIOSVersion + "  (" + $b.ReleaseDate + ")") "DarkGray"
            $bb = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue
            Write-SurucuSatir ("  Anakart          : " + $bb.Manufacturer + " / " + $bb.Product) "DarkGray"
        }

        "wu-surucu-tara" {
            Write-SurucuSatir "  Microsoft Update oturumu aciliyor..." "Gray"
            try {
                $oturum = New-Object -ComObject Microsoft.Update.Session
                $arama = $oturum.CreateUpdateSearcher()
                $arama.ServerSelection = 3          # Microsoft Update
                $sonuc = $arama.Search("IsInstalled=0 and Type='Driver'")
                if ($sonuc.Updates.Count -eq 0) {
                    Write-SurucuSatir "  Windows Update'te bu makine icin surucu guncellemesi YOK." "Green"
                } else {
                    Write-SurucuSatir ("  " + $sonuc.Updates.Count + " surucu guncellemesi bulundu (KURULMADI, sadece listelendi):") "Cyan"
                    foreach ($u in $sonuc.Updates) { Write-SurucuSatir ("   - " + $u.Title) "White" }
                    Write-SurucuSatir "  Kurmak icin: Ayarlar > Windows Update > Istege bagli guncellemeler" "DarkGray"
                }
            } catch {
                Write-SurucuSatir ("  [HATA] Microsoft Update sorgusu basarisiz: " + $_.Exception.Message) "Red"
                Write-SurucuSatir "  Elle: Ayarlar > Windows Update > Gelismis > Istege bagli guncellemeler" "Yellow"
            }
        }

        "oem-asistan" {
            $mfr = [string](Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).Manufacturer
            $harita = @(
                @{ k = "ASUS|ASUSTeK"; ad = "ASUS"; u = "https://www.asus.com/tr/support/download-center/" },
                @{ k = "Micro-Star|MSI"; ad = "MSI"; u = "https://www.msi.com/support/download/" },
                @{ k = "GIGABYTE"; ad = "Gigabyte"; u = "https://www.gigabyte.com/Support" },
                @{ k = "ASRock"; ad = "ASRock"; u = "https://www.asrock.com/support/index.asp" },
                @{ k = "Lenovo"; ad = "Lenovo"; u = "https://pcsupport.lenovo.com/" },
                @{ k = "Hewlett|HP"; ad = "HP"; u = "https://support.hp.com/tr-tr/drivers" },
                @{ k = "Dell"; ad = "Dell"; u = "https://www.dell.com/support/home/tr-tr" },
                @{ k = "Acer"; ad = "Acer"; u = "https://www.acer.com/tr-tr/support/drivers-and-manuals" },
                @{ k = "Samsung"; ad = "Samsung"; u = "https://www.samsung.com/tr/support/downloads/" },
                @{ k = "HUAWEI"; ad = "Huawei"; u = "https://consumer.huawei.com/tr/support/" },
                @{ k = "Apple"; ad = "Apple (Boot Camp)"; u = "https://support.apple.com/tr-tr/102465" },
                @{ k = "Microsoft"; ad = "Microsoft (Surface)"; u = "https://support.microsoft.com/tr-tr/surface" },
                @{ k = "TOSHIBA|Dynabook"; ad = "Dynabook"; u = "https://tr.dynabook.com/support/" },
                @{ k = "CASPER"; ad = "Casper"; u = "https://www.casper.com.tr/destek" },
                @{ k = "MONSTER"; ad = "Monster"; u = "https://www.monsternotebook.com.tr/destek/" }
            )
            $bulundu = $harita | Where-Object { $mfr -match $_.k } | Select-Object -First 1
            if ($bulundu) {
                Write-SurucuSatir ("  Uretici: " + $mfr + "  -> " + $bulundu.ad) "White"
                Write-SurucuSatir ("  " + $bulundu.u) "Cyan"
                Start-Process $bulundu.u
            } else {
                Write-SurucuSatir ("  Uretici taninmadi: '" + $mfr + "'") "Yellow"
                Write-SurucuSatir "  Model adini Google'da arat: <model> + drivers (ureticinin kendi sitesi cikar)." "Yellow"
            }
        }

        "surucu-depo-temizle" {
            Write-SurucuSatir "  pnputil /enum-drivers okunuyor..." "Gray"
            $cikti = & pnputil.exe /enum-drivers 2>&1
            $paketler = @()
            $blok = @()
            foreach ($satir in $cikti) {
                if ($satir -match '^\s*$') {
                    if ($blok.Count -gt 0) { $paketler += ,($blok -join "`n"); $blok = @() }
                    continue
                }
                $blok += $satir
            }
            if ($blok.Count -gt 0) { $paketler += ,($blok -join "`n") }
            $liste = @()
            foreach ($p in $paketler) {
                if ($p -match '(?im)published name\s*:\s*(\S+)') {
                    $ad = $Matches[1]
                    $urn = ""
                    if ($p -match '(?im)original name\s*:\s*(\S+)') { $urn = $Matches[1] }
                    if ($urn -and $urn -notmatch '(?i)^(bth|hid|usb|net|display|prnms|swc|kd|msdsm|disk|volume|wpdmtp|cdrom|storvsc|vmbus|wdmaudio|intcaudiobus|hdaudio|acpi|monitor|system|processor|scsi|sdbus|sdstor)') {
                        $liste += [pscustomobject]@{ Ad = $ad; Urun = $urn }
                    }
                }
            }
            Write-SurucuSatir ("  Toplam " + $liste.Count + " adet 3. parti surucu paketi:") "White"
            $i = 0
            foreach ($l in $liste) { $i++; Write-SurucuSatir ("   [" + $i + "] " + $l.Ad + "  " + $l.Urun) "Gray" }
            Write-SurucuSatir "  DIKKAT: Silinen paket, o aygitin surucusunu de siler. Varsayilan: HICBIR SEY SILINMEZ." "Yellow"
            $sec = (Read-Host "  Silinecek numaralar (virgullu) veya bos = silme").Trim()
            if (-not $sec) { Write-SurucuSatir "  Silme yapilmadi." "Gray"; return }
            foreach ($p in ($sec -split ",")) {
                $ix = 0
                if (-not [int]::TryParse($p.Trim(), [ref]$ix)) { continue }
                if ($ix -lt 1 -or $ix -gt $liste.Count) { continue }
                $hedef = $liste[$ix - 1]
                Write-SurucuSatir ("  Siliniyor: " + $hedef.Ad) "Yellow"
                & pnputil.exe /delete-driver $hedef.Ad /uninstall 2>&1 | ForEach-Object { Write-SurucuSatir ("    " + $_) "DarkGray" }
            }
        }

        "geri-yukleme-noktasi" {
            try {
                Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
                Checkpoint-Computer -Description ("Surucu_Ekosistemi_" + (Get-Date -Format "yyyyMMdd_HHmm")) -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
                Write-SurucuSatir "  [OK] Geri yukleme noktasi olusturuldu." "Green"
            } catch {
                Write-SurucuSatir ("  [HATA] Nokta olusturulamadi: " + $_.Exception.Message) "Red"
                Write-SurucuSatir "  Sistem Korumasi kapali olabilir: sysdm.cpl > Sistem Korumasi" "Yellow"
            }
            $noktalar = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue)
            Write-SurucuSatir ("  Mevcut nokta sayisi: " + $noktalar.Count) "DarkGray"
        }

        "ag-teshis" {
            $ilerleme = 0
            foreach ($adres in @("127.0.0.1", "8.8.8.8", "1.1.1.1")) {
                $p = Test-Connection -ComputerName $adres -Count 1 -Quiet -ErrorAction SilentlyContinue
                Write-SurucuSatir ("  Ping " + $adres.PadRight(12) + " : " + $(if ($p) { "OK" } else { "YOK" })) $(if ($p) { "Green" } else { "Red" })
                if ($p) { $ilerleme++ }
            }
            $gw = (Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | Select-Object -First 1).NextHop
            if ($gw) {
                $pg = Test-Connection -ComputerName $gw -Count 1 -Quiet -ErrorAction SilentlyContinue
                Write-SurucuSatir ("  Gateway " + $gw + " : " + $(if ($pg) { "OK" } else { "YOK" })) $(if ($pg) { "Green" } else { "Red" })
            } else { Write-SurucuSatir "  Gateway          : bulunamadi (LAN surucusu yok olabilir!)" "Red" }
            try { $d = Resolve-DnsName "www.microsoft.com" -ErrorAction Stop; Write-SurucuSatir "  DNS              : OK" "Green" }
            catch { Write-SurucuSatir "  DNS              : BASARISIZ" "Red" }
            Write-SurucuSatir "  --- adaptorler ---" "DarkGray"
            Get-NetAdapter -ErrorAction SilentlyContinue | ForEach-Object {
                Write-SurucuSatir ("   " + $_.Name.PadRight(28) + " " + $_.Status.PadRight(12) + " " + $_.LinkSpeed) "White"
            }
            Write-SurucuSatir "  Yorum: 8.8.8.8 cevap yok + gateway var = DNS/sunucu; gateway yok = LAN surucusu/kablo." "Cyan"
        }

        "bekleyen-islemler" {
            $pfr = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue)
            Write-SurucuSatir ("  PendingFileRenameOperations : " + $(if ($pfr) { "VAR (yeniden baslatma bekliyor)" } else { "yok" })) $(if ($pfr) { "Yellow" } else { "Green" })
            $cbs = Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending"
            Write-SurucuSatir ("  CBS RebootPending           : " + $cbs) $(if ($cbs) { "Yellow" } else { "Green" })
            $wu = Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired"
            Write-SurucuSatir ("  Windows Update RebootRequired: " + $wu) $(if ($wu) { "Yellow" } else { "Green" })
            $pfro = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem" -Name PendingFileRenameOperations -ErrorAction SilentlyContinue)
            if ($pfr -or $cbs -or $wu) { Write-SurucuSatir "  -> Yeniden baslatin; surucu kurulumu yarim kalmis olabilir." "Yellow" }
            else { Write-SurucuSatir "  -> Bekleyen islem yok." "Green" }
        }

        "ms-settings:windowsupdate-optionalupdates" {
            Write-SurucuSatir "  Windows Update > Gelismis secenekler > Istege bagli guncellemeler aciliyor..." "Gray"
            Write-SurucuSatir "  Surucu guncellemeleri Microsoft imzali WHQL paketleri olarak burada gorunur." "DarkGray"
            Start-Process "ms-settings:windowsupdate-optionalupdates"
        }

        "netfx3-ac" {
            $d = & dism.exe /Online /Get-FeatureInfo /FeatureName:NetFx3 2>&1
            $durumSatiri = ($d | Select-String -Pattern "State\s*:" | Select-Object -First 1)
            $acik = ($d -join "`n") -match "(?i)State\s*:\s*Enabled"
            Write-SurucuSatir ("  .NET Framework 3.5 (NetFx3): " + $(if ($acik) { "ACIK" } else { "KAPALI / kismi" })) $(if ($acik) { "Green" } else { "Yellow" })
            if (-not $acik) {
                Write-SurucuSatir "  Acmak icin DISM calistirilacak (Windows Update'ten bilesen indirir, birkac dakika surer)." "Yellow"
                if (Get-Onay "  NetFx3 simdi acilsin mi?") {
                    $r = & dism.exe /Online /Enable-Feature /FeatureName:NetFx3 /All /NoRestart 2>&1
                    $son = ($r | Select-Object -Last 3) -join " "
                    if ($LASTEXITCODE -eq 0) { Write-SurucuSatir "  [OK] NetFx3 acildi (yeniden baslatma gerekebilir)." "Green" }
                    else { Write-SurucuSatir ("  [HATA] DISM: " + $son) "Red" }
                } else { Write-SurucuSatir "  Islem yapilmadi." "Gray" }
            }
        }

        "gaming-services-onar" {
            $paketler = @("Microsoft.GamingServices", "Microsoft.XboxApp", "Microsoft.XboxGamingOverlay", "Microsoft.GamingApp")
            foreach ($p in $paketler) {
                $pak = @(Get-AppxPackage -Name $p -ErrorAction SilentlyContinue)
                if ($pak.Count -gt 0) { Write-SurucuSatir ("  [VAR ] " + $p + "  " + $pak[0].Version) "Green" }
                else { Write-SurucuSatir ("  [YOK ] " + $p) "Yellow" }
            }
            $svc = Get-Service -Name "GamingServices" -ErrorAction SilentlyContinue
            if ($svc) { Write-SurucuSatir ("  Servis GamingServices: " + $svc.Status) "White" }
            Write-SurucuSatir "  Onarim yollari (sirayla):" "Cyan"
            Write-SurucuSatir "   1) Ayarlar > Uygulamalar > Xbox > Gelismis > Onar / Sifirla" "DarkGray"
            Write-SurucuSatir "   2) Microsoft Store > Kitapligim > Gaming Services > Guncelle" "DarkGray"
            Write-SurucuSatir "   3) wsreset.exe (Store onbellegi)" "DarkGray"
            Write-SurucuSatir "  Bu arac HICBIR SEY indirmez/kurrmaz; yalnizca durumu gosterir." "DarkGray"
        }

        "msi-b550-indirici" {
            $bat = Join-Path (Split-Path -Parent $script:SurucuDizin) "Suruculer\5_MSI_B550_Cevrimdisi_Suruculer_Indir_YONETICI.bat"
            if (Test-Path -LiteralPath $bat) {
                Write-SurucuSatir ("  Aciliyor: " + $bat) "Cyan"
                Start-Process -FilePath "cmd.exe" -ArgumentList @("/c", "`"$bat`"") -WorkingDirectory (Split-Path -Parent $bat) -Wait
            } else {
                Write-SurucuSatir ("  [HATA] Bulunamadi: " + $bat) "Red"
            }
        }

        default {
            Write-SurucuSatir ("  [HATA] Taninmayan yerel eylem: " + $a) "Red"
            Write-SurucuSatir "  Bu kayit katalogda var ama karsiligi yok - hata olarak bildir." "Red"
        }
    }
}

function Save-SurucuElleIndirilen {
    <#
      "page" kayitlari icin: kullanici dosyayi tarayicidan indirdi.
      Bu islev dosyayi secer, katalog adiyla kategori klasorune kopyalar,
      varsa SHA-256 + Authenticode dogrular. Boylece "indirdim" iddiasi kayitli olur.
    #>
    param([object]$Kayit)
    Add-Type -AssemblyName System.Windows.Forms | Out-Null
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "Indirdigin dosyayi sec - " + $Kayit.ad
    $dlg.Filter = "Surucu paketleri|*.exe;*.msi;*.zip;*.7z;*.iso;*.cab;*.inf;*.msu|Tum dosyalar|*.*"
    if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return $false }
    $kaynak = $dlg.FileName

    $sha = [string]$Kayit.sha256
    if ($sha) {
        $h = (Get-FileHash -LiteralPath $kaynak -Algorithm SHA256).Hash
        if ($h -ine $sha) {
            Write-SurucuSatir ("  [RED] SHA-256 TUTMADI. Beklenen: " + $sha + " / Dosya: " + $h) "Red"
            Write-SurucuSatir "  [RED] Bu dosya katalogdaki surum DEGIL. Kopyalanmadi." "Red"
            return $false
        }
        Write-SurucuSatir "  [OK] SHA-256 tuttu." "Green"
    } else {
        Write-SurucuSatir "  [UYARI] Bu kayit icin hash yok; yalnizca imza ve ad kontrol edilecek." "Yellow"
    }

    # hedef ad: katalogdaki 'dosya' varsa o, yoksa kaynagin kendi adi
    $hedefAd = if ($Kayit.PSObject.Properties.Name -contains "dosya" -and $Kayit.dosya) { $Kayit.dosya } else { Split-Path -Leaf $kaynak }
    $dir = Join-Path $script:SurucuDizin $Kayit.kategori
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $hedef = Join-Path $dir $hedefAd
    Copy-Item -LiteralPath $kaynak -Destination $hedef -Force

    if ($hedef -match '(?i)\.(exe|msi|sys|cat)$') {
        $imza = Test-SurucuImza $hedef
        if ($imza.ok) {
            Write-SurucuSatir ("  [OK] Imza gecerli: " + $imza.imzaci) "Green"
        } else {
            Write-SurucuSatir ("  [DIKKAT] Imza dogrulanamadi: " + $imza.durum) "Yellow"
            Write-SurucuSatir "  [DIKKAT] Dosya kopyalandi ama KURULMADAN once dogrula." "Yellow"
        }
    }
    # iz dosyasi: sonraki acilislarda "bu kayit indirildi" diyebilmek icin
    $iz = [pscustomobject]@{
        id        = $Kayit.id
        dosya     = $hedefAd
        kaynak    = $kaynak
        sha256    = if (Test-Path -LiteralPath $hedef) { (Get-FileHash -LiteralPath $hedef -Algorithm SHA256).Hash.ToLower() } else { "" }
        beklenen  = $sha
        tarih     = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
        elle_mi   = $true
    }
    ($iz | ConvertTo-Json) | Set-Content -LiteralPath (Get-SurucuKayitIzi $Kayit) -Encoding UTF8
    Write-SurucuSatir ("  [OK] Kopyalandi: " + $hedef) "Green"
    return $true
}

function Install-SurucuInf {
    param([string]$Dizin, [string]$LogYolu = "")
    $inf = @(Get-ChildItem -LiteralPath $Dizin -Filter "*.inf" -Recurse -File -ErrorAction SilentlyContinue)
    if ($inf.Count -eq 0) { return @{ ok = $false; mesaj = "INF yok" } }
    $basarili = 0; $hata = 0
    foreach ($f in $inf) {
        $cikti = & pnputil.exe /add-driver "$($f.FullName)" /install 2>&1
        if ($LogYolu) { Add-Content -LiteralPath $LogYolu -Value ("pnputil " + $f.FullName + " -> " + ($cikti -join " ")) -Encoding UTF8 }
        if ($LASTEXITCODE -eq 0) { $basarili++ } else { $hata++ }
    }
    return @{ ok = ($basarili -gt 0); mesaj = ("INF ok: " + $basarili + " / hata: " + $hata) }
}

function Install-SurucuSessiz {
    param([string]$Dosya, [string]$Sessiz = "")
    if (-not (Test-Path -LiteralPath $Dosya)) { return @{ ok = $false; mesaj = "dosya yok" } }
    $uzanti = [System.IO.Path]::GetExtension($Dosya).ToLower()
    try {
        switch -Regex ($uzanti) {
            '^\.msi$' {
                $arg = "/i `"$Dosya`" /qn /norestart"
                $p = Start-Process msiexec.exe -ArgumentList $arg -Wait -PassThru
                return @{ ok = ($p.ExitCode -in @(0, 3010, 1641)); mesaj = ("msiexec rc=" + $p.ExitCode) }
            }
            '^\.msu$' {
                $p = Start-Process wusa.exe -ArgumentList ("`"$Dosya`" /quiet /norestart") -Wait -PassThru
                return @{ ok = ($p.ExitCode -in @(0, 3010, 2359302)); mesaj = ("wusa rc=" + $p.ExitCode) }
            }
            '^\.exe$' {
                $arg = $Sessiz
                if (-not $arg) { $arg = "/S" }
                $p = Start-Process -FilePath $Dosya -ArgumentList $arg -Wait -PassThru
                return @{ ok = ($p.ExitCode -in @(0, 3010, 1641)), mesaj = ("rc=" + $p.ExitCode) }
            }
        }
    } catch {
        return @{ ok = $false; mesaj = $_.Exception.Message }
    }
    return @{ ok = $false; mesaj = ("desteklenmeyen tur: " + $uzanti) }
}

function Expand-SurucuArsiv {
    param([string]$Arsiv, [string]$HedefDir)
    $yediZip = @(
        (Join-Path $script:SurucuKok "Programlar\7-Zip_Portable\7za.exe"),
        (Join-Path $script:SurucuKok "Programlar\7-Zip\7za.exe")
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
    if (-not $yediZip) {
        $komut = Get-Command 7za.exe -ErrorAction SilentlyContinue
        if ($komut) { $yediZip = $komut.Source }
    }
    if ($yediZip) {
        & $yediZip x "$Arsiv" "-o$HedefDir" -y 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    }
    try {
        if ($Arsiv -match '(?i)\.zip$') {
            Expand-Archive -LiteralPath $Arsiv -DestinationPath $HedefDir -Force
            return $true
        }
    } catch { return $false }
    return $false
}

# ---------------------------------------------------------------- GERCEK dogrulama
function Get-SurucuDurum {
    <#
      Bir katalog kaydinin bu makinede GERCEKTEN kurulu olup olmadigini dondurur.
      Donus: kurulu (bool), kanit (metin). "Tamam" demek icin kanit sart.
    #>
    param([object]$Kayit)
    $dir = Join-Path $script:SurucuDizin $Kayit.kategori
    $kanit = @()

    # 1) INF'ler depoda mi? (pnputil /enum-drivers cikti eslesmesi)
    if (Test-Path -LiteralPath $dir) {
        $infAdlari = @(Get-ChildItem -LiteralPath $dir -Filter "*.inf" -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName })
        if ($infAdlari.Count -gt 0) {
            try {
                $depo = & pnputil.exe /enum-drivers 2>$null
                $eslesen = @($infAdlari | Where-Object { $ad = $_; $depo -match [regex]::Escape($ad) })
                if ($eslesen.Count -gt 0) { $kanit += ("depoda INF: " + $eslesen.Count) }
            } catch { }
        }
    }

    # 2) Aygit Yoneticisi'nde bu kategoride hatali aygit var mi?
    $sinif = switch -Regex ($Kayit.kategori) {
        '02_LAN'   { 'Net' }
        '03_Ekran' { 'Display' }
        '04_Ses'   { 'MEDIA|AudioEndpoint' }
        '05_RST'   { 'SCSIAdapter|HDC' }
        '13_Cevre' { 'HIDClass|XnaComposite|Mouse|Keyboard' }
        '14_Yazici'{ 'Printer' }
        '16_USB'   { 'USB|Display' }
        default    { "" }
    }
    if ($sinif) {
        try {
            $bozuk = @(Get-PnpDevice -Class $sinif -ErrorAction SilentlyContinue | Where-Object { $_.Status -in @("Error", "Degraded") })
            if ($bozuk.Count -gt 0) { $kanit += ("HATALI aygit: " + $bozuk.Count + " (" + (($bozuk | Select-Object -First 3 -ExpandProperty FriendlyName) -join ", ") + ")") }
            else { $kanit += "hatali aygit yok" }
        } catch { }
    }

    $birlesik = ($kanit -join " ")
    $kurulu = ($kanit.Count -gt 0) -and (-not ($birlesik -match 'HATALI aygit: [1-9]'))
    return [pscustomobject]@{
        kurulu = $kurulu
        kanit  = ($kanit -join " | ")
    }
}

function Get-KalanBilinmeyenAygit {
    # Aygit Yoneticisi'nde surucusu olmayan (sari unlem) aygitlari listeler.
    try {
        return @(Get-PnpDevice -ErrorAction SilentlyContinue |
            Where-Object { $_.Status -eq "Error" -or ($_.Problem -and $_.Problem -ne 0) } |
            Select-Object Status, Class, FriendlyName, InstanceId)
    } catch { return @() }
}

# ---------------------------------------------------------------- rapor
function Write-SurucuRapor {
    param([string]$Yol = "")
    $satirlar = @()
    $satirlar += "SURUCU EKOSISTEMI RAPORU  " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
    $satirlar += ("Sistem: " + (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption + " | " + [Environment]::OSVersion.Version)
    $satirlar += ""
    $satirlar += "== KALAN BILINMEYEN AYGITLAR =="
    $kalan = Get-KalanBilinmeyenAygit
    if ($kalan.Count -eq 0) { $satirlar += "  (yok - tum aygitlarin surucusu tanimli)" }
    foreach ($k in $kalan) {
        $satirlar += ("  [" + $k.Status + "] " + $k.Class + " | " + $k.FriendlyName + " | " + $k.InstanceId)
    }
    $satirlar += ""
    $satirlar += "== YUKLU 3. PARTI SURUCU SAYISI =="
    try {
        $say = (& pnputil.exe /enum-drivers 2>$null | Select-String -Pattern "^Published Name").Count
        $satirlar += ("  " + $say + " paket (pnputil)")
    } catch { $satirlar += "  okunamadi" }
    $metin = ($satirlar -join "`r`n")
    if ($Yol) {
        New-Item -ItemType Directory -Path (Split-Path -Parent $Yol) -Force | Out-Null
        [System.IO.File]::WriteAllText($Yol, $metin, (New-Object System.Text.UTF8Encoding($false)))
        Write-SurucuSatir ("  Rapor yazildi: " + $Yol) "Green"
    }
    return $metin
}

# ---------------------------------------------------------------- Linux (bash) betigi uret
function Export-LinuxSurucuBetigi {
    <#
      Katalogdaki Linux kayitlarindan dagitim-bagimsiz bir bash betigi uretir.
      Betik HICBIR SEYI SORGU almadan kurMAZ; once --durum ile ne eksik gosterir,
      sonra --kur ile (acik onay) paketleri kurar.
    #>
    param([string]$HedefYol = "")
    if (-not $script:Katalog) { Import-SurucuKatalog | Out-Null }
    if (-not $HedefYol) { $HedefYol = Join-Path $script:SurucuDizin "20_Linux_Firmware/00_LINUX_SURUCU_YARDIMCISI.sh" }
    $linux = @($script:Katalog.suruculer | Where-Object { $_.kategori -eq "20_Linux_Firmware" })
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("#!/usr/bin/env bash")
    [void]$sb.AppendLine("# SURUCU EKOSISTEMI - Linux surucu/firmware yardimcisi (uretilmis: $(Get-Date -Format 'yyyy-MM-dd HH:mm'))")
    [void]$sb.AppendLine("# Kullanim: bash 00_LINUX_SURUCU_YARDIMCISI.sh durum | kur | liste")
    [void]$sb.AppendLine("set -u")
    [void]$sb.AppendLine('KOMUT="${1:-durum}"')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('if [ -r /etc/os-release ]; then . /etc/os-release; DISTRO="${ID:-bilinmiyor}"; else DISTRO="bilinmiyor"; fi')
    [void]$sb.AppendLine('SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('yukle() {')
    [void]$sb.AppendLine('  case "$DISTRO" in')
    [void]$sb.AppendLine('    debian|ubuntu|linuxmint|pop) $SUDO apt-get install -y "$@" ;;')
    [void]$sb.AppendLine('    fedora) $SUDO dnf install -y "$@" ;;')
    [void]$sb.AppendLine('    arch|manjaro|endeavouros) $SUDO pacman -S --needed --noconfirm "$@" ;;')
    [void]$sb.AppendLine('    opensuse*|suse) $SUDO zypper install -y "$@" ;;')
    [void]$sb.AppendLine('    *) echo "[!] Dagitim taninmadi ($DISTRO). Paketleri elle kur: $*" ;;')
    [void]$sb.AppendLine('  esac')
    [void]$sb.AppendLine('}')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('liste() {')
    foreach ($r in $linux) {
        $ad = $r.ad -replace '"', "'"
        $not = ""
        if ($r.PSObject.Properties.Name -contains "not") { $not = ([string]$r.not) -replace '"', "'" }
        [void]$sb.AppendLine("  echo ' - $ad | $($r.url)'; # $not")
    }
    [void]$sb.AppendLine('}')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('durum() {')
    [void]$sb.AppendLine('  echo "== Linux firmware/surucu durumu ($DISTRO) =="')
    [void]$sb.AppendLine('  command -v fwupdmgr >/dev/null && fwupdmgr get-updates 2>/dev/null | head -5 || echo "  fwupd yok"')
    [void]$sb.AppendLine('  ls /lib/firmware >/dev/null 2>&1 && echo "  /lib/firmware var ($(ls /lib/firmware | wc -l) oge)"')
    [void]$sb.AppendLine('  command -v nvidia-smi >/dev/null && nvidia-smi --query-gpu=name,driver_version --format=csv,noheader || echo "  NVIDIA surucusu yok/gorunmuyor"')
    [void]$sb.AppendLine('  echo "  GPU: $(lspci 2>/dev/null | grep -Ei ''vga|3d|display'' | head -3)"')
    [void]$sb.AppendLine('  echo "  Eksik firmware icin: dmesg | grep -i firmware"')
    [void]$sb.AppendLine('}')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('kur() {')
    [void]$sb.AppendLine('  echo "== Temel paketler kuruluyor =="')
    [void]$sb.AppendLine('  yukle linux-firmware 2>/dev/null || true')
    [void]$sb.AppendLine('  case "$DISTRO" in')
    [void]$sb.AppendLine('    debian|ubuntu|linuxmint|pop) yukle firmware-linux firmware-misc-nonfree fwupd ;;')
    [void]$sb.AppendLine('    fedora) yukle linux-firmware fwupd ;;')
    [void]$sb.AppendLine('    arch|manjaro|endeavouros) yukle linux-firmware fwupd ;;')
    [void]$sb.AppendLine('    esac')
    [void]$sb.AppendLine('  echo "  Kernel modul imzalari/Secure Boot MOK icin: 20_Linux_Firmware/OKU_NE_VAR_BURADA.txt"')
    [void]$sb.AppendLine('}')
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine('case "$KOMUT" in')
    [void]$sb.AppendLine('  durum) durum ;;')
    [void]$sb.AppendLine('  liste) liste ;;')
    [void]$sb.AppendLine('  kur) echo "Bu komut paket kurar. Devam? [e/H]"; read -r c; case "$c" in e|E|y|Y|evet) kur ;; *) echo "iptal" ;; esac ;;')
    [void]$sb.AppendLine('  *) echo "Kullanim: bash $0 durum|liste|kur" ;;')
    [void]$sb.AppendLine('esac')
    $dir = Split-Path -Parent $HedefYol
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($HedefYol, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
    return $HedefYol
}

# ---------------------------------------------------------------- kapsam matrisi
function Show-KapsamMatrisi {
    if (-not $script:Katalog) { Import-SurucuKatalog | Out-Null }
    Write-Host ""
    Write-Host (" {0,-38} {1,-58} {2}" -f "Donanim sinifi", "Nasil kapaniyor", "Kategoriler") -ForegroundColor Yellow
    Write-Host (" " + ("-" * 120)) -ForegroundColor DarkGray
    foreach ($m in $script:Katalog.kapsam_matrisi) {
        Write-Host (" " + $m.donanim_sinifi) -ForegroundColor White
        Write-Host ("    -> " + $m.nasil_kapaniyor) -ForegroundColor Gray
        Write-Host ("    kategoriler: " + ($m.kategoriler -join ", ")) -ForegroundColor DarkCyan
    }
    Write-Host ""
    Write-Host (" Toplam " + $script:Katalog.kapsam_matrisi.Count + " donanim sinifi eslendi.") -ForegroundColor Green
}

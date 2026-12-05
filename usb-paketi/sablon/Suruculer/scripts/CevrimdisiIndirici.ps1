# ============================================================================
#  CevrimdisiIndirici.ps1  -  USB'yi GERCEKTEN cevrimdisi doldurur
#
#  Amac: "format attim, internet yok" durumunda USB'den kurulacak GERCEK
#  dosyalar olsun. Girdi: sablon\Suruculer\cevrimdisi.json
#
#  Her kaydin turu vardir ve bu dosya her ture DURUST davranir:
#    sabit : bilinen URL -> indir -> SHA-256/imza -> USB'ye koy
#    api   : URL sabit degil -> once API'den coz (NVIDIA), cozulurse indir,
#            cozulemezse SAYFA gibi davran ve bunu acikca soyle
#    sayfa : otomatik indirilemez -> atlanir, sayilir, raporda "elle" yazar
#    yerel : paket icindeki eylem (pnputil export) -> calistirilir
#
#  Kullanim:
#    .\CevrimdisiIndirici.ps1 -UsbDrive G                 # cekirdek + hepsi
#    .\CevrimdisiIndirici.ps1 -UsbDrive G -SadeceCekirdek  # ~1.2 GB
#    .\CevrimdisiIndirici.ps1 -UsbDrive G -KuruKosu        # indirmeden plan
# ============================================================================
[CmdletBinding()]
param(
    [string]$UsbDrive = "",
    [switch]$SadeceCekirdek,
    [switch]$KuruKosu,
    [switch]$Zorla
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

function Say([string]$m, [string]$renk = "Gray") { Write-Host $m -ForegroundColor $renk }

# ---------------------------------------------------------------- 1) USB bul
function Get-UsbHedef {
    param([string]$Harf)
    if ($Harf) {
        $h = $Harf.TrimEnd(':', '\')
        if ($h -notmatch '^[A-Za-z]$') { throw "Gecersiz surucu harfi: $Harf" }
        if ($h -ieq "C") { throw "C: sistem diski olamaz." }
        if (-not (Test-Path "$h`:\")) { throw "$h`: bulunamadi." }
        return "$h`:"
    }
    $adaylar = @(Get-Volume -ErrorAction SilentlyContinue |
        Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter -and $_.DriveLetter -ne 'C' })
    if ($adaylar.Count -eq 1) { return "$($adaylar[0].DriveLetter):" }
    if ($adaylar.Count -eq 0) { throw "Cikarilabilir USB bulunamadi. -UsbDrive G ile harfi ver." }
    Say "Birden fazla USB takili - YANLIS diske yazmamak icin duruyorum:" "Red"
    foreach ($a in $adaylar) {
        Say ("   " + $a.DriveLetter + ":  " + $a.FileSystemLabel + "  " + [math]::Round($a.SizeRemaining / 1GB, 1) + " GB bos") "Yellow"
    }
    throw "Hedef belirsiz. -UsbDrive <harf> ile acikca belirt."
}

# ---------------------------------------------------------------- 2) katalog
$paketKok = Split-Path -Parent $PSScriptRoot
$katalog = Join-Path $paketKok "sablon\Suruculer\cevrimdisi.json"
if (-not (Test-Path -LiteralPath $katalog)) { throw "cevrimdisi.json yok: $katalog" }
$k = [System.IO.File]::ReadAllText($katalog, [System.Text.Encoding]::UTF8) | ConvertFrom-Json

Say "======================================================================" "Cyan"
Say "  CEVRIMDISI SURUCU INDIRICI  (sabit + API + sayfa durust ayrimi)" "Cyan"
Say ("  Katalog: " + $k.kayitlar.Count + " kayit | boyut: " + $k.istatistik.indirilebilir_toplam_gb + " GB") "DarkCyan"
Say "======================================================================" "Cyan"

# ---------------------------------------------------------------- 3) plan
$CEKIRDEK = @("dx_jun2010", "vc14_x64", "vc14_x86", "7zip_x64", "sdio_app",
    "realtek_lan", "intel_wifi", "amd_chipset", "nvidia_gpu")
$plan = @($k.kayitlar | Where-Object { $_.tur -in @("sabit", "api", "yerel") })
if ($SadeceCekirdek) { $plan = @($plan | Where-Object { $_.id -in $CEKIRDEK }) }

$oto = @($plan | Where-Object { $_.tur -eq "sabit" })
$apiK = @($plan | Where-Object { $_.tur -eq "api" })
$yerelK = @($plan | Where-Object { $_.tur -eq "yerel" })
$sayfaToplam = ($k.kayitlar | Where-Object { $_.tur -eq "sayfa" } | Measure-Object -Property kayit_sayisi -Sum).Sum

$planMb = ($oto | Measure-Object -Property boyut_mb -Sum).Sum + ($apiK | Measure-Object -Property boyut_mb -Sum).Sum
Say ""
Say (" PLAN: " + $oto.Count + " sabit + " + $apiK.Count + " API + " + $yerelK.Count + " yerel") "White"
Say (" Indirilecek tahmini boyut: " + [math]::Round($planMb / 1024, 2) + " GB") "White"
Say (" Otomatik indirilemeyen 'sayfa' kaydi: " + $sayfaToplam + "  (bunlar icin uretici sitesi acilir)") "Yellow"
Say ""

if ($KuruKosu) {
    Say "KURU KOSU: hicbir dosya indirilmedi. Plan:" "Yellow"
    foreach ($r in $plan) {
        Say ("   [" + $r.tur.PadRight(6) + "] " + $r.ad.PadRight(58) + (" " + $r.boyut_mb + " MB")) "Gray"
    }
    exit 0
}

$usb = Get-UsbHedef -Harf $UsbDrive
$bosGb = [math]::Round((Get-Volume -DriveLetter $usb.TrimEnd(':')).SizeRemaining / 1GB, 1)
Say (" Hedef: " + $usb + "   bos alan: " + $bosGb + " GB") "Green"
if ($bosGb -lt [math]::Round($planMb / 1024, 2)) {
    Say (" [DIKKAT] Bos alan (" + $bosGb + " GB) plandan (" + [math]::Round($planMb / 1024, 2) + " GB) az!") "Red"
    Say " Once yer ac ya da -SadeceCekirdek kullan." "Red"
    exit 1
}

$hedefKok = Join-Path $usb "Suruculer\_Cevrimdisi"
New-Item -ItemType Directory -Path $hedefKok -Force | Out-Null

# ---------------------------------------------------------------- 4) yardimcilar
function Test-Imza {
    param([string]$Yol)
    try {
        $s = Get-AuthenticodeSignature -LiteralPath $Yol -ErrorAction Stop
        $ok = ($s.Status -eq "Valid")
        return [pscustomobject]@{ ok = $ok; durum = $s.Status; imzaci = $(if ($s.SignerCertificate) { $s.SignerCertificate.Subject } else { "" }) }
    } catch { return [pscustomobject]@{ ok = $false; durum = "okunamadi"; imzaci = "" } }
}

function Save-DogrulanmisDosya {
    param([string]$Url, [string]$Hedef, [string]$Sha256 = "", [bool]$ImzaIste = $false)

    if ((Test-Path -LiteralPath $Hedef) -and -not $Zorla) {
        if ($Sha256) {
            $m = (Get-FileHash -LiteralPath $Hedef -Algorithm SHA256).Hash
            if ($m -ieq $Sha256) { Say ("   [OK] Zaten var (hash tutuyor): " + (Split-Path -Leaf $Hedef)) "Green"; return $true }
        } else {
            Say ("   [OK] Zaten var: " + (Split-Path -Leaf $Hedef)) "Green"
            return $true
        }
    }

    Say ("   Indiriliyor: " + (Split-Path -Leaf $Hedef)) "Cyan"
    & curl.exe -fL --retry 3 --retry-delay 2 --connect-timeout 30 -C - -o "$Hedef" "$Url" 2>$null
    if ($LASTEXITCODE -ne 0) {
        & curl.exe -fL --retry 3 --connect-timeout 30 -o "$Hedef" "$Url" 2>$null
    }
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $Hedef)) {
        Say ("   [HATA] Indirilemedi (HTTP " + $LASTEXITCODE + ")") "Red"
        return $false
    }

    # HTML avi korumasi (404 sayfasi .exe diye kaydedilmesin)
    $boy = (Get-Item -LiteralPath $Hedef).Length
    if ($boy -lt 5MB) {
        try {
            $fs = [System.IO.File]::OpenRead($Hedef); $buf = New-Object byte[] 400
            $n = $fs.Read($buf, 0, 400); $fs.Close()
            $ilk = ([System.Text.Encoding]::ASCII.GetString($buf, 0, $n)).TrimStart()
            if ($ilk -match '^(?i)<(!doctype|html|\?xml)') {
                Move-Item -LiteralPath $Hedef -Destination ($Hedef + ".REDDEDILDI_HTML") -Force
                Say "   [RED] Sunucu dosya degil WEB SAYFASI dondurdu. Link artik gecersiz." "Red"
                return $false
            }
        } catch { }
    }

    if ($Sha256) {
        $m = (Get-FileHash -LiteralPath $Hedef -Algorithm SHA256).Hash
        if ($m -ine $Sha256) {
            Move-Item -LiteralPath $Hedef -Destination ($Hedef + ".REDDEDILDI_SHA256") -Force
            Say "   [RED] SHA-256 TUTMADI, dosya reddedildi." "Red"
            return $false
        }
        Say "   [OK] SHA-256 dogrulandi." "Green"
    }

    if ($ImzaIste -and $Hedef -match '(?i)\.(exe|msi|msu)$') {
        $i = Test-Imza $Hedef
        if ($i.ok) { Say ("   [OK] Imza: " + ($i.imzaci -replace '^CN=([^,]+).*', '$1')) "Green" }
        else {
            Say ("   [DIKKAT] Imza dogrulanamadi: " + $i.durum) "Yellow"
            Say "   [DIKKAT] Dosya kaydedildi ama KURULMADAN once elle kontrol et." "Yellow"
        }
    }
    return $true
}

function Resolve-NvidiaSurucu {
    <#
      NVIDIA'nin GERCEK API'si: AjaxDriverService.php
      Donus: DownloadURL (us.download.nvidia.com) + Version + DetailsURL
      pfid/osID/psid bilinmiyorsa 'all' parametresiyle en yeni surumu ister.
    #>
    param([string]$OsId = "135")
    $api = "https://gfwsl.geforce.com/services_toolkit/services/com/nvidia/services/AjaxDriverService.php"
    $q = $api + "?func=DriverManualLookup&psid=101&pfid=101&osID=" + $OsId + "&languageCode=1033&dch=1&upCRD=0&numberOfResults=1"
    try {
        $js = Invoke-RestMethod -Uri $q -TimeoutSec 30 -Headers @{ "User-Agent" = "surucu-ekosistemi/6.0" }
        $d = $js.IDS.downloadInfo
        if ($d -and $d.DownloadURL) {
            return [pscustomobject]@{ ok = $true; url = $d.DownloadURL; surum = $d.Version; sayfa = ($js.IDS.detailInfo.DetailsURL) }
        }
        return [pscustomobject]@{ ok = $false; url = ""; surum = ""; sayfa = "" }
    } catch {
        return [pscustomobject]@{ ok = $false; url = ""; surum = ""; sayfa = $_.Exception.Message }
    }
}

function Resolve-IntelMirror {
    <#
      Intel indirme sayfasindan downloadmirror.intel.com/<id>/<dosya> linkini ceker.
      ID'ler surumle degistigi icin sabit URL yazmak YALAN olur; her seferinde cozulur.
    #>
    param([string]$SayfaUrl, [string]$DosyaKalibi)
    try {
        $html = & curl.exe -fsL --connect-timeout 25 --max-time 60 $SayfaUrl 2>$null
        if (-not $html) { return "" }
        $metin = ($html -join "`n")
        $m = [regex]::Matches($metin, 'https?://downloadmirror\.intel\.com/[0-9]+/[A-Za-z0-9._\-]+\.(zip|exe|msi)')
        if ($m.Count -eq 0) { return "" }
        $aday = $m | ForEach-Object { $_.Value } | Where-Object { $_ -match $DosyaKalibi } | Select-Object -First 1
        if (-not $aday) { $aday = $m[0].Value }
        return $aday
    } catch { return "" }
}

# ---------------------------------------------------------------- 5) indir
$sonuc = @()
$i = 0

foreach ($r in $oto) {
    $i++
    Say ""
    Say ("[" + $i + "/" + $plan.Count + "] " + $r.ad + "  (" + $r.boyut_mb + " MB)") "White"
    $klasor = Join-Path $hedefKok $r.kategori
    New-Item -ItemType Directory -Path $klasor -Force | Out-Null
    $hedef = Join-Path $klasor $r.dosya
    $ok = Save-DogrulanmisDosya -Url $r.url -Hedef $hedef -Sha256 $r.sha256 -ImzaIste ([bool]$r.imza)
    $sonuc += [pscustomobject]@{ id = $r.id; ad = $r.ad; tur = $r.tur; sonuc = $(if ($ok) { "indi" } else { "basarisiz" }); dosya = $hedef }
}

foreach ($r in $apiK) {
    $i++
    Say ""
    Say ("[" + $i + "/" + $plan.Count + "] " + $r.ad + "  (API ile cozulecek)") "White"
    $klasor = Join-Path $hedefKok $r.kategori
    New-Item -ItemType Directory -Path $klasor -Force | Out-Null

    $cozulen = ""
    switch ($r.api_servis) {
        "nvidia" {
            $n = Resolve-NvidiaSurucu
            if ($n.ok) {
                $cozulen = $n.url
                Say ("   [OK] NVIDIA API: surum " + $n.surum) "Green"
                Say ("   " + $n.url) "DarkGray"
            } else { Say ("   [HATA] NVIDIA API cevap vermedi: " + $n.sayfa) "Red" }
        }
        "intel" {
            $kalip = [regex]::Escape(([System.IO.Path]::GetFileNameWithoutExtension($r.dosya)))
            $cozulen = Resolve-IntelMirror -SayfaUrl $r.url -DosyaKalibi '(?i)wifi|bt|bluetooth|wired|ethernet|chipset|inf'
            if ($cozulen) { Say ("   [OK] Intel mirror: " + $cozulen) "Green" }
            else { Say "   [HATA] Intel mirror linki bulunamadi (sayfa JS ile yukleniyor olabilir)." "Red" }
        }
        "amd" {
            Say "   [BILGI] AMD sayfasi kart modeline gore ayri link verir; otomatik secim YAPILMIYOR." "Yellow"
        }
        "realtek" {
            Say "   [BILGI] Realtek indirme linkleri oturum/cerez istiyor; otomatik indirme YAPILAMIYOR." "Yellow"
        }
        default { Say ("   [BILGI] Bilinmeyen API servisi: " + $r.api_servis) "Yellow" }
    }

    if ($cozulen) {
        $ad = [System.IO.Path]::GetFileName(([uri]$cozulen).AbsolutePath)
        if (-not $ad -or $ad -notmatch '\.') { $ad = $r.dosya }
        $hedef = Join-Path $klasor $ad
        $ok = Save-DogrulanmisDosya -Url $cozulen -Hedef $hedef -ImzaIste ([bool]$r.imza)
        $sonuc += [pscustomobject]@{ id = $r.id; ad = $r.ad; tur = "api"; sonuc = $(if ($ok) { "indi" } else { "basarisiz" }); dosya = $hedef }
    } else {
        Say ("   -> SAYFA olarak isaretlendi. Aciliyor: " + $r.url) "Yellow"
        try { Start-Process $r.url } catch { }
        $sonuc += [pscustomobject]@{ id = $r.id; ad = $r.ad; tur = "api"; sonuc = "sayfaya-dustu"; dosya = $r.url }
    }
}

foreach ($r in $yerelK) {
    $i++
    Say ""
    Say ("[" + $i + "/" + $plan.Count + "] " + $r.ad) "White"
    if ($r.url -eq "pnputil-export") {
        $hedef = Join-Path $hedefKok "00_Bu_PC_Yedek\pnputil_export_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
        New-Item -ItemType Directory -Path $hedef -Force | Out-Null
        Say "   Bu PC'nin 3. parti suruculeri disa aktariliyor..." "Cyan"
        & pnputil.exe /export-driver "*" "$hedef" 2>&1 | ForEach-Object { Say ("   " + $_) "DarkGray" }
        $adet = @(Get-ChildItem -LiteralPath $hedef -Filter "*.inf" -Recurse -ErrorAction SilentlyContinue).Count
        Say ("   [OK] " + $adet + " INF disa aktarildi: " + $hedef) "Green"
        $sonuc += [pscustomobject]@{ id = $r.id; ad = $r.ad; tur = "yerel"; sonuc = "tamam"; dosya = $hedef }
    }
}

# ---------------------------------------------------------------- 6) rapor
$rapor = @()
$rapor += "CEVRIMDISI SURUCU INDIRME RAPORU  " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
$rapor += "USB: " + $usb
$rapor += "Katalog: " + $katalog
$rapor += ""
$indi = @($sonuc | Where-Object { $_.sonuc -eq "indi" })
$basarisiz = @($sonuc | Where-Object { $_.sonuc -eq "basarisiz" })
$sayfaDusen = @($sonuc | Where-Object { $_.sonuc -eq "sayfaya-dustu" })
$rapor += "SONUC: indi=" + $indi.Count + "  basarisiz=" + $basarisiz.Count + "  sayfaya-dustu=" + $sayfaDusen.Count
$rapor += ""
$rapor += "INDIRILENLER:"
foreach ($s in $indi) { $rapor += ("  [OK] " + $s.ad + "  ->  " + $s.dosya) }
if ($basarisiz.Count -gt 0) {
    $rapor += ""
    $rapor += "BASARISIZ (internet/link sorunu - TEKRAR DENE):"
    foreach ($s in $basarisiz) { $rapor += ("  [X] " + $s.ad) }
}
if ($sayfaDusen.Count -gt 0) {
    $rapor += ""
    $rapor += "OTOMATIK INDIRILEMEDI (uretici sayfasindan ELLE secilecek):"
    foreach ($s in $sayfaDusen) { $rapor += ("  [~] " + $s.ad + "  ->  " + $s.dosya) }
}
$rapor += ""
$rapor += "HALA OTOMATIK OLMAYAN (cevrimdisi icin ELLE indirilmesi gereken kayit sayisi): " + $sayfaToplam
$rapor += "Bu 195 kayit uretici indirme merkezidir; paket onlari ACAR ama dosyayi sen secersin."
$rapor += "Menuden: Suruculer\\0_SURUCU_MERKEZI.bat -> kategori -> [5] sayfa, [7] indirdigini kaydet"
$raporYolu = Join-Path $usb "CEVRIMDISI_INDIRME_RAPORU.txt"
Set-Content -LiteralPath $raporYolu -Value $rapor -Encoding UTF8

Say ""
Say "======================================================================" "Cyan"
Say (" BITTI: indi=" + $indi.Count + "  basarisiz=" + $basarisiz.Count + "  sayfa=" + $sayfaDusen.Count) "Cyan"
Say (" Rapor: " + $raporYolu) "Green"
Say (" Dosyalar: " + $hedefKok) "Green"
Say "======================================================================" "Cyan"
Say ""
Say " HATIRLATMA (yalan yok): 195 kayit HALA elle indirilecek. Bu arac onlari indirmez," "Yellow"
Say " acar ve kaydeder. 'Hepsi USB'de' demek icin once onlari da indirmen gerekir." "Yellow"

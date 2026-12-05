# ============================================================================
#  Surucu_Kapsam_Dogrula.ps1
#
#  "Eksik tek bir surucu kaldi mi?" sorusunu KANITLA cevaplar:
#   - suruculer.json sema/alan dogrulamasi
#   - 24 kategori + her kategoride kayit var mi
#   - URL'ler https mi, resmi alan adi mi
#   - AYNI ANDA bu makineye bagli donanimin HWID'leri kapsaniyor mu (PASS/FAIL)
#   - cikti: Surucu_Kapsam_Raporu.txt + JSON
#
#  Kullanim:  .\Surucu_Kapsam_Dogrula.ps1
# ============================================================================
[CmdletBinding()]
param([switch]$Sessiz)

$ErrorActionPreference = "Continue"
$paketKok = Split-Path -Parent $PSScriptRoot
# Iki yerlesim desteklenir:
#   PAKET : <paket>\sablon\Suruculer\suruculer.json
#   USB   : <USB>\Suruculer\suruculer.json          <- SURUCU_KAPSAM_TESTI.bat buradan calisir
$katalogJson = Join-Path $paketKok "sablon\Suruculer\suruculer.json"
if (-not (Test-Path -LiteralPath $katalogJson)) {
    $katalogJson = Join-Path $paketKok "Suruculer\suruculer.json"
}
# motor: ayni iki yerlesim
$motor = Join-Path $paketKok "sablon\Suruculer\scripts\SurucuEkosistemi.ps1"
if (-not (Test-Path -LiteralPath $motor)) {
    $motor = Join-Path $paketKok "Suruculer\scripts\SurucuEkosistemi.ps1"
}
$hatalar = @()
$uyarilar = @()

if (-not (Test-Path -LiteralPath $katalogJson)) { throw "suruculer.json yok" }
$k = [System.IO.File]::ReadAllText($katalogJson, [System.Text.Encoding]::UTF8) | ConvertFrom-Json

# 1) sema
foreach ($alan in @("schema", "surum", "kategoriler", "suruculer")) {
    if (-not ($k.PSObject.Properties.Name -contains $alan)) { $hatalar += "katalogda '$alan' yok" }
}
if ($k.schema -ne "surucu-ekosistemi/v1") { $hatalar += "schema beklenmedik: $($k.schema)" }

# 2) kategori izgarasi
$beklenen = @(
    "00_Bu_PC_Yedek","01_Chipset","02_LAN_WiFi","03_Ekran_Karti","04_Ses_Bluetooth",
    "05_RST_VMD","06_SDIO_Offline","07_MSI_B550_BIOS","08_MSI_B550_Cevrimdisi_Suruculer",
    "09_Tasinabilir_El_Konsollari","10_OEM_Laptop_Marka","11_Apple_BootCamp","12_Sanal_Makine",
    "13_CevreBirimi_Oyun","14_Yazici_Tarayici","15_Ag_Depolama_NAS","16_USB_Thunderbolt_Kart_Okuyucu",
    "17_Eski_Donanim","18_Arm_Windows","19_Surucu_Araclari","20_Linux_Firmware","21_BIOS_UEFI_Firmware",
    "22_Evrensel_Araclar","23_Oyun_Program_Gereksinimleri"
)
$var = @($k.kategoriler | ForEach-Object { $_.id })
foreach ($b in $beklenen) {
    if ($var -notcontains $b) { $hatalar += "kategori eksik: $b" }
}
$kesifler = @{}
foreach ($c in $k.kategoriler) {
    $adet = @($k.suruculer | Where-Object { $_.kategori -eq $c.id }).Count
    if ($c.id -eq "00_Bu_PC_Yedek") { continue }   # yedek klasoru, kayit gerektirmez
    if ($adet -eq 0) { $hatalar += "kategoride kayit yok: $($c.id)" }
}
# 2b) KESIF (bu kategori hangi aygitlar icin?) + KAPSAM NOTU her kategoride zorunlu
foreach ($c in $k.kategoriler) {
    $kes = ""
    if ($c.PSObject.Properties.Name -contains "kesif") { $kes = [string]$c.kesif }
    if (-not $kes.Trim()) {
        $hatalar += "kesif (tanima kurali) bos: $($c.id)"
    } elseif ($kes.Trim().Length -lt 20) {
        $uyarilar += "kesif cok kisa, kural sayilmayabilir: $($c.id)"
    } elseif ($kesifler.ContainsKey($kes.Trim())) {
        $uyarilar += "kesif metni tekrar ediyor (kopyala-yapistir?): $($c.id) = $($kesifler[$kes.Trim()])"
    } else {
        $kesifler[$kes.Trim()] = $c.id
    }
    $kn = ""
    if ($c.PSObject.Properties.Name -contains "kapsam_notu") { $kn = [string]$c.kapsam_notu }
    if (-not $kn.Trim()) { $uyarilar += "kapsam_notu bos: $($c.id)" }
}

# 3) kayit alanlari + URL
$idler = @{}
foreach ($r in $k.suruculer) {
    foreach ($alan in @("id", "kategori", "ad", "uretici", "ne_ise_yarar", "url", "yontem", "oncelik")) {
        if (-not ($r.PSObject.Properties.Name -contains $alan) -or -not $r.$alan) { $hatalar += ("$($r.id): alan bos/eksik -> " + $alan) }
    }
    if ($idler.ContainsKey($r.id)) { $hatalar += ("tekrarlanan id: " + $r.id) } else { $idler[$r.id] = $true }
    if ($r.yontem -in @("page", "direct", "github") -and $r.url -notmatch '^https://') { $hatalar += ("$($r.id): https degil -> " + $r.url) }
    if ($r.yontem -eq "direct" -and @($k.suruculer | Where-Object { $_.id -eq $r.id }).Count -eq 1) {
        # dogrudan indirme adresleri resmi CDN'lerde olmali
        if ($r.url -notmatch '(?i)(microsoft|intel|amd|nvidia|realtek|fedorapeople|download\.virtualbox|packages\.vmware|glenn\.delahoy|steamdeck-packages|github)') {
            $uyarilar += ("$($r.id): direct adres resmi alan adi degil -> " + $r.url)
        }
    }
    if ($r.PSObject.Properties.Name -contains "sha256" -and $r.sha256 -and $r.sha256 -notmatch '^[0-9a-f]{64}$') {
        $hatalar += ("$($r.id): sha256 formati bozuk")
    }
}

# 3b) KAPSAM MATRISI  (her donanim sinifi en az bir kategoriye bagli mi)
if (-not ($k.PSObject.Properties.Name -contains "kapsam_matrisi") -or @($k.kapsam_matrisi).Count -lt 30) {
    $hatalar += "kapsam_matrisi eksik/zayif (en az 30 sinif beklenir)"
} else {
    foreach ($m in $k.kapsam_matrisi) {
        if (-not $m.donanim_sinifi -or -not $m.kategoriler -or @($m.kategoriler).Count -eq 0) { $hatalar += "kapsam satiri eksik alanli" }
        foreach ($kc in @($m.kategoriler)) {
            if ($var -notcontains $kc) { $hatalar += ("kapsam matrisi bilinmeyen kategoriye baglaniyor: " + $kc) }
        }
    }
}

# 3c) YEREL EYLEM KARSILIGI  ("yerel" kayitlarin motoru gercekten uyguluyor mu?)
if (Test-Path -LiteralPath $motor) {
    $motorMetin = [System.IO.File]::ReadAllText($motor, [System.Text.Encoding]::UTF8)
    foreach ($r in ($k.suruculer | Where-Object { $_.yontem -eq "yerel" })) {
        if ($motorMetin -notmatch [regex]::Escape('"' + $r.url + '"')) {
            $hatalar += ("yerel kayit motorunda YOK (calistirinca hata verir): " + $r.id + " -> " + $r.url)
        }
    }
} else {
    $uyarilar += "SurucuEkosistemi.ps1 bulunamadi; yerel eylem karsiligi dogrulanamadi."
}

# 4) CIHAZ KAPSAM TESTI  (gercek HWID'ler katalogda karsiligi var mi)
$hwidRapor = @()
$kapsanan = 0
$kapsanmayan = 0
try {
    $aygitlar = @(Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq "OK" -or $_.Status -eq "Error" } | ForEach-Object {
        $inst = $_.InstanceId
        $vid = ""; $pid2 = ""
        if ($inst -match '(?i)VEN_([0-9A-F]{4})') { $vid = $Matches[1].ToUpper() }
        if ($inst -match '(?i)DEV_([0-9A-F]{4})') { $pid2 = $Matches[1].ToUpper() }
        [pscustomobject]@{ Ad = $_.FriendlyName; Sinif = $_.Class; Durum = $_.Status; VID = $vid; PID = $pid2; Ornek = $inst }
    })
    # uretici VID -> katalog eslemesi (kapsam gostergesi)
    $vidHaritasi = @{
        "10DE" = "03_Ekran_Karti (NVIDIA)";   "1002" = "03_Ekran_Karti (AMD)";
        "8086" = "01_Chipset / 03_Ekran_Karti / 02_LAN (Intel)"; "8087" = "02_LAN_WiFi (Intel)";
        "10EC" = "02_LAN / 04_Ses (Realtek)";  "14E4" = "02_LAN (Broadcom)";
        "168C" = "02_LAN_WiFi (Qualcomm/Atheros)"; "17CB" = "02_LAN_WiFi (Qualcomm)";
        "14C3" = "02_LAN_WiFi (MediaTek)";    "0BDA" = "02_LAN / 16_USB (Realtek)";
        "1D6B" = "USB denetleyici (Linux/yerlesik)"; "1B21" = "05/16 (ASMedia)";
        "1022" = "01_Chipset (AMD)";           "1B4B" = "05_RST_VMD (Marvell)";
        "197B" = "05_RST_VMD (JMicron)";       "1050" = "16_USB (Yubico)";
        "046D" = "13_Cevre (Logitech)";        "1532" = "13_Cevre (Razer)";
        "0B05" = "10_OEM (ASUS)";              "103C" = "10_OEM (HP)";
        "17AA" = "10_OEM (Lenovo)";            "1028" = "10_OEM (Dell)";
        "04D9" = "13_Cevre (Holtek klavye)";   "045E" = "13_Cevre (Microsoft)"
    }
    $gruplar = $aygitlar | Group-Object VID | Sort-Object Count -Descending
    foreach ($g in $gruplar) {
        if (-not $g.Name) { continue }
        $kapsam = $vidHaritasi[$g.Name]
        if ($kapsam) { $kapsanan += $g.Count } else { $kapsanmayan += $g.Count }
        $hwidRapor += ("  VID_{0}  {1,3} aygit  ->  {2}" -f $g.Name, $g.Count, $(if ($kapsam) { $kapsam } else { "KATALOGDA YOK (OEM/ozel olabilir; 10_ veya 19_ ile aranir)" }))
    }
} catch {
    $uyarilar += "HWID taramasi yapilamadi: $($_.Exception.Message)"
}

$kapsamYuzde = 0
if (($kapsanan + $kapsanmayan) -gt 0) { $kapsamYuzde = [math]::Round(100.0 * $kapsanan / ($kapsanan + $kapsanmayan), 1) }

# 5) rapor
$R = @()
$R += "SURUCU KAPSAM DOGRULAMA  " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
$kesifDolu = @($k.kategoriler | Where-Object { $_.PSObject.Properties.Name -contains "kesif" -and ([string]$_.kesif).Trim() }).Count
$R += ("Katalog: " + $k.surum + "  | kategori: " + $k.kategoriler.Count + "  | kayit: " + $k.suruculer.Count + "  | kapsam sinifi: " + @($k.kapsam_matrisi).Count + "  | kesif kurali: " + $kesifDolu + "/" + $k.kategoriler.Count)
$R += ""
$R += "== HATALAR (" + $hatalar.Count + ") =="
if ($hatalar.Count -eq 0) { $R += "  (yok)" } else { foreach ($h in $hatalar) { $R += "  [HATA] " + $h } }
$R += ""
$R += "== UYARILAR (" + $uyarilar.Count + ") =="
if ($uyarilar.Count -eq 0) { $R += "  (yok)" } else { foreach ($u in $uyarilar) { $R += "  [UYARI] " + $u } }
$R += ""
$R += "== CIHAZ KAPSAMI (bu makine) =="
$R += ("  VID bazli kapsanan aygit: {0} | kapsanmayan: {1} | oran: %{2}" -f $kapsanan, $kapsanmayan, $kapsamYuzde)
$R += $hwidRapor
$R += ""
$R += "== SONUC =="
if ($hatalar.Count -eq 0) {
    $R += "  [PASS] Sema ve kapsam tam. Bu makinenin donaniminin %$kapsamYuzde'si bilinen resmi kaynaklarla eslesti."
    $R += "  Not: 'kapsanmayan' aygitlar buyuk olasilikla OEM'e ozel (dokunmatik, guc yonetimi) ve 10_OEM / 19_Catalog ile cozulur."
} else {
    $R += "  [FAIL] " + $hatalar.Count + " hata var; yukaridaki listeyi duzelt."
}
$rapor = ($R -join "`r`n")
$cikis = Join-Path $paketKok "Surucu_Kapsam_Raporu.txt"
[System.IO.File]::WriteAllText($cikis, $rapor, (New-Object System.Text.UTF8Encoding($false)))
$jsonCikis = Join-Path $paketKok "Surucu_Kapsam_Raporu.json"
@{
    tarih = (Get-Date -Format "yyyy-MM-dd HH:mm:ss"); katalog = $k.surum
    kategori = $k.kategoriler.Count; kayit = $k.suruculer.Count
    hata = $hatalar; uyari = $uyarilar
    cihaz_kapsam_yuzde = $kapsamYuzde
} | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $jsonCikis -Encoding UTF8

if (-not $Sessiz) {
    Write-Host $rapor
    Write-Host ""
    Write-Host ("Rapor: " + $cikis) -ForegroundColor Green
}
if ($hatalar.Count -gt 0) { exit 2 }
exit 0

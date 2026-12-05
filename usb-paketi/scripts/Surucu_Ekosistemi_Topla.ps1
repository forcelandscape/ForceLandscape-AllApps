# ============================================================================
#  Surucu_Ekosistemi_Topla.ps1
#
#  Bu betik HICBIR SEY SILMEZ. Mevcut Ventoy USB'sindeki (G:) 5 ISO'yu,
#  67 INF surucu yedegini ve Yedekler\ klasorunu korur; yalnizca:
#
#    1) Suruculer\ klasorune 24 kategoriyi + suruculer.json katalogunu ekler
#    2) Mevcut 01..08 klasorlerinin ICERIGINE dokunmaz (yalnizca eksikse olusturur)
#    3) Ana menu (0_BASLA_USB_ANA_MENU_YONETICI.bat) varsa yedekler, sonra
#       [S] SURUCU EKOSISTEMI girisi eklenmis surumu yerlestirir
#    4) Ne yaptigini USB kokunde SURUCU_EKLENDI_RAPORU.txt olarak yazar
#
#  Kullanim:
#    .\Surucu_Ekosistemi_Topla.ps1 -UsbDrive G
#    .\Surucu_Ekosistemi_Topla.ps1 -UsbDrive auto
#    .\Surucu_Ekosistemi_Topla.ps1 -NoUsbWrite          (sadece paket icinde hazirla)
# ============================================================================

[CmdletBinding()]
param(
    [string]$UsbDrive = "",
    [switch]$NoUsbWrite,
    [switch]$Sessiz
)

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$paketKok = Split-Path -Parent $PSScriptRoot
$sablon = Join-Path $paketKok "sablon"
$kaynakSuruculer = Join-Path $sablon "Suruculer"

function Say([string]$m, [string]$r = "Gray") { if (-not $Sessiz) { Write-Host $m -ForegroundColor $r } }

function Get-UsbHedef {
    if ($UsbDrive -and $UsbDrive -ne "auto") {
        $h = $UsbDrive.Trim().TrimEnd(':').ToUpper()
        if ($h -eq "C") { throw "C: sistem surucusu; USB hedefi olamaz." }
        if (-not (Test-Path "${h}:\")) { throw "$h: bulunamadi." }
        return "${h}:"
    }
    # Ventoy etiketli birim
    $v = Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.FileSystemLabel -eq "Ventoy" -and $_.DriveLetter }
    if ($v) { return ("$($v.DriveLetter):") }
    if ($UsbDrive -eq "auto") { throw "Ventoy etiketli USB bulunamadi; harfi elle ver (-UsbDrive G)." }
    return $null
}

function Copy-YoksaSilme {
    param([string]$Kaynak, [string]$Hedef)
    if (-not (Test-Path -LiteralPath $Kaynak)) { return 0 }
    New-Item -ItemType Directory -Path $Hedef -Force | Out-Null
    $n = 0
    Get-ChildItem -LiteralPath $Kaynak -Recurse -File -Force | ForEach-Object {
        $rel = $_.FullName.Substring($Kaynak.Length).TrimStart('\')
        $dst = Join-Path $Hedef $rel
        $d = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
        # var olan dosyayi ASLA ezme; sadece eksikse kopyala
        if (-not (Test-Path -LiteralPath $dst)) {
            Copy-Item -LiteralPath $_.FullName -Destination $dst -Force
            $n++
        }
    }
    return $n
}

function Write-Utf8NoBomYerel([string]$Yol, [string]$Icerik) {
    $d = Split-Path -Parent $Yol
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    [System.IO.File]::WriteAllText($Yol, $Icerik, (New-Object System.Text.UTF8Encoding($false)))
}

function Add-SurucuGirisiAnaMenuye {
    param([string]$HedefKok)
    $menu = Join-Path $HedefKok "0_BASLA_USB_ANA_MENU_YONETICI.bat"
    if (-not (Test-Path -LiteralPath $menu)) {
        Say "  [NOT] Ana menu yok; [S] girisi eklenemedi (Suruculer\0_SURUCU_MERKEZI.bat dogrudan calisir)." "Yellow"
        return
    }
    $icerik = [System.IO.File]::ReadAllText($menu, [System.Text.Encoding]::UTF8)
    if ($icerik -match "SURUCU_MERKEZI") { Say "  [OK] Ana menude surucu girisi zaten var." "Green"; return }
    # yedek (varsa tekrar yedekleme)
    $yedek = $menu + ".surucu-oncesi-yedek"
    if (-not (Test-Path -LiteralPath $yedek)) { Copy-Item -LiteralPath $menu -Destination $yedek -Force }
    $bas = Join-Path $HedefKok "S_SURUCU_EKOSISTEMI.bat"
    $basIcerik = "@echo off`r`nchcp 65001 >nul`r`ntitle SURUCU EKOSISTEMI`r`ncall `"%~dp0Suruculer\0_SURUCU_MERKEZI.bat`"`r`n"
    Write-Utf8NoBomYerel -Yol $bas -Icerik $basIcerik
    # PowerShell ana menuye [S] satiri + secim ekle (mevcut menuyu bozmadan)
    $menuPs = Join-Path $HedefKok "_Menu\Usb_Ana_Menu.ps1"
    if (Test-Path -LiteralPath $menuPs) {
        $mp = [System.IO.File]::ReadAllText($menuPs, [System.Text.Encoding]::UTF8)
        $psYedek = $menuPs + ".surucu-oncesi-yedek"
        if (-not (Test-Path -LiteralPath $psYedek)) { Copy-Item -LiteralPath $menuPs -Destination $psYedek -Force }
        if ($mp -notmatch 'SURUCU EKOSISTEMI') {
            # 1) MENU: "[0] Cikis" satirinin ustune [S]
            $menuSatiri = "    Write-Host ""  S) SURUCU EKOSISTEMI - 24 kategori, 254 resmi kayit, kapsam matrisi"" -ForegroundColor Magenta"
            $mp = $mp -replace '([ \t]*Write-Host\s+"\s*\[0\] Cikis")', ($menuSatiri + "`r`n`$1")
            # 2) SECIM METNI: parantez icinde S de yazsin (hangi surum olursa olsun esnek)
            $mp = $mp -replace '(Read-Host\s+"`n\s*Secimin\s*\()([^)]*)(\)")', '${1}${2}, S${3}'
            # 3) SWITCH: "0" dalinin hemen ONUNE "S" dali
            $sDali = "        ""S""  { Start-RelBat ""Suruculer\0_SURUCU_MERKEZI.bat"" }`r`n"
            if ($mp -match '(?m)^\s*"0"\s*\{') {
                $mp = $mp -replace '(?m)^(\s*"0"\s*\{)', ($sDali + '$1')
            } else {
                Say "  [NOT] Switch '0' dali bulunamadi; [S] girisi eklenemedi (S_SURUCU_EKOSISTEMI.bat yine calisir)." "Yellow"
            }
            $degisti = ($mp -match '(?m)^\s*"S"\s*\{')
            if ($degisti) {
                Write-Utf8NoBomYerel -Yol $menuPs -Icerik $mp
                Say "  [OK] _Menu\Usb_Ana_Menu.ps1 icine [S] satiri + secim dali eklendi (yedek: .surucu-oncesi-yedek)." "Green"
            } else {
                Say "  [NOT] [S] dali yazilamadi; menu degistirilmedi (mevcut menu bozulmadi)." "Yellow"
            }
        } else {
            Say "  [OK] Ana menu (PowerShell) zaten surucu girisini iceriyor." "Green"
        }
    }
    Say "  [OK] S_SURUCU_EKOSISTEMI.bat olusturuldu." "Green"
}

# ---------------------------------------------------------------- 1) pakette hazirla
Say "== 1) Katalog ve kategori klasorleri paket icinde hazirlaniyor ==" "Cyan"
$katalogJson = Join-Path $kaynakSuruculer "suruculer.json"
if (-not (Test-Path -LiteralPath $katalogJson)) { throw "suruculer.json yok: $katalogJson" }
$kat = ([System.IO.File]::ReadAllText($katalogJson, [System.Text.Encoding]::UTF8) | ConvertFrom-Json)
foreach ($k in $kat.kategoriler) {
    $d = Join-Path $kaynakSuruculer $k.id
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    # her kategoriye kisa bir OKU.txt (tur/liste)
    $oku = Join-Path $d "OKU_NE_VAR_BURADA.txt"
    if (-not (Test-Path -LiteralPath $oku)) {
        $satir = @("$($k.ad)  ($($k.id))", ("=" * ($k.ad.Length + $k.id.Length + 5)), "", $k.aciklama, "", "NOTLAR:")
        foreach ($n in $k.notlar) { $satir += (" - " + $n) }
        $satir += ""
        $satir += "Kayitlar:"
        foreach ($r in ($kat.suruculer | Where-Object { $_.kategori -eq $k.id })) {
            $satir += (" - " + $r.ad + "  [" + $r.uretici + "]  " + $r.url)
        }
        $satir += ""
        $satir += ("KESIF (bu kategori hangi aygitlar icin): " + $k.kesif)
        $satir += ("KAPSAM: " + $k.kapsam_notu)
        $satir += ""
        $satir += "Indirmek icin: ..\0_SURUCU_MERKEZI.bat -> kategori numarasi"
        $satir += "                  (sayfa kayitlari: [5] resmi sayfa / [7] indirdigin dosyayi kaydet)"
        Write-Utf8NoBomYerel -Yol $oku -Icerik ($satir -join "`r`n")
    }
}
Say ("  [OK] " + $kat.kategoriler.Count + " kategori, " + $kat.suruculer.Count + " kayit.") "Green"

# ---------------------------------------------------------------- 2) USB'ye yaz
if ($NoUsbWrite) {
    Say "`n-NoUsbWrite: USB'ye yazilmadi. (paket icinde hazir)" "Yellow"
    exit 0
}

$usb = $null
try { $usb = Get-UsbHedef } catch { Say ("HATA: " + $_.Exception.Message) "Red"; exit 1 }
if (-not $usb) {
    Say "USB bulunamadi. -UsbDrive G ile harfi ver." "Red"
    exit 1
}
Say ("`n== 2) USB'ye yaziliyor: " + $usb + "  (SILME YOK, yalnizca ekleme) ==") "Cyan"
if (-not (Test-Path -LiteralPath (Join-Path $usb "ventoy"))) {
    Say "  [DIKKAT] Bu birimde 'ventoy' klasoru yok. Yine de yalnizca Suruculer\ eklenir; mevcut dosyalara dokunulmaz." "Yellow"
}

# 2a) Suruculer klasoru (var olanlari ezmeden)
$n = Copy-YoksaSilme -Kaynak $kaynakSuruculer -Hedef (Join-Path $usb "Suruculer")
Say ("  [OK] Suruculer\ : " + $n + " yeni dosya eklendi (mevcut dosyalar korundu).") "Green"

# 2b) Programlar\7-Zip_Portable (7za.exe arsiv acmak icin) - yoksa not dus
$z = Join-Path $usb "Programlar\7-Zip_Portable\7za.exe"
if (-not (Test-Path -LiteralPath $z)) {
    Say "  [NOT] Programlar\7-Zip_Portable\7za.exe yok. Arsiv (zip/7z) acmak icin 4_ISO_ve_Programlari_Otomatik_Indir.bat ile 7-Zip portable indir." "Yellow"
}

# 2c) Ana menu girisi
Add-SurucuGirisiAnaMenuye -HedefKok $usb

# 2d) Rapor
$rapor = @()
$rapor += "SURUCU EKOSISTEMI EKLENDI  " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
$rapor += "USB: " + $usb
$rapor += "Kategori: " + $kat.kategoriler.Count + " | Kayit: " + $kat.suruculer.Count
$rapor += "Kapsam sinifi: " + @($kat.kapsam_matrisi).Count + " (suruculer.json -> kapsam_matrisi)"
$rapor += "Yeni eklenen dosya: " + $n
$rapor += ""
$rapor += "ACILIS: " + $usb + "\Suruculer\0_SURUCU_MERKEZI.bat  veya  " + $usb + "\S_SURUCU_EKOSISTEMI.bat"
$rapor += ""
$rapor += "KORUNANLAR (dokunulmadi):"
$rapor += " - ISO\ klasoru (5 ISO)"
$rapor += " - Suruculer\00_Bu_PC_Yedek (67 INF)"
$rapor += " - Yedekler\ klasoru"
$rapor += " - Mevcut 01..08 klasor icerikleri (yalnizca eksik dosya eklendi)"
$rapor += " - 0_BASLA_USB_ANA_MENU_YONETICI.bat (yedeklendi: .surucu-oncesi-yedek)"
Write-Utf8NoBomYerel -Yol (Join-Path $usb "SURUCU_EKLENDI_RAPORU.txt") -Icerik ($rapor -join "`r`n")
Say "`n  [OK] Rapor: $usb\SURUCU_EKLENDI_RAPORU.txt" "Green"
Say "`nBITTI. USB guvenle cikarilabilir." "Cyan"

# ============================================================================
#  Suruculer_Menu.ps1  -  SURUCU EKOSISTEMI (evrensel surucu merkezi)
#
#  Cift tikla: Suruculer\0_SURUCU_MERKEZI.bat  ->  bu dosya
#  Katalog   : Suruculer\suruculer.json  (24 kategori / ~254 kayit)
#  Motor     : Suruculer\scripts\SurucuEkosistemi.ps1
#
#  Hicbir komut yazmadan: kategori sec -> kayit sec -> indir/kur/dogrula.
# ============================================================================

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$scriptsDir = Join-Path $PSScriptRoot ""
. (Join-Path $PSScriptRoot "SurucuEkosistemi.ps1")
Import-SurucuKatalog -Kok (Split-Path -Parent $PSScriptRoot) | Out-Null
$surucuDizin = Get-SurucuDizin
$logDizin = Join-Path $surucuDizin "_Loglar"
New-Item -ItemType Directory -Path $logDizin -Force | Out-Null
$kurulumLog = Join-Path $logDizin ("kurulum_" + (Get-Date -Format "yyyyMMdd_HHmmss") + ".log")

function Get-KatalogDurum {
    <#
      Bir kategorinin GERCEK durumu. Kayit tipleri farkli davranir:
        direct/github -> dosya otomatik iner; var mi diye bakilir
        page          -> ureticinin sayfasi; ancak [7] ile elle kaydedilirse "var" sayilir
        yerel         -> dosya degil, paket icindeki arac; durum hesabina katilmaz
      Durumlar: hazir | kismi | bos | sayfa (hic oto-indirilebilir kayit yok) | gerekmez
    #>
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $model = [string]$cs.Model; $mfr = [string]$cs.Manufacturer
    $arm = ($env:PROCESSOR_ARCHITECTURE -eq "ARM64")
    $bb = [string](Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue).Product
    $sonuc = @{}
    foreach ($k in (Get-SurucuKategoriListe)) {
        $kayitlar = @(Get-SurucuKayitlar $k.id)
        # yerel eylemler (arac) dosya tutmadigi icin sayilmaz
        $dosyaKayitlari = @($kayitlar | Where-Object { $_.yontem -ne "yerel" })
        $otoKayitlar = @($kayitlar | Where-Object { $_.yontem -eq "direct" -or $_.yontem -eq "github" })

        $otoVar = 0
        foreach ($r in $otoKayitlar) { if (Test-Path -LiteralPath (Get-SurucuHedef $r)) { $otoVar++ } }
        $elleVar = 0
        foreach ($r in $kayitlar) { if (Test-Path -LiteralPath (Get-SurucuKayitIzi $r)) { $elleVar++ } }

        $var = $otoVar + $elleVar
        $toplam = $dosyaKayitlari.Count
        if ($toplam -eq 0) { $durum = "sayfa" }
        elseif ($var -eq 0) { $durum = if ($otoKayitlar.Count -eq 0) { "sayfa" } else { "bos" } }
        elseif ($var -ge $toplam) { $durum = "hazir" }
        else { $durum = "kismi" }

        # kesif kurali -> "gerekmez" (yalnizca kesin tespit varsa)
        $gerekmez = $false
        switch ($k.id) {
            "07_MSI_B550_BIOS" { $gerekmez = -not ($bb -match "B550 GAMING GEN3|MS-7B86") }
            "08_MSI_B550_Cevrimdisi_Suruculer" { $gerekmez = -not ($bb -match "B550 GAMING GEN3|MS-7B86") }
            "09_Tasinabilir_El_Konsollari" { $gerekmez = -not ($model -match "(?i)Steam Deck|ROG Ally|Legion Go|Claw|AYANEO|GPD|ONEXPLAYER") }
            "11_Apple_BootCamp" { $gerekmez = -not ($mfr -match "(?i)Apple") }
            "12_Sanal_Makine" { $gerekmez = -not ($model -match "(?i)VirtualBox|VMware|Virtual Machine|Hyper-V|QEMU") }
            "18_Arm_Windows" { $gerekmez = -not $arm }
        }
        if ($gerekmez) { $durum = "gerekmez" }

        $sonuc[$k.id] = [pscustomobject]@{
            durum  = $durum
            var    = $var
            toplam = $toplam
            oto    = $otoKayitlar.Count
            sayfa  = @($kayitlar | Where-Object { $_.yontem -eq "page" }).Count
        }
    }
    return $sonuc
}

function Get-Onay([string]$Soru) {
    $c = Read-Host ("  " + $Soru + "  [e/H]")
    return ($c -match '^(?i)(e|evet|y|yes)$')
}

function Write-Baslik2([string]$m) {
    Write-Host ""
    Write-Host ("=" * 78) -ForegroundColor DarkCyan
    Write-Host (" " + $m) -ForegroundColor Cyan
    Write-Host ("=" * 78) -ForegroundColor DarkCyan
}

function Get-GercekDogrulama {
    param([object]$Kayit)
    $d = Get-SurucuDurum $Kayit
    $imzaMetni = "-"
    $hedef = Get-SurucuHedef $Kayit
    if (Test-Path -LiteralPath $hedef) {
        $imza = Test-SurucuImza $hedef
        $imzaMetni = if ($imza.ok) { "imza OK" } else { "imza: " + $imza.durum }
    }
    return [pscustomobject]@{ kanit = $d.kanit; imza = $imzaMetni }
}

function Show-Kayitlar([string]$KategoriId) {
    $k = Get-SurucuKategori $KategoriId
    $liste = Get-SurucuKayitlar $KategoriId
    while ($true) {
        Clear-Host
        Write-Baslik2 ($k.ad + "   [" + $KategoriId + "]")
        Write-Host (" " + $k.aciklama) -ForegroundColor Gray
        foreach ($n in $k.notlar) { Write-Host ("   * " + $n) -ForegroundColor DarkGray }
        Write-Host ""
        Write-Host (" {0,-4} {1,-42} {2,-12} {3}" -f "#", "Ad", "Uretici", "Onem") -ForegroundColor Yellow
        Write-Host (" " + ("-" * 74)) -ForegroundColor DarkGray
        $i = 0
        foreach ($r in $liste) {
            $i++
            $renk = switch ($r.oncelik) { "zorunlu" { "White" } "acil-plan" { "Red" } "onerilen" { "Green" } default { "Gray" } }
            $tip = switch ($r.yontem) { "direct" { "indir" } "github" { "github" } "yerel" { "yerel" } default { "sayfa" } }
            Write-Host (" [{0,2}] {1,-38} {2,-10} {3,-7} {4}" -f $i, $r.ad, $r.uretici, $tip, $r.oncelik) -ForegroundColor $renk
        }
        Write-Host ""
        Write-Host "  1-$($liste.Count)=kayit sec   H=hepsini indir   G=geri" -ForegroundColor DarkYellow
        $sec = (Read-Host "  Secim (1-$($liste.Count), H, G)").Trim()
        if ($sec -match '^(?i)(g|geri|0)$') { return }
        if ($sec -match '^(?i)(h|hepsi)$') {
            Write-Host ""
            Write-Host "  DIKKAT: Bu kategorideki TUM kayitlar indirilecek (GB'larca olabilir)." -ForegroundColor Yellow
            if (Get-Onay "Devam?") {
                foreach ($r in $liste) {
                    if ($r.yontem -eq "page" -or $r.yontem -eq "yerel") {
                        Write-Host ("`n>> ATLANDI (sayfa/yerel): " + $r.ad) -ForegroundColor DarkGray
                        continue
                    }
                    Write-Host ("`n>> " + $r.ad) -ForegroundColor Cyan
                    $null = Save-SurucuDosya -Kayit $r
                }
                [void](Read-Host "`n  Enter ile devam")
            }
            continue
        }
        $idx = 0
        if (-not [int]::TryParse($sec, [ref]$idx)) { continue }
        if ($idx -lt 1 -or $idx -gt $liste.Count) { continue }
        $r = $liste[$idx - 1]
        Show-KayitMenu $r
    }
}

function Show-KayitMenu([object]$Kayit) {
    while ($true) {
        Clear-Host
        Write-Baslik2 $Kayit.ad
        Write-Host (" Uretici    : " + $Kayit.uretici) -ForegroundColor Gray
        Write-Host (" Ne ise yarar: " + $Kayit.ne_ise_yarar) -ForegroundColor White
        Write-Host (" Resmi kaynak: " + $Kayit.url) -ForegroundColor DarkCyan
        Write-Host (" Onem        : " + $Kayit.oncelik + "   |   Yontem: " + $Kayit.yontem + "   |   Ehliyet: " + $Kayit.lisans) -ForegroundColor Gray
        if ($Kayit.PSObject.Properties.Name -contains "not" -and $Kayit.not) { Write-Host (" NOT         : " + $Kayit.not) -ForegroundColor Yellow }
        if ($Kayit.PSObject.Properties.Name -contains "uyari" -and $Kayit.uyari) { Write-Host (" UYARI       : " + $Kayit.uyari) -ForegroundColor Red }
        if ($Kayit.PSObject.Properties.Name -contains "sha256" -and $Kayit.sha256) { Write-Host (" SHA-256     : " + $Kayit.sha256) -ForegroundColor DarkGreen }
        Write-Host ""

        if ($Kayit.yontem -eq "yerel") {
            Write-Host (" EYLEM        : " + (Get-YerelEylemAdi $Kayit.url)) -ForegroundColor Cyan
            Write-Host " Bu kayit indirilecek dosya degil, paketin icindeki bir araçtir." -ForegroundColor DarkGray
            Write-Host ""
            Write-Host "  [1] CALISTIR (yerel eylem)" -ForegroundColor Green
            Write-Host "  [5] Resmi sayfayi ac (varsa)" -ForegroundColor White
            Write-Host "  [0] Geri" -ForegroundColor DarkGray
            $sec = (Read-Host "  Secim").Trim()
            if ($sec -eq "1") {
                try { Invoke-SurucuYerelEylem -Kayit $Kayit } catch { Write-Host ("  [HATA] " + $_.Exception.Message) -ForegroundColor Red }
                [void](Read-Host "`n  Enter")
            } elseif ($sec -eq "5" -and $Kayit.url -match '^https?://') { try { Start-Process $Kayit.url } catch { } }
            elseif ($sec -eq "0") { return }
            continue
        }

        $dogr = Get-GercekDogrulama $Kayit
        Write-Host (" BU MAKINEDE  : " + $dogr.kanit) -ForegroundColor Cyan
        Write-Host (" DOSYA        : " + $dogr.imza) -ForegroundColor Cyan
        Write-Host ""
        if ($Kayit.yontem -eq "page") {
            Write-Host "  [1] Resmi indirme SAYFASINI ac (otomatik dosya yok)" -ForegroundColor Yellow
            Write-Host "  [7] Indirdigim dosyayi kaydet (hash + imza)" -ForegroundColor Yellow
        } else {
            Write-Host "  [1] Indir (SHA-256/imza dogrulamali)" -ForegroundColor White
        }
        Write-Host "  [2] Indir + Kur (geri yukleme noktasi alinir)" -ForegroundColor White
        Write-Host "  [3] Sadece INF'leri kur (pnputil, arsivden)" -ForegroundColor White
        Write-Host "  [4] Yeniden dogrula (gercek durum)" -ForegroundColor White
        Write-Host "  [5] Resmi indirme sayfasini ac (tarayici)" -ForegroundColor White
        Write-Host "  [6] Klasoru ac" -ForegroundColor White
        Write-Host "  [7] Tarayicidan indirdigim dosyayi sec ve kaydet (hash + imza)" -ForegroundColor White
        Write-Host "  [0] Geri" -ForegroundColor DarkGray
        $sec = (Read-Host "  Secim").Trim()
        switch ($sec) {
            "1" {
                if ($Kayit.yontem -eq "page") {
                    Write-Host "  Sayfa aciliyor; surumu SEN sececeksin. Indirdikten sonra [7] ile kaydet." -ForegroundColor Yellow
                    try { Start-Process $Kayit.url } catch { Write-Host "  Tarayici acilamadi." -ForegroundColor Red }
                    [void](Read-Host "`n  Enter")
                    continue
                }
                $ok = Save-SurucuDosya -Kayit $Kayit
                if ($ok) { Write-Host "  [OK] Indirildi / dogrulandi." -ForegroundColor Green } else { Write-Host "  [RED] Indirilemedi / dogrulanamadi (yukaridaki satiri oku)." -ForegroundColor Red }
                [void](Read-Host "`n  Enter")
            }
            "2" {
                if ($Kayit.yontem -eq "page") {
                    Write-Host "  Bu kayit SAYFA: otomatik 'indir+kur' yok. Once [1] ile sayfadan surumu indir, [7] ile kaydet, sonra [3]/[2]." -ForegroundColor Yellow
                    [void](Read-Host "`n  Enter")
                    continue
                }
                if (-not (Get-Onay ("'" + $Kayit.ad + "' simdi KURULACAK. Emin misin?"))) { continue }
                $null = Save-SurucuDosya -Kayit $Kayit
                $hedef = Get-SurucuHedef $Kayit
                # geri yukleme noktasi
                try {
                    Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
                    Checkpoint-Computer -Description ("Surucu_Oncesi_" + $Kayit.id) -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
                    Write-Host "  [OK] Geri yukleme noktasi alindi." -ForegroundColor Green
                } catch { Write-Host ("  [NOT] Geri yukleme noktasi alinamadi: " + $_.Exception.Message) -ForegroundColor Yellow }

                if ($hedef -match '(?i)\.(zip|7z|rar)$') {
                    $cikar = Join-Path (Split-Path -Parent $hedef) ("_acilan_" + $Kayit.id)
                    New-Item -ItemType Directory -Path $cikar -Force | Out-Null
                    if (Expand-SurucuArsiv $hedef $cikar) {
                        $sonuc = Install-SurucuInf -Dizin $cikar -LogYolu $kurulumLog
                        Write-Host ("  " + $sonuc.mesaj) -ForegroundColor $(if ($sonuc.ok) { "Green" } else { "Red" })
                    } else { Write-Host "  [RED] Arsiv acilamadi (7za gerekli)." -ForegroundColor Red }
                } elseif ($hedef -match '(?i)\.inf$') {
                    $sonuc = Install-SurucuInf -Dizin (Split-Path -Parent $hedef) -LogYolu $kurulumLog
                    Write-Host ("  " + $sonuc.mesaj) -ForegroundColor $(if ($sonuc.ok) { "Green" } else { "Red" })
                } else {
                    $sessiz = if ($Kayit.PSObject.Properties.Name -contains "sessiz" -and $Kayit.sessiz) { $Kayit.sessiz } else { "" }
                    if (-not $sessiz) { $sessiz = Read-Host "  Sessiz kurulum parametresi (bos = /S)" }
                    $sonuc = Install-SurucuSessiz -Dosya $hedef -Sessiz $sessiz
                    Write-Host ("  " + $sonuc.mesaj) -ForegroundColor $(if ($sonuc.ok) { "Green" } else { "Red" })
                }
                Write-Host ""
                $dogr = Get-GercekDogrulama $Kayit
                Write-Host ("  GERCEK DURUM: " + $dogr.kanit) -ForegroundColor Cyan
                [void](Read-Host "`n  Enter")
            }
            "3" {
                $hedef = Get-SurucuHedef $Kayit
                if (-not (Test-Path -LiteralPath $hedef)) {
                    Write-Host "  Once dosyayi kategori klasorune koy ([1] sayfa / [7] elle kaydet)." -ForegroundColor Yellow
                } elseif ($hedef -match '(?i)\.(zip|7z|rar)$') {
                    $cikar = Join-Path (Split-Path -Parent $hedef) ("_acilan_" + $Kayit.id)
                    New-Item -ItemType Directory -Path $cikar -Force | Out-Null
                    if (Expand-SurucuArsiv $hedef $cikar) {
                        $sonuc = Install-SurucuInf -Dizin $cikar -LogYolu $kurulumLog
                        Write-Host ("  " + $sonuc.mesaj) -ForegroundColor $(if ($sonuc.ok) { "Green" } else { "Red" })
                    } else { Write-Host "  [RED] Arsiv acilamadi." -ForegroundColor Red }
                } else {
                    $sonuc = Install-SurucuInf -Dizin (Split-Path -Parent $hedef) -LogYolu $kurulumLog
                    Write-Host ("  " + $sonuc.mesaj) -ForegroundColor $(if ($sonuc.ok) { "Green" } else { "Red" })
                }
                [void](Read-Host "`n  Enter")
            }
            "4" {
                $dogr = Get-GercekDogrulama $Kayit
                Write-Host ("  KANIT: " + $dogr.kanit) -ForegroundColor Cyan
                Write-Host ("  DOSYA: " + $dogr.imza) -ForegroundColor Cyan
                [void](Read-Host "`n  Enter")
            }
            "5" { try { Start-Process $Kayit.url } catch { Write-Host "  Tarayici acilamadi." -ForegroundColor Red } ; Start-Sleep 1 }
            "7" {
                $ok = Save-SurucuElleIndirilen -Kayit $Kayit
                if (-not $ok) { Write-Host "  Islem yapilmadi / dogrulanamadi." -ForegroundColor Yellow }
                [void](Read-Host "`n  Enter")
            }
            "6" {
                $d = Join-Path $surucuDizin $Kayit.kategori
                New-Item -ItemType Directory -Path $d -Force | Out-Null
                Start-Process explorer.exe -ArgumentList $d
            }
            "0" { return }
        }
    }
}

function Show-KalanAygitlar {
    while ($true) {
        Clear-Host
        Write-Baslik2 "KALAN / BILINMEYEN AYGITLAR (surucusu eksik olanlar)"
        $kalan = Get-KalanBilinmeyenAygit
        if ($kalan.Count -eq 0) {
            Write-Host "  (yok) Bu makinede surucusu tanimsiz aygit gorunmuyor." -ForegroundColor Green
        } else {
            $i = 0
            foreach ($k in $kalan) {
                $i++
                Write-Host (" [{0,2}] {1,-8} {2,-22} {3}" -f $i, $k.Status, $k.Class, $k.FriendlyName)
                Write-Host ("       " + $k.InstanceId) -ForegroundColor DarkGray
            }
            Write-Host ""
            Write-Host "  S = HWID'yi panoya kopyala (Update Catalog'da ara)" -ForegroundColor DarkYellow
        }
        Write-Host "  R = rapor yaz (masaustune Surucu_Raporu.txt)" -ForegroundColor DarkYellow
        Write-Host "  D = SDIO (06) ile otomatik eslestir" -ForegroundColor DarkYellow
        Write-Host "  0 = geri" -ForegroundColor DarkGray
        $sec = (Read-Host "  Secim").Trim()
        if ($sec -eq "0") { return }
        if ($sec -match '^(?i)s$' -and $kalan.Count -gt 0) {
            $idx = [int](Read-Host "  Kac numarali aygit?") - 1
            if ($idx -ge 0 -and $idx -lt $kalan.Count) {
                Set-Clipboard -Value $kalan[$idx].InstanceId
                Write-Host "  [OK] Panoya kopyalandi: $($kalan[$idx].InstanceId)" -ForegroundColor Green
                Write-Host "  Simdi: https://www.catalog.update.microsoft.com/ adresinde yapistir ve ara." -ForegroundColor Cyan
                Start-Process "https://www.catalog.update.microsoft.com/"
                [void](Read-Host "`n  Enter")
            }
        }
        if ($sec -match '^(?i)r$') {
            $masaustu = [Environment]::GetFolderPath("Desktop")
            $yol = Join-Path $masaustu "Surucu_Raporu.txt"
            [void](Write-SurucuRapor -Yol $yol)
            Start-Process notepad.exe -ArgumentList ("`"" + $yol + "`"")
        }
        if ($sec -match '^(?i)d$') {
            $sdio = Join-Path $surucuDizin "06_SDIO_Offline"
            if (Test-Path -LiteralPath $sdio) { Start-Process explorer.exe -ArgumentList $sdio }
            else { Write-Host "  06_SDIO_Offline klasoru yok; once indir." -ForegroundColor Yellow }
            [void](Read-Host "`n  Enter")
        }
    }
}

function Test-KategoriGerekli([string]$KategoriId) {
    <#
      Kategori bu makinede GERCEKTEN gerekli mi?
      "gerekmez" yalnizca kesin tespit varsa doner; suphe varsa $true (temkinli taraf).
    #>
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $model = [string]$cs.Model; $mfr = [string]$cs.Manufacturer
    $bb = [string](Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue).Product
    switch ($KategoriId) {
        "07_MSI_B550_BIOS" { return ($bb -match "B550 GAMING GEN3|MS-7B86") }
        "08_MSI_B550_Cevrimdisi_Suruculer" { return ($bb -match "B550 GAMING GEN3|MS-7B86") }
        "09_Tasinabilir_El_Konsollari" { return ($model -match "(?i)Steam Deck|ROG Ally|Legion Go|Claw|AYANEO|GPD|ONEXPLAYER") }
        "11_Apple_BootCamp" { return ($mfr -match "(?i)Apple") }
        "12_Sanal_Makine" { return ($model -match "(?i)VirtualBox|VMware|Virtual Machine|Hyper-V|QEMU") }
        "18_Arm_Windows" { return ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") }
        default { return $true }
    }
}

function Show-AkilliKurulum {
    Clear-Host
    Write-Baslik2 "AKILLI SIRALI KURULUM (bu makine icin, kapsam matrisine gore)"
    $cpu = [string](Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Name)
    $gpu = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    $bb = Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue
    $os = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption
    Write-Host (" Islemci : " + $cpu) -ForegroundColor White
    Write-Host (" GPU     : " + ($gpu -join " / ")) -ForegroundColor White
    Write-Host (" Anakart : " + $bb.Manufacturer + " / " + $bb.Product) -ForegroundColor White
    Write-Host (" Model   : " + $cs.Manufacturer + " / " + $cs.Model) -ForegroundColor White
    Write-Host (" Sistem  : " + $os) -ForegroundColor White
    $kalan = Get-KalanBilinmeyenAygit
    Write-Host (" Eksik   : " + $kalan.Count + " aygit") -ForegroundColor $(if ($kalan.Count -gt 0) { "Yellow" } else { "Green" })
    Write-Host ""

    # --- PLAN: kategorileri kurulum sirasina gore gez, sadece GERCEKTEN gerekli olanlari al
    $sira = @(
        "00_Bu_PC_Yedek", "01_Chipset", "02_LAN_WiFi", "03_Ekran_Karti", "04_Ses_Bluetooth",
        "05_RST_VMD", "23_Oyun_Program_Gereksinimleri", "09_Tasinabilir_El_Konsollari",
        "10_OEM_Laptop_Marka", "11_Apple_BootCamp", "12_Sanal_Makine", "13_CevreBirimi_Oyun",
        "14_Yazici_Tarayici", "16_USB_Thunderbolt_Kart_Okuyucu", "17_Eski_Donanim",
        "18_Arm_Windows", "20_Linux_Firmware", "21_BIOS_UEFI_Firmware", "22_Evrensel_Araclar"
    )
    $plan = @()
    foreach ($kid in $sira) {
        $k = Get-SurucuKategori $kid
        if (-not $k) { continue }
        if (-not (Test-KategoriGerekli $kid)) { continue }
        $kayitlar = Get-SurucuKayitlar $kid
        # once zorunlu, sonra onerilen; istege bagli/ozel olanlar plana girmez
        $secilecek = @($kayitlar | Where-Object { $_.oncelik -in @("zorunlu", "onerilen") })
        if ($kid -eq "10_OEM_Laptop_Marka" -or $kid -eq "16_USB_Thunderbolt_Kart_Okuyucu" -or $kid -eq "17_Eski_Donanim") {
            # bu kategorilerde "hepsini kur" anlamsiz; yalnizca zorunlu olan
            $secilecek = @($kayitlar | Where-Object { $_.oncelik -eq "zorunlu" })
        }
        foreach ($r in $secilecek) { $plan += $r }
    }

    Write-Host (" PLAN: " + $plan.Count + " kayit / " + (($plan | Select-Object -ExpandProperty kategori -Unique).Count) + " kategori") -ForegroundColor Cyan
    foreach ($r in $plan) {
        $tip = switch ($r.yontem) { "direct" { "oto-indir" } "github" { "github" } "yerel" { "arac" } default { "sayfa" } }
        Write-Host ("   " + $r.kategori.Substring(0, 2) + "  " + $r.ad.PadRight(52) + " " + $tip) -ForegroundColor Gray
    }
    Write-Host ""
    Write-Host " Sayfa kayitlari otomatik INDIRILEMEZ: onlar icin tarayici acilir, surumu sen secersin." -ForegroundColor Yellow
    Write-Host " 'Indir+kur' dersen her adimda AYRICA onay istenir; toplu kurulum yok." -ForegroundColor Yellow
    Write-Host ""
    if (-not (Get-Onay "Sirayla kuruluma basla?")) { return }

    # tek geri yukleme noktasi, isin basinda
    try {
        Enable-ComputerRestore -Drive "C:\" -ErrorAction SilentlyContinue
        Checkpoint-Computer -Description ("Surucu_Akilli_" + (Get-Date -Format "yyyyMMdd_HHmm")) -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop
        Write-Host "  [OK] Geri yukleme noktasi alindi." -ForegroundColor Green
    } catch { Write-Host ("  [NOT] Geri yukleme noktasi alinamadi: " + $_.Exception.Message) -ForegroundColor Yellow }

    $yapilan = 0; $atlanan = 0; $basarisiz = 0
    foreach ($r in $plan) {
        Write-Host ""
        Write-Host (" >> " + $r.kategori.Substring(0, 2) + "  " + $r.ad) -ForegroundColor Cyan
        $d = Get-SurucuDurum $r
        Write-Host ("    " + $d.kanit) -ForegroundColor DarkGray

        if ($r.yontem -eq "page") {
            Write-Host "    (sayfa kaydi: otomatik indirme yok)" -ForegroundColor DarkGray
            if (Get-Onay "    Resmi sayfayi ac?") { try { Start-Process $r.url } catch { } }
            $atlanan++
            continue
        }
        if ($r.yontem -eq "yerel") {
            if (Get-Onay "    Bu araci calistir?") {
                try { Invoke-SurucuYerelEylem -Kayit $r; $yapilan++ } catch { Write-Host ("    [HATA] " + $_.Exception.Message) -ForegroundColor Red; $basarisiz++ }
            } else { $atlanan++ }
            continue
        }

        if (-not (Get-Onay "    Indir + kur?")) { $atlanan++; continue }
        if (-not (Save-SurucuDosya -Kayit $r)) { $basarisiz++; continue }
        $hedef = Get-SurucuHedef $r
        if ($hedef -match '(?i)\.(zip|7z|rar)$') {
            $cikar = Join-Path (Split-Path -Parent $hedef) ("_acilan_" + $r.id)
            New-Item -ItemType Directory -Path $cikar -Force | Out-Null
            if (Expand-SurucuArsiv $hedef $cikar) {
                $sonuc = Install-SurucuInf -Dizin $cikar -LogYolu $kurulumLog
                Write-Host ("    " + $sonuc.mesaj) -ForegroundColor $(if ($sonuc.ok) { "Green" } else { "Red" })
                if ($sonuc.ok) { $yapilan++ } else { $basarisiz++ }
            } else { Write-Host "    [RED] Arsiv acilamadi (7za gerekli)." -ForegroundColor Red; $basarisiz++ }
        } elseif ($hedef -match '(?i)\.(exe|msi|msu)$') {
            $sonuc = Install-SurucuSessiz -Dosya $hedef
            Write-Host ("    " + $sonuc.mesaj) -ForegroundColor $(if ($sonuc.ok) { "Green" } else { "Red" })
            if ($sonuc.ok) { $yapilan++ } else { $basarisiz++ }
        } else {
            Write-Host "    Dosya indirildi ama otomatik kurulum turu bilinmiyor; klasorden elle kur." -ForegroundColor Yellow
            $yapilan++
        }
        $dogr = Get-GercekDogrulama $r
        Write-Host ("    GERCEK DURUM: " + $dogr.kanit) -ForegroundColor DarkCyan
    }

    Write-Host ""
    Write-Host (" OZET: yapilan " + $yapilan + " | atlanan " + $atlanan + " | basarisiz " + $basarisiz) -ForegroundColor Cyan
    $kalanSon = Get-KalanBilinmeyenAygit
    Write-Host (" Kalan '!' aygit: " + $kalanSon.Count + "  (0 degilse [E] ekranindan HWID -> Update Catalog)") -ForegroundColor $(if ($kalanSon.Count -gt 0) { "Yellow" } else { "Green" })
    [void](Read-Host "  Enter")
}

# ---------------------------------------------------------------- ANA MENU
while ($true) {
    Clear-Host
    $kategoriler = Get-SurucuKategoriListe
    $kalan = @(Get-KalanBilinmeyenAygit)
    Write-Host ("=" * 78) -ForegroundColor Cyan
    Write-Host "  SURUCU EKOSISTEMI  -  v6.0  (Windows + Linux, 2006-2026)" -ForegroundColor Cyan
    Write-Host ("  " + $script:Katalog.istatistik.kayit + " kayit / " + $script:Katalog.istatistik.kategori + " kategori  |  dogrulama: " + $script:Katalog.dogrulama_tarihi) -ForegroundColor DarkCyan
    Write-Host ("  Eksik aygit: " + $kalan.Count + "  |  USB: " + $surucuDizin) -ForegroundColor $(if ($kalan.Count -gt 0) { "Yellow" } else { "Green" })
    Write-Host ("=" * 78) -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  [A] AKILLI KURULUM (bu makineyi tanir, sirayla kurar)" -ForegroundColor Green
    Write-Host "  [E] Eksik / bilinmeyen aygitlar (HWID, rapor, SDIO)" -ForegroundColor Green
    Write-Host "  [H] Hepsini listele (arama)" -ForegroundColor Green
    Write-Host "  [M] Kapsam matrisi (hangi donanim -> hangi kategori)" -ForegroundColor Green
    Write-Host "  [L] Linux surucu yardimcisi betigi uret (20_Linux_Firmware)" -ForegroundColor Green
    Write-Host "  [C] CEVRIMDISI INDIRICI (USB'yi gercek dosyalarla doldur)" -ForegroundColor Magenta
    Write-Host ""
    Write-Host "  KATEGORILER:" -ForegroundColor Yellow
    $i = 0
    $durumlar = Get-KatalogDurum
    foreach ($k in $kategoriler) {
        $i++
        $d = $durumlar[$k.id]
        $etiket = switch ($d.durum) { "hazir" { "[HAZIR]" } "kismi" { "[KISMI]" } "sayfa" { "[SAYFA]" } "gerekmez" { "[-]    " } default { "[BOS ]" } }
        $renk = switch ($d.durum) { "hazir" { "Green" } "kismi" { "Yellow" } "sayfa" { "Cyan" } "gerekmez" { "DarkGray" } default { "Gray" } }
        $sayfaNot = if ($d.sayfa -gt 0) { "  (+" + $d.sayfa + " sayfa)" } else { "" }
        Write-Host ("   [{0,2}] {1,-44} {2} {3}/{4}{5}" -f $i, $k.ad, $etiket, $d.var, $d.toplam, $sayfaNot) -ForegroundColor $renk
    }
    Write-Host "        [HAZIR]=hepsi var  [KISMI]=bazi dosyalar  [BOS ]=hic yok  [SAYFA]=elle indirilir (uretici sayfasi)  [-]=bu makinede gerekmiyor" -ForegroundColor DarkGray
    Write-Host "        (+N sayfa) = N kayit 'surumunu sen sec' tipinde: [5] resmi sayfa, [7] indirdigin dosyayi hash+imza ile kaydet." -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "   [0] Cikis" -ForegroundColor DarkGray
    $sec = (Read-Host "`n  Secim").Trim()
    if ($sec -eq "0" -or $sec -eq "") { break }
    if ($sec -match '^(?i)m$') { Clear-Host; Write-Baslik2 "KAPSAM MATRISI (30 donanim sinifi)"; Show-KapsamMatrisi; [void](Read-Host "`n  Enter"); continue }
    if ($sec -match '^(?i)l$') {
        Clear-Host
        Write-Baslik2 "LINUX SURUCU YARDIMCISI"
        $yol = Export-LinuxSurucuBetigi
        Write-Host ("  [OK] Uretildi: " + $yol) -ForegroundColor Green
        Write-Host "  Linux'ta:  bash 00_LINUX_SURUCU_YARDIMCISI.sh durum" -ForegroundColor Cyan
        Write-Host "             bash 00_LINUX_SURUCU_YARDIMCISI.sh liste" -ForegroundColor Cyan
        Write-Host "             bash 00_LINUX_SURUCU_YARDIMCISI.sh kur" -ForegroundColor Cyan
        [void](Read-Host "`n  Enter")
        continue
    }
    if ($sec -match '^(?i)c$') {
        Clear-Host
        Write-Baslik2 "CEVRIMDISI INDIRICI"
        $ind = Join-Path $PSScriptRoot "CevrimdisiIndirici.ps1"
        if (Test-Path -LiteralPath $ind) {
            $usbHarf = [System.IO.Path]::GetPathRoot($surucuDizin).TrimEnd(':\')
            Write-Host ("  Hedef USB: " + $usbHarf) -ForegroundColor Cyan
            Write-Host "  [1] Kuru kosu (plan + boyut)" -ForegroundColor White
            Write-Host "  [2] Cekirdek indir (~1.2 GB)" -ForegroundColor White
            Write-Host "  [3] Hepsi indir (~3.7 GB)" -ForegroundColor White
            Write-Host "  [0] Geri" -ForegroundColor DarkGray
            $sc = (Read-Host "  Secim").Trim()
            if ($sc -eq "1") { & $ind -UsbDrive $usbHarf -KuruKosu }
            elseif ($sc -eq "2") { & $ind -UsbDrive $usbHarf -SadeceCekirdek }
            elseif ($sc -eq "3") { & $ind -UsbDrive $usbHarf }
            [void](Read-Host "`n  Enter")
        } else {
            Write-Host ("  [HATA] Bulunamadi: " + $ind) -ForegroundColor Red
            [void](Read-Host "`n  Enter")
        }
        continue
    }
    if ($sec -match '^(?i)a$') { Show-AkilliKurulum; continue }
    if ($sec -match '^(?i)e$') { Show-KalanAygitlar; continue }
    if ($sec -match '^(?i)h$') {
        $q = Read-Host "  Arama kelimesi (bos = hepsi)"
        $bulunan = @(Get-SurucuKayitlar | Where-Object { (-not $q) -or ($_.ad + " " + $_.uretici + " " + $_.ne_ise_yarar) -match [regex]::Escape($q) })
        Write-Host ("  " + $bulunan.Count + " sonuc") -ForegroundColor Cyan
        $j = 0
        foreach ($r in $bulunan) { $j++; Write-Host ("   [{0,3}] {1,-52} {2}" -f $j, $r.ad, $r.kategori) }
        $s2 = (Read-Host "  Numara (bos = geri)").Trim()
        $ix = 0
        if ([int]::TryParse($s2, [ref]$ix) -and $ix -ge 1 -and $ix -le $bulunan.Count) { Show-KayitMenu $bulunan[$ix - 1] }
        continue
    }
    $ix = 0
    if ([int]::TryParse($sec, [ref]$ix) -and $ix -ge 1 -and $ix -le $kategoriler.Count) {
        Show-Kayitlar $kategoriler[$ix - 1].id
    }
}

$ErrorActionPreference = "Continue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# Konum: hem USB kokunde (_Menu altindan ..) hem paket sablonunda calisir
$usbRoot = Split-Path -Parent $PSScriptRoot
if ((Split-Path -Leaf $usbRoot) -ieq "sablon") {
    foreach ($v in (Get-Volume -ErrorAction SilentlyContinue | Where-Object { $_.FileSystemLabel -eq "Ventoy" -and $_.DriveLetter })) {
        $aday = "$($v.DriveLetter):"
        if (Test-Path -LiteralPath (Join-Path $aday "ventoy")) { $usbRoot = $aday; break }
    }
}

$osAd = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption
$isWinPE = (Test-Path "X:\Windows\System32\winpeshl.ini")

function Start-RelBat([string]$RelPath) {
    $p = Join-Path $usbRoot $RelPath
    if (-not (Test-Path -LiteralPath $p)) {
        Write-Host " [HATA] Dosya bulunamadi: $p" -ForegroundColor Red
        [void](Read-Host " Enter ile menuye don")
        return
    }
    Write-Host "`n>>> Aciliyor: $RelPath" -ForegroundColor Cyan
    # Her alt .bat kendi yonetici yukseltmesini (UAC) guvenli sekilde yapar.
    Start-Process -FilePath "cmd.exe" -ArgumentList @("/c", "`"$p`"") -WorkingDirectory (Split-Path -Parent $p) -Wait
}

function Open-Doc([string]$RelPath) {
    $p = Join-Path $usbRoot $RelPath
    if (-not (Test-Path -LiteralPath $p)) {
        $ustKok = Split-Path -Parent $usbRoot
        $altAd = if ($RelPath -eq "BENI_OKU.txt") { "0_ONCE_BUNU_OKU.txt" } else { $RelPath }
        $aday = Join-Path $ustKok $altAd
        if (Test-Path -LiteralPath $aday) { $p = $aday }
    }
    if (Test-Path -LiteralPath $p) { Start-Process notepad.exe -ArgumentList "`"$p`"" }
    else { Write-Host " [HATA] Bulunamadi: $p" -ForegroundColor Red; Start-Sleep -Seconds 2 }
}

while ($true) {
    Clear-Host
    Write-Host "======================================================================" -ForegroundColor Cyan
    Write-Host "  GHOST RESCUE USB — TURKCE ANA MENU (v5.1 Cift Tikla & Komutsuz)" -ForegroundColor Cyan
    Write-Host ("  USB: {0}   |   Sistem: {1}" -f $usbRoot, $osAd) -ForegroundColor DarkCyan
    if ($isWinPE) { Write-Host "  [!] WinPE/KURTAMA ortamindasin: Suruculer > WinPE_Kurtarma_Sihirbazi kullan!" -ForegroundColor Yellow }
    Write-Host "  Kullanim: Sadece istedigin NUMARAYI yaz ve ENTER'a bas." -ForegroundColor Gray
    Write-Host "======================================================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  ######################################################################" -ForegroundColor Green
    Write-Host "  #  [K]  KURULUM MERKEZI  -  ACILAN PENCERE, TIK AT, KUR (onerilir)  #" -ForegroundColor Green
    Write-Host "  ######################################################################" -ForegroundColor Green
    Write-Host ""
    Write-Host "  A) FORMAT ONCESI — Windows henuz acikken once bunlari yap!" -ForegroundColor Yellow
    Write-Host "   [1] Dijital Hayat Yedegi (Wi-Fi sifreleri, BitLocker 48 hane, lisans, BCD...)"
    Write-Host "   [2] Oyun Kayitlarini (Save) Yedekle — Ludusavi [ACIK KAYNAK]"
    Write-Host "   [3] Bu PC'nin Tum Suruculerini USB'ye Yedekle (INF/CAT/SYS paketi)"
    Write-Host "   [4] Cift Boot Hazirlik Sihirbazi (Hizli Baslat kapat, BitLocker askiya al, alan ac)"
    Write-Host ""
    Write-Host "  B) FORMAT SONRASI — Sifirdan Windows kurdum, sirayla ilerle!" -ForegroundColor Green
    Write-Host "   [5] ADIM 1: Suruculer + Cevrimdisi B550 LAN + 7-Zip + VC++ + Geri Yukleme Noktasi"
    Write-Host "   [6] ADIM 2: Istedigin Programlari SEC & TEK TIKLA KUR (62 adim, aciklamali)"
    Write-Host "   [7] ADIM 3: WinUtil + Ince Ayar Merkezi (otomatik yedekli, 1 tikla geri almali)"
    Write-Host "   [8] ADIM 4: Sistem Saglik Kontrolu + Yeni Geri Yukleme Noktasi"
    Write-Host "   [9] Oyun Save'lerini Geri Yukle — Ludusavi [ACIK KAYNAK]"
    Write-Host ""
    Write-Host "  C) KURMADAN USB'DEN CALISTIR & KURTARMA" -ForegroundColor Magenta
    Write-Host "  [10] Tasinabilir Araclar Menusu (18 arac: LocalSend, KeePassXC, PeaZip, FanControl...)"
    Write-Host "  [11] Cift Boot / Acilis Onarimi / Ghost Oyun Uyumluluk Sihirbazi"
    Write-Host "  [12] Siyah Ekran / WinPE Kurtarma Sihirbazi (bekleyen guncelleme geri al, dxgi.dll, bcdboot)"
    Write-Host "  [13] Indirilen Dosyalarin SHA-256 Bütünlük Kontrolu"
    Write-Host ""
    Write-Host "  D) LINUX + TELEFON + REHBERLER" -ForegroundColor Blue
    Write-Host "  [14] Linux Cift-Tikla Araclari Klasorunu Ac (Linux'a gecince buraya gireceksin)"
    Write-Host "  [15] Android Telefona Kurulacak APK Klasoru (LocalSend)"
    Write-Host "  [16] Rehber: Ilk Once Bunu Oku"
    Write-Host "  [17] Rehber: WinUtil & Akla Gelmeyen 20 Senaryo / Sinirlar"
    Write-Host "  [18] MSI B550 Cevrimdisi Suruculeri Indir / Kontrol Et"
    Write-Host ""
    Write-Host ""
    Write-Host "  S) SURUCU EKOSISTEMI - 24 kategori, 254 resmi kayit, kapsam matrisi" -ForegroundColor Magenta
    Write-Host "   [0] Cikis" -ForegroundColor DarkGray
    $sec = (Read-Host "`n Secimin (K, 0-18 veya S)").Trim()
    switch ($sec) {
        "1"  { Start-RelBat "Yedekler\0_FORMAT_ONCESI_TAM_HAZIRLIK_YONETICI.bat" }
        "2"  {
            $lb = Join-Path $usbRoot "Programlar\scripts\Tasinabilir_Araci_Baslat.ps1"
            if (Test-Path -LiteralPath $lb) { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $lb -AracId "ludusavi" }
            else { Start-RelBat "Format_Sonrasi\5_Oyun_Kayitlari_Ludusavi_Yedekle_Geri_Yukle.bat" }
        }
        "3"  {
            # Suruculeri yedekle paket disinda kokte degilse dogrudan pnputil sarmalayicisini ac
            $yd = Join-Path $usbRoot "Suruculer\Suruculeri_Yedekle_YONETICI.bat"
            if (Test-Path -LiteralPath $yd) { Start-RelBat "Suruculer\Suruculeri_Yedekle_YONETICI.bat" }
            else {
                Write-Host " Bu bilgisayarin 3. parti suruculeri USB > Suruculer\00_Bu_PC_Yedek altina kopyalanacak..." -ForegroundColor Cyan
                $dst = Join-Path $usbRoot ("Suruculer\00_Bu_PC_Yedek\Yedek_" + (Get-Date -Format "yyyyMMdd_HHmmss"))
                New-Item -ItemType Directory -Path $dst -Force | Out-Null
                Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList @("-NoProfile", "-Command", "`$ErrorActionPreference='Continue'; & pnputil.exe /export-driver '*' '$dst' | Tee-Object -FilePath '$dst\pnputil_log.txt'; Read-Host 'Bitti. Enter ile kapat'")
                Start-Process explorer.exe -ArgumentList $dst
            }
        }
        "4"  { Start-RelBat "Cift_Boot\Cift_Boot_Sihirbazi_YONETICI.bat" }
        "5"  { Start-RelBat "Format_Sonrasi\1_Surucu_ve_Temel_Kurulum_YONETICI.bat" }
        "6"  { Start-RelBat "Format_Sonrasi\4_Kisisel_55_Program_Tek_Tik_Kurulum_YONETICI.bat" }
        "7"  { Start-RelBat "Format_Sonrasi\6_WinUtil_ve_Ince_Ayar_Merkezi_YONETICI.bat" }
        "8"  { Start-RelBat "Format_Sonrasi\3_Ghost_Saglik_Kontrol_ve_Geri_Yukleme_Noktasi_YONETICI.bat" }
        "9"  { Start-RelBat "Format_Sonrasi\5_Oyun_Kayitlari_Ludusavi_Yedekle_Geri_Yukle.bat" }
        "10" { Start-RelBat "Programlar\Tasinabilir_Araclar_Menu_YONETICI.bat" }
        "11" { Start-RelBat "Cift_Boot\Cift_Boot_Sihirbazi_YONETICI.bat" }
        "12" { Start-RelBat "Suruculer\WinPE_Kurtarma_Sihirbazi_YONETICI.bat" }
        "13" { Start-RelBat "Programlar\Dosya_Hash_Kontrol.bat" }
        "14" { Start-Process explorer.exe -ArgumentList (Join-Path $usbRoot "Linux_Kurulum_Sonrasi") }
        "15" {
            $tel = Join-Path $usbRoot "Programlar\Telefon_Android"
            New-Item -ItemType Directory -Path $tel -Force | Out-Null
            Start-Process explorer.exe -ArgumentList $tel
        }
        "16" { Open-Doc "BENI_OKU.txt" }
        "17" { Open-Doc "OKU_V5_YENI_SENARYOLAR_VE_WINUTIL.txt" }
        "18" { Start-RelBat "Suruculer\5_MSI_B550_Cevrimdisi_Suruculer_Indir_YONETICI.bat" }
        "K"  {
            $km = Join-Path $usbRoot "Suruculer\0_KURULUM_MERKEZI.bat"
            if (Test-Path -LiteralPath $km) { Start-RelBat "Suruculer\0_KURULUM_MERKEZI.bat" }
            else { Write-Host " [HATA] 0_KURULUM_MERKEZI.bat bulunamadi: $km" -ForegroundColor Red; Start-Sleep -Seconds 2 }
        }
        "S"  {
            $merkez = Join-Path $usbRoot "Suruculer\0_SURUCU_MERKEZI.bat"
            if (Test-Path -LiteralPath $merkez) { Start-RelBat "Suruculer\0_SURUCU_MERKEZI.bat" }
            else { Open-Doc "SURUCU_EKOSISTEMI.md" }
        }
        "0"  { exit 0 }
        ""   { exit 0 }
        default { }
    }
}

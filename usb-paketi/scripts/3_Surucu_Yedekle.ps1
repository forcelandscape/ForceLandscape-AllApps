. "$PSScriptRoot\Ortak.ps1"
Write-Baslik "ADIM 3 - Bu Bilgisayarin Suruculerini Yedekle + Modele Ozel Resmi Link"

$kimlik = [Security.Principal.WindowsIdentity]::GetCurrent()
$asama = New-Object Security.Principal.WindowsPrincipal($kimlik)
if (-not $asama.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Bu adim YONETICI yetkisi gerektirir. Dosyaya sag tik -> Yonetici olarak calistir." -ForegroundColor Red
    exit 1
}

$usb = Get-USBDrive
if (-not $usb) { exit 1 }

$hedefKok = Join-Path $usb "Suruculer"
$yedekDizin = Join-Path $hedefKok "00_Bu_PC_Yedek"
New-Item -ItemType Directory -Path $yedekDizin -Force | Out-Null

Write-Host "Donanim bilgileri okunuyor..." -ForegroundColor Cyan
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
$($net | ForEach-Object { "  - $_" } | Out-String)
Resmi Surucu Sayfasi: $resmiUrl
Model Arama Linki   : $aramaUrl

FORMAT SONRASI NE YAPILACAK?
1) Once bu klasordeki 'Suruculeri_Topluca_Yukle.bat' dosyasini YONETICI olarak calistir.
   (00_Bu_PC_Yedek altindaki Wi-Fi, LAN, yonga seti, ses, dokunmatik suruculeri otomatik kurar.)
2) Ekran karti icin en guncel surucuyu 03_Ekran_Karti klasorune NVIDIA/AMD/Intel resmi sitesinden indirip kur.
3) Bir sey eksik kalirsa BU_PC_RESMI_SURUCU_SAYFASI.url kisayoluna cift tikla ve yukaridaki modeli arat.
"@
$raporYolu = Join-Path $hedefKok "Donanim_Bilgisi.txt"
[System.IO.File]::WriteAllText($raporYolu, $rapor, (New-Object System.Text.UTF8Encoding($true)))

Write-Host "Mevcut Windows'taki 3. parti suruculer disa aktariliyor (pnputil)..." -ForegroundColor Cyan
Write-Host "Bu islem surucu sayisina gore 1-5 dakika surebilir." -ForegroundColor DarkGray
$logYolu = Join-Path $hedefKok "Surucu_Yedekleme_Log.txt"
$prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
try { & pnputil.exe /export-driver "*" "$yedekDizin" 2>&1 | Tee-Object -FilePath $logYolu } finally { $ErrorActionPreference = $prevEap }

$sayac = (Get-ChildItem -Path $yedekDizin -Filter "*.inf" -Recurse -ErrorAction SilentlyContinue | Measure-Object).Count
Write-Host ""
if ($sayac -gt 0) {
    Write-Host "[OK] Toplam $sayac surucu paketi yedeklendi: $yedekDizin" -ForegroundColor Green
} else {
    Write-Host "[UYARI] Surucu aktarimi tamamlanamadi veya 3. parti surucu bulunamadi. Log dosyasina bak: $logYolu" -ForegroundColor Yellow
}
Write-Host "[OK] Modele ozel surucu linki olusturuldu: Suruculer\BU_PC_RESMI_SURUCU_SAYFASI.url" -ForegroundColor Green
Write-Host "[OK] Donanim raporu kaydedildi: Suruculer\Donanim_Bilgisi.txt" -ForegroundColor Green

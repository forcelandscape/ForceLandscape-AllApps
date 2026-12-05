. "$PSScriptRoot\Ortak.ps1"
Write-Baslik "ADIM 2 - USB Klasor Yapisi, ventoy.json ve Yonlendirme Linkleri"

$paketKok = Split-Path -Parent $PSScriptRoot
$sablon = Join-Path $paketKok "sablon"

$usb = Get-USBDrive
if (-not $usb) { exit 1 }

Write-Host ""
Write-Host "Bu islem USB'deki hicbir dosyayi SILMEZ; sadece klasorleri ve ayarlari yazar: $usb" -ForegroundColor Cyan

$klasorler = @(
    "ISO",
    "Suruculer\00_Bu_PC_Yedek",
    "Suruculer\01_Chipset",
    "Suruculer\02_LAN_WiFi",
    "Suruculer\03_Ekran_Karti",
    "Suruculer\04_Ses_Bluetooth",
    "Suruculer\05_RST_VMD",
    "Suruculer\06_SDIO_Offline",
    "Suruculer\07_MSI_B550_BIOS",
    "Suruculer\08_MSI_B550_Cevrimdisi_Suruculer",
    "Suruculer\09_Tasinabilir_El_Konsollari",
    "Suruculer\10_OEM_Laptop_Marka",
    "Suruculer\11_Apple_BootCamp",
    "Suruculer\12_Sanal_Makine",
    "Suruculer\13_CevreBirimi_Oyun",
    "Suruculer\14_Yazici_Tarayici",
    "Suruculer\15_Ag_Depolama_NAS",
    "Suruculer\16_USB_Thunderbolt_Kart_Okuyucu",
    "Suruculer\17_Eski_Donanim",
    "Suruculer\18_Arm_Windows",
    "Suruculer\19_Surucu_Araclari",
    "Suruculer\20_Linux_Firmware",
    "Suruculer\21_BIOS_UEFI_Firmware",
    "Suruculer\22_Evrensel_Araclar",
    "Suruculer\23_Oyun_Program_Gereksinimleri",
    "Suruculer\_Loglar",
    "Programlar\7-Zip",
    "Programlar\Kurulumlar",
    "Yedekler",
    "ventoy\themes",
    "_Linkler"
)
foreach ($k in $klasorler) {
    New-Item -ItemType Directory -Path (Join-Path $usb $k) -Force | Out-Null
}

# Tum sablonlari (Ana Menu, Format Oncesi/Sonrasi, Tasinabilir baslaticilar, Cift Boot, Linux, rehberler) silmeden esitle
Sync-UsbTemplates -PaketKok $paketKok -UsbRoot $usb.TrimEnd(":")
Write-Host "  [OK] Tum sablonlar ve 0_BASLA_USB_ANA_MENU_YONETICI.bat USB'ye kopyalandi (mevcut ISO/yedeklere dokunulmadi)." -ForegroundColor Green

# ventoy.json'i KOR kopyalamak yerine sadece VAR OLAN ISO'lar icin autosel=0 / timeout=0 kilidiyle uret
Set-VentoyConfig -PaketKok $paketKok -UsbRoot $usb.TrimEnd(":")
Write-Host "  [OK] ventoy\ventoy.json mevcut ISO'lara gore guvenli uretildi (normal acilis varsayilan, autosel=0)." -ForegroundColor Green

Write-Host ""
Write-Host "HAZIR! Simdi sirayla:" -ForegroundColor Green
Write-Host "  -> Format oncesi bu PC'nin suruculerini yedeklemek icin: 3_Bu_PC_Suruculerini_Yedekle_YONETICI.bat"
Write-Host "  -> ISO'lari ve 7-Zip/SDIO'yu otomatik indirmek icin:      4_ISO_ve_Programlari_Otomatik_Indir.bat"
Write-Host "  -> USB'ye takinca TEK TIKLA her seyi acmak icin:            0_BASLA_USB_ANA_MENU_YONETICI.bat"

Start-Process "explorer.exe" -ArgumentList $usb

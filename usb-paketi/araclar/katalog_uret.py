#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
suruculer.json ureticisi  (surucu-ekosistemi/v1)

Bu betik yalnizca BAKIM icindir; son kullaniciya giden dosya
`sablon/Suruculer/suruculer.json`dur. Katalog elle de duzenlenebilir;
bu betik toplu/tekrarli uretimde tutarliligi saglar.

Calistir:  python3 katalog_uret.py
Dogrula :  python3 katalog_dogrula.py ../sablon/Suruculer/suruculer.json
"""

import json
import os
import re

SURUM = "6.0"
TARIH = "2026-12-05"

# ----------------------------------------------------------------------
# Kategoriler: id = USB alt klasoru adi (mevcut 01..08 numaralari korunur)
# ----------------------------------------------------------------------
KATEGORILER = [
    ("00_Bu_PC_Yedek", "Bu PC'nin Kendi Yedegi",
     "Format atmadan ONCE bu bilgisayardan cikarilmis INF/CAT/SYS paketleri.",
     ["once 3_Bu_PC_Suruculerini_Yedekle_YONETICI.bat calistir",
      "buradaki her sey ayni makineyi geri kurmak icin en guvenli kaynaktir",
      "baska bir PC'ye kurmayi deneME: imzali olsa da donanima ait olmayan INF zararsizdir ama ise yaramaz"]),
    ("01_Chipset", "Yonga Seti (Chipset)",
     "Anakart yonga seti, Management Engine, Serial IO, PSP, termal cerceve.",
     ["chipset suruculeri ekran karti/ag surucusu DEGILDIR; once bunlar kurulur",
      "Intel: INF paketi + ME + Serial IO + DSA sirasi",
      "AMD: yonga seti paketi (B450/B550/A520/X570 ve AM5 B650/X670/A620)"]),
    ("02_LAN_WiFi", "Kablolu/Kablosuz Ag (LAN / Wi-Fi / Bluetooth)",
     "Ethernet, Wi-Fi, Bluetooth, USB modem/4G-5G modulleri.",
     ["cevrimdisi kurulumda EN KRITIK kategori: interneti bu actirir",
      "Realtek/Intel/MediaTek en yaygin uc ureticidir",
      "Broadcom ve bazi Qualcomm kartlar icin surucu OEM'e ozeldir (Windows Update Catalog'a bak)"]),
    ("03_Ekran_Karti", "Ekran Karti (GPU)",
     "NVIDIA GeForce/Quadro, AMD Radeon, Intel Arc/Iris/UHD.",
     ["mumkunse once chipset, sonra GPU",
      "eski kartlarda guncel surucu desteklemiyorsa 'legacy' bolumune bak",
      "DDU/NVCleanstall temiz kurulum araclaridir, surucu degildir"]),
    ("04_Ses_Bluetooth", "Ses ve Bluetooth",
     "Realtek/Intel/VIA ses, HDMI/DP ses, USB ses kartlari, sanal ses aygitlari.",
     ["'High Definition Audio Denetleyicisi' genelde Windows'un kendi surucusudur",
      "Realtek HD Audio icin OEM paketi her zaman daha dogru calisir",
      "Bluetooth: once Wi-Fi/BT kartinin surucusu, sonra ses profili"]),
    ("05_RST_VMD", "Depolama Denetleyicisi (RST / VMD / RAID)",
     "Intel RST/VMD, AMD RAIDXpert2, ASMedia/JMicron/Marvell SATA.",
     ["kurulum ekrani disk gormuyorsa 'Surucu yukle' ile buradaki INF'ler verilir",
      "Intel VMD aciksa Windows kurulumu diski gormez; RST VMD INF gerekir",
      "AMD'de SATA modu AHCI olmali; RAID'den AHCI'ye gecis mavi ekran riski tasir"]),
    ("06_SDIO_Offline", "Snappy Driver Installer Origin (SDIO)",
     "Cevrimdisi/dev surucu eslestirme motoru ve yedekleme araci.",
     ["SDIO uygulamasi tek basina surucu ICERMEZ; paketleri kendi indirir",
      "tum paketler ~77 GB: sadece Network (LAN/Wi-Fi) ile basla",
      "isletim sistemi XP'den 11'e kadar desteklenir"]),
    ("07_MSI_B550_BIOS", "MSI B550 BIOS (bu kasa icin)",
     "MS-7B86 BIOS, M-FLASH kilavuzu, yonga seti notlari.",
     ["SADECE anakart gercekten MS-7B86 ise kullan",
      "once BitLocker kurtarma anahtarini yedekle"]),
    ("08_MSI_B550_Cevrimdisi_Suruculer", "MSI B550 Cevrimdisi Paket",
     "Bu kasa icin onceden indirilmis LAN/Audio/Chipset paketleri.",
     ["internet hic yoksa ilk denenecek yer",
      "indirici betik yalnizca download.msi.com ve drivers.amd.com kullanir"]),
    ("09_Tasinabilir_El_Konsollari", "Tasinabilir El Konsollari",
     "Steam Deck, ROG Ally, Legion Go, MSI Claw, Ayaneo, GPD, OneXPlayer.",
     ["bu cihazlar Windows'ta bazi aygitlari tanimaz; uretici ozel paket sart",
      "Steam Deck'te Wi-Fi/BT/SD okuyucu/ses ayri ayri kurulur",
      "ROG Ally ve Legion Go'da Armoury Crate / Legion Space suruculeri de gerekir"]),
    ("10_OEM_Laptop_Marka", "Marka Laptop / Hazir Sistem",
     "Lenovo, HP, Dell, ASUS, Acer, MSI, Samsung, LG, Monster, Casper, Surface...",
     ["en dogru surucu HER ZAMAN model sayfasindadir",
      "model numarasini bilmiyorsan 6_Donanim_Envanteri.bat ciktisina bak",
      "marka araclari (Vantage, Support Assistant, Command Update) toplu gunceller"]),
    ("11_Apple_BootCamp", "Apple / Boot Camp",
     "Intel Mac'lerde Windows icin Apple Windows Support Software.",
     ["Apple Silicon (M1/M2/M3/M4) Boot Camp DESTEKLEMEZ",
      "dogru paket macOS'ta Boot Camp Assistant > Action > Download Windows Support Software ile iner",
      "buradaki baglantilar yedek/kolaylik icindir"]),
    ("12_Sanal_Makine", "Sanal Makine (VM)",
     "virtio-win, VirtualBox Guest Additions, VMware Tools, Hyper-V.",
     ["virtio suruculeri ISO icinden 'Surucu yukle' ile secilir",
      "VM icinde GPU yoksa oyun/3D uygulamalari yazilimsal calisir"]),
    ("13_CevreBirimi_Oyun", "Cevre Birimi ve Oyun Kolu",
     "Kol, direksiyon, HOTAS, tablet, klavye/mouse, RGB, fan kontrolu.",
     ["ViGEmBus sanal kol veriyoludur; DS4Windows/x360ce onsuz calismaz",
      "HidHide ile fiziksel kol gizlenir (cift girdi sorunu cozumu)",
      "RGB/fan araclari surucu degil uygulamadir; Kernel surucusu kuranlar var"]),
    ("14_Yazici_Tarayici", "Yazici / Tarayici",
     "Ev ve ofis yazicilari, barkod/etiket, fis yazicilari, 3D yazicilar.",
     ["Windows yazici sinif surucusu cogu zaman yeterlidir",
      "ag yazicisinda once IP sabitle, sonra surucu kur",
      "etiket/fis yazicilarinda uretici araci (Zebra Setup Utilities vb.) gerekir"]),
    ("15_Ag_Depolama_NAS", "Ag, Depolama, NAS, RAID Karti",
     "10G/25G NIC, HBA/RAID kartlari, NVMe/SSD araclari, NAS.",
     ["kurumsal NIC/HBA suruculeri Windows Server icin de ayni pakettedir",
      "NAS'in kendisi Windows surucusu istemez; istemci tarafi SMB'dir"]),
    ("16_USB_Thunderbolt_Kart_Okuyucu", "USB / Thunderbolt / Kart Okuyucu",
     "USB denetleyicileri, Thunderbolt/USB4, DisplayLink dock, SD/microSD.",
     ["DisplayLink dock'ta goruntu ancak DisplayLink surucusu ile gelir",
      "Thunderbolt icin BIOS'ta Security Level ve surucu birlikte gerekir"]),
    ("17_Eski_Donanim", "Eski Donanim (Windows 7/8/XP cagi)",
     "2015 oncesi GPU, ses, ag ve yonga setleri.",
     ["uretici destegi bitmis olabilir; en son resmi surum en iyisidir",
      "Windows 10/11'de uyumluluk modu ve imza zorlamasi sorun cikarabilir",
      "Snappy (06) bu donanim icin en genis kapsamdir"]),
    ("18_Arm_Windows", "ARM Windows (Snapdragon X, Surface ARM)",
     "Qualcomm Snapdragon X/X2, Adreno, ARM64 laptoplar.",
     ["x64 suruculer ARM'de CALISMAZ; mutlaka ARM64 paket gerekir",
      "surucu kaynagi OEM'dir (Lenovo/HP/Dell/Samsung/Surface)",
      "Windows 11 ARM ISO Microsoft'un kendi sayfasindan iner"]),
    ("19_Surucu_Araclari", "Surucu Araclari (teshis / temizlik)",
     "pnputil, DISM, DSE, WDK, USB Tree Viewer, Update Catalog.",
     ["'bilinmeyen aygit' icin Donanim Kimligi (HWID) al ve Catalog'da ara",
      "surucu kaldirmadan once DSE ile depoyu incele"]),
    ("20_Linux_Firmware", "Linux Firmware / Suruculer",
     "linux-firmware, fwupd/LVFS, NVIDIA/AMD, yazici, kol, tablet.",
     ["Linux'ta firmware genelde paket yoneticisinden gelir (linux-firmware)",
      "Secure Boot acikken NVIDIA icin MOK kaydi sart",
      "Linux'ta Valorant/LoL calismaz (Vanguard) - bu bir surucu sorunu degildir"]),
    ("21_BIOS_UEFI_Firmware", "BIOS / UEFI / Mikrokod",
     "Anakart BIOS'lari, Intel/AMD mikrokod, Secure Boot anahtarlari, TPM.",
     ["BIOS guncellemesi sirasinda elektrik kesilirse anakart brick olabilir",
      "once mevcut BIOS surumunu ve anakart modelini dogrula",
      "BitLocker aciksa once askiya al"]),
    ("22_Evrensel_Araclar", "Evrensel / Otomatik Surucu Araclari",
     "Uretici asistanlari, Windows Update Catalog, SDIO, DSE.",
     ["tek tikla 'hepsini guncelle' araclari bazen yanlis surucu kurar",
      "buradakiler resmi uretici araclaridir; yine de geri yukleme noktasi al"]),
    ("23_Oyun_Program_Gereksinimleri", "Oyun ve Program Gereksinimleri (Runtime)",
     "Surucu degil ama oyunlarin/programlarin olmazsa olmazi: DirectX, VC++, .NET, Vulkan, OpenAL, PhysX, Java, WebView2, XNA, Media Feature Pack.",
     ["format sonrasi 'oyun acilmiyor / dll eksik' hatalarinin %90'i buradandir",
      "hepsi Microsoft/vendor imzali resmi paketlerdir; hepsi kumulatif (yenisi eskisini kapsar)",
      "once VC++ 2015-2022 x64+x86, sonra DirectX June 2010, sonra .NET 8/9"]),
]

# ----------------------------------------------------------------------
# Yardimci: katalog kaydi
# ----------------------------------------------------------------------
KAYITLAR = []

VALID_KAT = {k[0] for k in KATEGORILER}


KV = {}  # 'not' rezerve kelime oldugu icin SozlukKw argumani


def S(kid, kategori, ad, uretici, ne_ise_yarar, url, yontem="page", EK=None, **kw):
    """Katalog kaydi ekle. yontem: page | direct | github | magnet | yerel"""
    assert kategori in VALID_KAT, f"bilinmeyen kategori: {kategori} ({kid})"
    if EK:
        kw.update(EK)
    r = {
        "id": kid,
        "kategori": kategori,
        "ad": ad,
        "uretici": uretici,
        "ne_ise_yarar": ne_ise_yarar,
        "url": url,
        "yontem": yontem,
        "aynalar": kw.get("aynalar", []),
        "windows": kw.get("windows", ["10", "11"]),
        "mimari": kw.get("mimari", ["x64"]),
        "lisans": kw.get("lisans", "UCRETSIZ"),
        "oncelik": kw.get("oncelik", "istege_bagli"),
        "dogrulama": kw.get("dogrulama", "resmi-hub"),
        "not": kw.get("not", ""),
    }
    if kw.get("sha256"):
        r["sha256"] = kw["sha256"].lower()
    if kw.get("authenticode"):
        r["authenticode"] = kw["authenticode"]
    if kw.get("github_repo"):
        r["github_repo"] = kw["github_repo"]
    if kw.get("github_asset"):
        r["github_asset"] = kw["github_asset"]
    if kw.get("dosya"):
        r["dosya"] = kw["dosya"]
    if kw.get("sessiz"):
        r["sessiz"] = kw["sessiz"]
    if kw.get("boyut_mb"):
        r["boyut_mb"] = kw["boyut_mb"]
    if kw.get("etiket"):
        r["etiket"] = kw["etiket"]
    if kw.get("uyari"):
        r["uyari"] = kw["uyari"]
    if kw.get("kesif"):
        r["kesif"] = kw["kesif"]
    if kw.get("kur_kosulu"):
        r["kur_kosulu"] = kw["kur_kosulu"]
    if kw.get("surum"):
        r["surum"] = kw["surum"]
    KAYITLAR.append(r)

# ======================================================================
# 00  BU PC YEDEGI  (kayit yok; pnputil cikti dosyalari buraya duser)
# ======================================================================

# ======================================================================
# 01  CHIPSET
# ======================================================================
S("amd_chipset", "01_Chipset",
  "AMD Yonga Seti Suruculeri (AM4: A320/B350/X370/B450/X470/A520/B550/X570)",
  "AMD",
  "Ryzen guc plani (CPPC2), PCIe/USB/SMBus denetleyicileri, RAIDXpert2. B550/X570/B450 icin standart paket.",
  "https://www.amd.com/en/support/downloads/drivers.html/chipsets/am4/b550.html",
  oncelik="zorunlu", dogrulama="resmi-hub",
  EK={"not": "Sayfa sectore gore yonlendirir; yonga setini secip Windows 10/11 secilir. Surum ornegi 8.11.26.148 (2026-12-03)."})

S("amd_chipset_am5", "01_Chipset",
  "AMD Yonga Seti Suruculeri (AM5: A620/B650/X670)", "AMD",
  "AM5 platformlari icin yonga seti + Ryzen guc plani + RAIDXpert2.",
  "https://www.amd.com/en/support/downloads/drivers.html/chipsets/am5/b650.html",
  EK={"not": "AM5 'sTR5/TRX50/WRX80' is istasyonu yonga setleri de ayni sayfadan secilir."})

S("amd_chipset_trx", "01_Chipset",
  "AMD Yonga Seti Suruculeri (Is Istasyonu: TRX40/TRX50/WRX80/WRX90)", "AMD",
  "Threadripper yonga setleri ve Ryzen guc planlari.",
  "https://www.amd.com/en/support/downloads/drivers.html/chipsets/socket-strx4/trx40.html")

S("intel_chipset_inf", "01_Chipset",
  "Intel Chipset Device Software (INF Update Utility)", "Intel",
  "Intel yonga seti bilesenlerini Aygit Yoneticisi'nde dogru tanitir (surucu degil, INF/ad bilgisi).",
  "https://www.intel.com/content/www/us/en/download/19347/chipset-inf-utility.html",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Surum 10.1.20658.8883 (2026-01). AGP/USB surucusu DEGILDIR; bu tur sorunlari cozmez."})

S("intel_me", "01_Chipset",
  "Intel Management Engine (ME) Suruculeri", "Intel",
  "MEI/CSME aygitlari, TPM/uzaktan yonetim altyapisi. 7.-15. nesil ve Core Ultra.",
  "https://www.intel.com/content/www/us/en/download/682431/intel-management-engine-drivers-for-windows-10-and-windows-11.html",
  dogrulama="resmi-sayfa",
  EK={"not": "Genel (generic) paket 1.2 GB. OEM'ler genelde kendi paketini onerir; once onlara bak."})

S("intel_serialio", "01_Chipset",
  "Intel Serial IO (GPIO / I2C / UART)", "Intel",
  "Dokunmatik panel, sensor ve guc yonetimi icin GPIO/I2C denetleyicileri. NUC ve bazi laptoplar.",
  "https://www.intel.com/content/www/us/en/download/19653/intel-serial-io-driver-for-windows-10-windows-11-for-intel-nuc-9-extreme-laptop-kits.html",
  dogrulama="resmi-sayfa",
  EK={"not": "Laptop/tabletlerde dokunmatik calismiyorsa bu surucu eksik olabilir. OEM paketi daha gunceldir."})

S("intel_dsa", "01_Chipset",
  "Intel Driver & Support Assistant (DSA)", "Intel",
  "Intel donanimini tarar, resmi surucu guncellemelerini kendisi indirir. Bu kasa/PC icin en hizli dogru surucu yolu.",
  "https://www.intel.com/content/www/us/en/support/detect.html",
  oncelik="onerilen", lisans="UCRETSIZ",
  EK={"not": "Tarayici eklentisi ister; kurulumdan sonra tarayicidan 'Check for updates' calistir."})

S("intel_dsa_ara", "01_Chipset",
  "Intel Download Center (manuel arama)", "Intel",
  "DSA calismazsa Intel surucu merkezinden urun/ID ile manuel arama.",
  "https://www.intel.com/content/www/us/en/download-center/home.html")

# ======================================================================
# 02  LAN / Wi-Fi / Bluetooth
# ======================================================================
S("realtek_lan", "02_LAN_WiFi",
  "Realtek PCIe FE/GbE/2.5G/5G/10G Ethernet Suruculeri", "Realtek",
  "RTL8111/8125/8168 ailesi. Anakartlarin buyuk cogunlugunda kullanilan kablolu ag yongasi.",
  "https://www.realtek.com/Download/List?cate_id=584",
  oncelik="zorunlu", dogrulama="resmi-hub",
  EK={"not": "Windows 11 24H2'de bazi RTL8125 surumleri Windows Update tarafindan daha iyi eslesir (19_ araclar)."})

S("realtek_lan_usb", "02_LAN_WiFi",
  "Realtek USB Ethernet Suruculeri", "Realtek",
  "USB-LAN dongle'lari (RTL8152/8153/8156). Telefon USB tethering'i bunlardan bagimsiz calisir.",
  "https://www.realtek.com/Download/List?cate_id=585")

S("realtek_wlan", "02_LAN_WiFi",
  "Realtek PCIe/USB WLAN (Wi-Fi) Suruculeri", "Realtek",
  "RTL8821CE/8822BE/8852AE/8852BE gibi Wi-Fi yongalari.",
  "https://www.realtek.com/Download/List?cate_id=669",
  EK={"not": "RTL8852/8852BE icin Windows 11 surumu, RTL8821CE icin 2023 surumu son resmi surumdur."})

S("realtek_bt", "02_LAN_WiFi",
  "Realtek Bluetooth Suruculeri (Wi-Fi combo)", "Realtek",
  "Wi-Fi + BT birlesik kartlarda BT tarafi. Wi-Fi surucusuyle ayni surum numarasinda olmali.",
  "https://www.realtek.com/Download/List?cate_id=676")

S("intel_wifi", "02_LAN_WiFi",
  "Intel Wireless Wi-Fi Suruculeri (AX/BE/9000 serisi)", "Intel",
  "Intel Wi-Fi 7/6E/6 ve 9000 serisi adaptorler. Paket 24.80.0 (2026-10-20).",
  "https://www.intel.com/content/www/us/en/download/19351/intel-wireless-wi-fi-drivers-for-windows-10-and-windows-11.html",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Dosya: WiFi-24.80.0-Driver64-Win10-Win11.exe. 9000 serisi icin ayri 'Intel Wireless 9000' paketi de vardir."})

S("intel_bt", "02_LAN_WiFi",
  "Intel Wireless Bluetooth Suruculeri", "Intel",
  "Intel Wi-Fi kartinin Bluetooth tarafi. Paket 24.80.0 (2026-10-20).",
  "https://www.intel.com/content/www/us/en/download/18649/intel-wireless-bluetooth-drivers-for-windows-10-and-windows-11.html",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Dosya: BT-24.80.0-64UWD-Win10-Win11.exe. Sessiz kurulum: /quiet"})

S("intel_lan", "02_LAN_WiFi",
  "Intel Ethernet Complete Driver Pack (PROSet)", "Intel",
  "I210/I219/I225/I226 ve kurumsal Intel NIC'ler. 1.4 GB (v31.3, 2026-10).",
  "https://www.intel.com/content/www/us/en/download/15084/intel-ethernet-adapter-complete-driver-pack.html",
  dogrulama="resmi-sayfa",
  EK={"not": "I225/I226 icin Windows 11 23H2+ kendi surucusunu getirir; eski build'lerde bu paket gerekir."})

S("intel_lan_i225", "02_LAN_WiFi",
  "Intel I225/I226 (2.5GbE) surucu sayfasi", "Intel",
  "2.5GbE yongalarda 'ag kablosu takili degil' / kopma sorunlari icin resmi surum.",
  "https://www.intel.com/content/www/us/en/products/sku/210406/intel-ethernet-controller-i226v/downloads.html")

S("killer_lan", "02_LAN_WiFi",
  "Killer (Intel) E3000/E3100 ag suruculeri", "Intel / Rivet",
  "Eski Killer NIC'ler ve Wi-Fi kartlari. Intel'in kendi sitesinde 'Killer' basligiyla bulunur.",
  "https://www.intel.com/content/www/us/en/download-center/home.html",
  EK={"not": "Eski Rivet 'Killer Control Center' yazilimi kaldirildi; sadece surucu kur."})

S("mediatek_wifi", "02_LAN_WiFi",
  "MediaTek Wi-Fi 6/7 (MT7921/MT7922/MT7925) suruculeri", "MediaTek",
  "AMD laptoplarinda ve bazi anakartlarda yaygin MediaTek Wi-Fi kartlari.",
  "https://www.mediatek.com/products/broadband-wifi/mediatek-wi-fi-7",
  EK={"not": "Surucu dogrudan indirilemez; OEM sayfasi veya Windows Update Catalog kullanilir (19_ araclar)."})

S("qualcomm_wifi", "02_LAN_WiFi",
  "Qualcomm Wi-Fi (Atheros/QCA) suruculeri", "Qualcomm",
  "QCA6174/QCA9377/QCNFA765 gibi kartlar. Genelde OEM surucusu gerekir.",
  "https://www.qualcomm.com/products/technology/wi-fi",
  EK={"not": "Surucu kaynagi OEM'dir; Catalog'da VEN_168C ile arayin."})

S("broadcom_wifi", "02_LAN_WiFi",
  "Broadcom Wi-Fi suruculeri", "Broadcom",
  "Eski laptop Wi-Fi kartlari (BCM43xx). Windows 10/11 icin resmi surum yoktur.",
  "https://www.broadcom.com/products/wireless-connectivity",
  kategori_uyari="Surucu destegi OEM'de; Apple Mac'lerde Boot Camp paketi (11) gerekir.")

S("usb_tethering", "02_LAN_WiFi",
  "Android USB Tethering (internet paylasimi)", "Google / OEM",
  "Surucu YOK: Android telefonu USB ile baglayip 'USB ile internet paylasimi' acildiginda Windows RNDIS ile internete girer.",
  "https://support.google.com/android/answer/9059108",
  lisans="YERLESIK", oncelik="acil-plan")

S("iphone_tethering", "02_LAN_WiFi",
  "iPhone USB Tethering (Apple Mobile Device)", "Apple",
  "iPhone ile internet paylasimi icin iTunes/Apple Devices paketindeki USB surucusu gerekir.",
  "https://support.apple.com/en-us/106372",
  EK={"not": "Windows 11 24H2'de Apple Devices uygulamasi Microsoft Store'dan kurulur."})

S("huawei_modem", "02_LAN_WiFi",
  "Huawei 4G/5G USB modem + HiLink suruculeri", "Huawei",
  "E3372/E8372 gibi USB modemler. HiLink modunda surucu gerekmez, stick modunda gerekir.",
  "https://consumer.huawei.com/en/support/")

S("zyxel_modem", "02_LAN_WiFi",
  "Zyxel 4G/5G modem ve router destek", "Zyxel",
  "LTE/5G modemler, router'lar ve USB adaptorler.",
  "https://www.zyxel.com/global/en/support/download")

S("tplink_usb_lan", "02_LAN_WiFi",
  "TP-Link USB Wi-Fi/LAN adaptor suruculeri", "TP-Link",
  "Archer/TL-WN/TL-WU serisi adaptorler; surucu TP-Link indirme merkezinde model bazli.",
  "https://www.tp-link.com/tr/support/download/")

S("dlink_usb", "02_LAN_WiFi",
  "D-Link USB Wi-Fi/LAN adaptor suruculeri", "D-Link",
  "DWA serisi adaptorler.",
  "https://support.dlink.com/")

S("asus_usb_lan", "02_LAN_WiFi",
  "ASUS USB Wi-Fi/LAN adaptor suruculeri", "ASUS",
  "USB-AC/USB-AX serisi adaptorler ve ASUS anakart Wi-Fi paketleri.",
  "https://www.asus.com/tr/support/download-center/")

S("netgear_usb", "02_LAN_WiFi",
  "NETGEAR USB Wi-Fi adaptor suruculeri", "NETGEAR",
  "A/AC/AX serisi adaptorler (A6210, A7000, AXE3000 vb.).",
  "https://www.netgear.com/support/")

# ======================================================================
# 03  EKRAN KARTI
# ======================================================================
S("nvidia_app", "03_Ekran_Karti",
  "NVIDIA App (surucu + guncelleme merkezi)", "NVIDIA",
  "GeForce Game Ready / Studio suruculerini indirir ve kurar. 551.52+ surucu ve GTX 800/900/10/16, RTX 20/30/40/50 kartlari destekler.",
  "https://www.nvidia.com/en-us/software/nvidia-app/",
  oncelik="onerilen", dogrulama="resmi-hub")

S("nvidia_driver", "03_Ekran_Karti",
  "NVIDIA GeForce Surucu Indirme (manuel)", "NVIDIA",
  "NVIDIA App istemezsen kart/seri ve isletim sistemi secip surucuyu indir.",
  "https://www.nvidia.com/en-us/drivers/",
  oncelik="zorunlu", dogrulama="resmi-hub",
  EK={"not": "En guncel ornek: GeForce 621.47 WHQL (2026-12)."})

S("nvidia_laptop", "03_Ekran_Karti",
  "NVIDIA Dizustu (Notebook) Suruculeri", "NVIDIA",
  "Optimus/Max-Q laptoplar icin notebook surucu secimi.",
  "https://www.nvidia.com/en-us/geforce/drivers/")

S("nvidia_quadro", "03_Ekran_Karti",
  "NVIDIA RTX / Quadro (Is Istasyonu) Suruculeri", "NVIDIA",
  "Quadro/RTX A serisi ve NVIDIA RTX profesyonel kartlar.",
  "https://www.nvidia.com/en-us/drivers/")

S("nvidia_legacy", "03_Ekran_Karti",
  "NVIDIA Eski Kart Suruculeri (Fermi/Kepler/700 serisi)", "NVIDIA",
  "GTX 600/700, GT 630 ve daha eskiler icin son desteklenen surucu arsivi.",
  "https://www.nvidia.com/en-us/drivers/",
  windows=["7", "8", "8.1", "10", "11"],
  EK={"not": "Guncel surucu bu kartlari desteklemez; 'Beta and Older Drivers' bolumunu kullan."})

S("nvidia_clean", "03_Ekran_Karti",
  "NVCleanstall (NVIDIA temiz kurulum paketleyici)", "TechPowerUp",
  "Gereksiz bilesenleri (telemetri, 3D Vision, USB-C) cikarilmis NVIDIA paketi uretir; cevrimdisi de calisir.",
  "https://www.techpowerup.com/download/techpowerup-nvcleanstall/",
  oncelik="onerilen", dogrulama="resmi-sayfa",
  EK={"not": "Surucu degildir; NVIDIA paketini ozellestirir. v1.19.0 (2025-04)."})

S("amd_radeon", "03_Ekran_Karti",
  "AMD Radeon (Adrenalin) Suruculeri", "AMD",
  "RX 5000/6000/7000/9000 serisi, Radeon VII ve Ryzen APU'lari (Vega/RDNA iGPU).",
  "https://www.amd.com/en/support/download/drivers.html",
  oncelik="zorunlu", dogrulama="resmi-hub",
  EK={"not": "En guncel ornek: Adrenalin 26.11.2 WHQL (2026-12)."})

S("amd_radeon_legacy", "03_Ekran_Karti",
  "AMD Radeon Eski Kart Suruculeri (HD 5000-7000, R7/R9)", "AMD",
  "Guncel Adrenalin'in desteklemedigi eski kartlar icin 'Previous Versions' bolumu.",
  "https://www.amd.com/en/support/download/drivers.html",
  windows=["7", "8.1", "10"],
  EK={"not": "Windows 10 icin son surum 22.6.1'dir; Windows 11'de resmi destek yoktur (mod riskli)."})

S("amd_apu", "03_Ekran_Karti",
  "AMD Ryzen APU (Vega/RDNA) suruculeri", "AMD",
  "5600G/5700G/8600G gibi APU'larda gomulu grafik birimi; genelde ayni Adrenalin paketi.",
  "https://www.amd.com/en/support/download/drivers.html",
  EK={"not": "OEM laptop APU'larinda uretici paketi daha dogru calisir."})

S("amd_pro", "03_Ekran_Karti",
  "AMD Radeon PRO (FirePro/W6000) Suruculeri", "AMD",
  "Profesyonel Radeon PRO kartlar icin WHQL Edition.",
  "https://www.amd.com/en/support/download/drivers.html")

S("intel_arc", "03_Ekran_Karti",
  "Intel Arc / Iris Xe / Core Ultra Grafik Suruculeri", "Intel",
  "Arc A/B serisi, Iris Xe, Core Ultra (Meteor/Lunar/Arrow/Panther Lake) iGPU. Surum 32.0.101.9175 WHQL (2026-11-04).",
  "https://www.intel.com/content/www/us/en/download/785597/intel-arc-graphics-windows.html",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Genel (generic) surucu OEM surumunun uzerine yazar; OEM'e ozel ayarlar kaybolabilir."})

S("intel_gfx_legacy", "03_Ekran_Karti",
  "Intel 6.-10. Nesil Islemci Grafik Suruculeri", "Intel",
  "HD/UHD 500-630, Iris Plus, eski nesil iGPU'lar. Intel 7-10. nesil icin son surumler arsivde.",
  "https://www.intel.com/content/www/us/en/download/776137/intel-7th-10th-gen-processor-graphics-windows.html",
  windows=["10", "11"],
  EK={"not": "2026'da Intel 7-10. nesil icin eski surumleri indirme merkezinden kaldirdi; DSA veya OEM sart."})

S("intel_dch", "03_Ekran_Karti",
  "Intel Grafik - DCH / eski surucu arsivi", "Intel",
  "Eski (7-10. nesil) suruculer icin arsiv/alternatif sayfa.",
  "https://www.intel.com/content/www/us/en/download-center/home.html",
  windows=["10"])

S("ddu", "03_Ekran_Karti",
  "Display Driver Uninstaller (DDU)", "Wagnardsoft",
  "GPU surucusunu kalintisiz kaldirir; siyah ekran/tekrarlayan cokme sonrasi temiz kurulum icin.",
  "https://www.wagnardsoft.com/display-driver-uninstaller-DDU-",
  oncelik="onerilen", dogrulama="resmi-sayfa",
  uyari="Guvenli modda calistirin; VPN/antivirus kapatip indirin (site bazen 502 doner).")

# ======================================================================
# 04  SES / BLUETOOTH
# ======================================================================
S("realtek_audio", "04_Ses_Bluetooth",
  "Realtek High Definition Audio (HD Audio) suruculeri", "Realtek",
  "ALC892/ALC1200/ALC1220/ALC4080 kodlayicilar. Anakart/laptop on-arka jak ve mikrofon.",
  "https://www.realtek.com/Download/List?cate_id=593",
  oncelik="zorunlu", dogrulama="resmi-hub",
  EK={"not": "Yeni kartlarda 'Realtek Audio Universal Service' (Store) bilesenleri ayri kurulur."})

S("realtek_usb_audio", "04_Ses_Bluetooth",
  "Realtek USB Audio suruculeri", "Realtek",
  "USB ses kartlari ve USB kulaklik dock'lari.",
  "https://www.realtek.com/Download/List?cate_id=593")

S("intel_audio", "04_Ses_Bluetooth",
  "Intel Display Audio (HDMI/DP ses)", "Intel",
  "Intel ekran karti uzerinden HDMI/DisplayPort ses cikisi.",
  "https://www.intel.com/content/www/us/en/download-center/home.html",
  EK={"not": "Genellikle ekran karti surucusuyle birlikte gelir."})

S("nvidia_audio", "04_Ses_Bluetooth",
  "NVIDIA HDMI Audio", "NVIDIA",
  "GeForce kartlarindan HDMI/DP ses cikisi (surucu paketiyle gelir).",
  "https://www.nvidia.com/en-us/drivers/")

S("amd_audio", "04_Ses_Bluetooth",
  "AMD HDMI Audio (Radeon)", "AMD",
  "Radeon kartlarindan HDMI/DP ses cikisi (Adrenalin paketiyle gelir).",
  "https://www.amd.com/en/support/download/drivers.html")

S("via_audio", "04_Ses_Bluetooth",
  "VIA HD Audio (VT1705/VT1828)", "VIA",
  "Eski/ucuz anakartlarda VIA ses kodlayicisi.",
  "https://www.via.com.tw/en/support/",
  windows=["7", "8.1", "10"])

S("cmedia_audio", "04_Ses_Bluetooth",
  "C-Media USB Audio (CM108/CM6533)", "C-Media",
  "Ucuz USB ses kartlari, kulaklik/mikrofon dongle'lari.",
  "https://www.cmedia.com.tw/support/download-center",
  EK={"not": "Cogu zaman Windows'un 'USB Audio Class' surucusu ile surucusuz calisir."})

S("asmedia_audio", "04_Ses_Bluetooth",
  "ASMedia USB audio denetleyicileri", "ASMedia",
  "Bazi harici ses kartlari ve dock'lar.",
  "https://www.asmedia.com.tw/support")

S("voicemeeter", "04_Ses_Bluetooth",
  "VB-Audio Virtual Cable / Voicemeeter", "VB-Audio",
  "Sanal ses kablosu; OBS, Discord, oyun sesini ayirma/karistirma.",
  "https://vb-audio.com/Cable/",
  lisans="UCRETSIZ (bagis)")

S("equalizer_apo", "04_Ses_Bluetooth",
  "Equalizer APO + Peace", "SourceForge",
  "Sistem geneli ses esitleyici (surucu seviyesinde APO).",
  "https://sourceforge.net/projects/equalizerapo/",
  lisans="ACIK KAYNAK")

S("nahimic", "04_Ses_Bluetooth",
  "Nahimic / Sonic Studio (MSI/ASUS ses efektleri)", "A-Volute / ASUS",
  "Laptop/anakart ses efektleri; Realtek surucusunun uzerine kurulur.",
  "https://www.msi.com/support/download")

# ======================================================================
# 05  DEPOLAMA  RST / VMD / RAID
# ======================================================================
S("intel_rst", "05_RST_VMD",
  "Intel Rapid Storage Technology (RST) + VMD", "Intel",
  "RAID 0/1/5/10 ve 12.-15. nesil VMD. Kurulum ekrani NVMe gormuyorsa SetupRST.exe -extractdrivers ile INF'ler cikarilir.",
  "https://www.intel.com/content/www/us/en/download/849936/intel-rapid-storage-technology-driver-installation-software-with-intel-optane-memory-12th-to-15th-gen-platforms.html",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Surum 20.2.6.1025.3 (2026-01). Windows 11 25H2 destekli."})

S("intel_rst_legacy", "05_RST_VMD",
  "Intel RST (11.-15. nesil / eski platformlar)", "Intel",
  "VMD oncesi platformlarda RST/IRST eski surumleri.",
  "https://www.intel.com/content/www/us/en/download-center/home.html",
  windows=["10", "11"])

S("amd_raid", "05_RST_VMD",
  "AMD RAIDXpert2 / RAID suruculeri", "AMD",
  "AM4/AM5 RAID kurulumlari; BIOS RAID modunda Windows diski gormuyorsa gerekir.",
  "https://www.amd.com/en/support/downloads/drivers.html/chipsets/am4/b550.html",
  EK={"not": "AHCI modunda RAID surucusu GEREKMEZ. RAID -> AHCI gecisi mavi ekran riski tasir (once safeboot minimal)."})

S("amd_storemi", "05_RST_VMD",
  "AMD StoreMI", "AMD",
  "SSD+HDD birlestirme/hizlandirma (Ryzen platformlari).",
  "https://www.amd.com/en/support/download/drivers.html")

S("asmedia_sata", "05_RST_VMD",
  "ASMedia SATA (ASM1061/1062/1064) suruculeri", "ASMedia",
  "Ek SATA denetleyicileri; Windows 10/11'de genelde yerlesik AHCI surucusu yeter.",
  "https://www.asmedia.com.tw/support")

S("jmicron_sata", "05_RST_VMD",
  "JMicron SATA (JMB36x) suruculeri", "JMicron",
  "Eski ek SATA kartlari (JMB363/361).",
  "https://www.jmicron.com/download.html",
  windows=["7", "8.1", "10"])

S("marvell_sata", "05_RST_VMD",
  "Marvell SATA (88SE91xx/92xx) suruculeri", "Marvell",
  "Eski Marvell SATA/RAID denetleyicileri.",
  "https://www.marvell.com/support/downloads.html",
  windows=["7", "8.1", "10"])

S("nvme_generic", "05_RST_VMD",
  "NVMe - Windows yerlesik (stornvme) surucusu", "Microsoft",
  "NVMe SSD'lerin cogu Windows 10/11'in kendi surucusuyle calisir; ek surucu GEREKMEZ.",
  "https://learn.microsoft.com/en-us/windows-hardware/drivers/storage/nvme-drivers",
  lisans="YERLESIK")

S("samsung_nvme", "05_RST_VMD",
  "Samsung NVMe surucusu + Magician", "Samsung",
  "Samsung 960/970/980/990 serisi NVMe; saglik ve firmware guncelleme.",
  "https://semiconductor.samsung.com/consumer-storage/support/tools/",
  oncelik="istege_bagli")

S("crucial_ssd", "05_RST_VMD",
  "Crucial Storage Executive", "Micron/Crucial",
  "Crucial SSD firmware/saglik yonetimi.",
  "https://www.crucial.com/support/storage-executive")

S("wd_ssd", "05_RST_VMD",
  "Western Digital Dashboard", "Western Digital",
  "WD/SanDisk SSD firmware ve saglik.",
  "https://support.wdc.com/downloads.aspx")

S("seagate_ssd", "05_RST_VMD",
  "Seagate SeaTools", "Seagate",
  "Seagate disk/SSD testi ve firmware.",
  "https://www.seagate.com/support/downloads/seatools/")

S("kingston_ssd", "05_RST_VMD",
  "Kingston SSD Manager", "Kingston",
  "Kingston SSD saglik/firmware.",
  "https://www.kingston.com/support/ssd-manager")

# ======================================================================
# 06  SDIO
# ======================================================================
S("sdio", "06_SDIO_Offline",
  "Snappy Driver Installer Origin (SDIO) v2.0.8", "Glenn Delahoy",
  "Cevrimdisi/cevrimici dev surucu eslestirici. USB'den acilir, eksik suruculeri bulur. XP-11 destegi.",
  "https://www.glenn.delahoy.com/snappy-driver-installer-origin/",
  oncelik="zorunlu", dogrulama="resmi-sayfa", lisans="ACIK KAYNAK",
  EK={"not": "Uygulama paketi: SDIO_2.0.8.891.zip. Surucu paketleri uygulamaya DAHIL DEGILDIR (ilk acilista indirir/torrent)."})

S("sdio_torrent", "06_SDIO_Offline",
  "SDIO tum surucu paketleri (torrent/magnet, ~77 GB)", "Glenn Delahoy",
  "Tek seferde tum SDIO surucu paketlerini indirmek isteyenler icin resmi torrent.",
  "https://www.glenn.delahoy.com/downloads/sdio/SDIO_Update.torrent",
  oncelik="istege_bagli",
  uyari="77 GB. USB 32/64 GB ise TAMAMEN doldurur; sadece Network paketlerini SDIO icinden secmek daha akillidir.",
  sessiz="torrent istemcisi gerekir")

S("sdio_torrent_resmi", "06_SDIO_Offline",
  "SDIO surucu paketleri resmi webseed/changelog", "Glenn Delahoy",
  "Torrent istemeyenler icin changelog ve webseed adresi.",
  "https://www.glenn.delahoy.com/downloads/sdio/changelog.txt")

# ======================================================================
# 07  MSI B550 BIOS
# ======================================================================
S("msi_b550_gen3", "07_MSI_B550_BIOS",
  "MSI B550 GAMING GEN3 (MS-7B86) BIOS + suruculer", "MSI",
  "Bu kasadaki anakartin resmi sayfasi: BIOS, chipset, LAN, ses, RAID.",
  "https://www.msi.com/Motherboard/B550-GAMING-GEN3/support",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  uyari="SADECE MS-7B86 ise! BIOS yazarken elektrik kesilirse anakart acilmaz.",
  EK={"not": "En guncel kararli ornek: 7B86vPB4 (2026-08-21). M-FLASH ile yuklenir."})

S("msi_mflash", "07_MSI_B550_BIOS",
  "MSI M-FLASH BIOS guncelleme kilavuzu (PDF)", "MSI",
  "USB'den BIOS guncelleme adimlari.",
  "https://storage-asset.msi.com/files/pdf/How_to_flash_the_BIOS.pdf")

S("msi_all", "07_MSI_B550_BIOS",
  "MSI tum anakart/laptop surucu merkezi", "MSI",
  "Baska bir MSI parca takilirsa (ekran karti, monitor, laptop).",
  "https://www.msi.com/support/download")

# ======================================================================
# 08  MSI B550 CEVRIMDISI PAKET
# ======================================================================
S("msi_b550_offline", "08_MSI_B550_Cevrimdisi_Suruculer",
  "MSI B550 cevrimdisi LAN/Audio/Chipset indirici", "MSI / AMD",
  "Format atmadan once (veya cevrimdisi kaldiktan sonra) bu kasa icin LAN + ses + AMD chipset'i indirip imza dogrular.",
  "msi-b550-indirici",
  yontem="yerel", oncelik="zorunlu",
  EK={"not": "5_MSI_B550_Cevrimdisi_Suruculer_Indir_YONETICI.bat. Yalnizca download.msi.com / drivers.amd.com kullanir."})

S("msi_b550_lan_w10", "08_MSI_B550_Cevrimdisi_Suruculer",
  "MSI B550 Realtek RTL8111H LAN - Win10", "MSI",
  "Bu kasanin kablolu ag surucusu (Windows 10).",
  "https://www.msi.com/Motherboard/B550-GAMING-GEN3/support#driver",
  yontem="page", windows=["10"], oncelik="acil-plan")

S("msi_b550_lan_w11", "08_MSI_B550_Cevrimdisi_Suruculer",
  "MSI B550 Realtek RTL8111H LAN - Win11", "MSI",
  "Bu kasanin kablolu ag surucusu (Windows 11).",
  "https://www.msi.com/Motherboard/B550-GAMING-GEN3/support#driver",
  yontem="page", windows=["11"], oncelik="acil-plan")

# ======================================================================
# 09  TASINABILIR EL KONSOLLARI
# ======================================================================
S("steamdeck", "09_Tasinabilir_El_Konsollari",
  "Steam Deck / Steam Machine - Windows Suruculeri (Valve resmi)", "Valve",
  "Deck OLED: APU, SD okuyucu, Wi-Fi (qcwlan64.inf), BT (qcbtuart.inf), ses (cs35l41/NAU88L21/amdi2scodec). Deck LCD: APU+Wi-Fi+BT+SD+ses.",
  "https://help.steampowered.com/en/faqs/view/6121-ECCD-D643-BAA8",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Valve Windows'u 'desteklemez' ama suruculeri resmi olarak yayinlar. Dosyalar: steamdeck-packages.steamos.cloud/misc/windows/drivers/"})

S("steamdeck_depo", "09_Tasinabilir_El_Konsollari",
  "Steam Deck surucu deposu (dogrudan dosyalar)", "Valve",
  "Valve'in kendi paket sunucusu; FAQ'daki 'Download here' baglantilarinin indirdigi yer.",
  "https://steamdeck-packages.steamos.cloud/misc/windows/drivers/",
  oncelik="zorunlu", dogrulama="resmi-cdn",
  EK={"not": "Ornekler: GFX_Driver_48.0.8.40630.zip, FC66E-WIN_WiFi_driver.zip, FC66E-B_WIN_Bluetooth_driver.zip, BayHub_SD_STOR_*.zip, Audio1_cs35l41-V1.2.1.0.zip"})

S("rog_ally", "09_Tasinabilir_El_Konsollari",
  "ASUS ROG Ally / Ally X - Suruculer ve Armoury Crate", "ASUS",
  "RC71L/RC72LA kartlari: GPU (AMD), ses, Wi-Fi, kart okuyucu ve Armoury Crate SE.",
  "https://www.asus.com/us/supportonly/rog%20ally%20(2023)/helpdesk_download/",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Armoury Crate SE 'Update Center' eksik suruculeri kendisi ceker. Windows 11 minimum surum 23H2/24H2 ister."})

S("rog_xbox_ally", "09_Tasinabilir_El_Konsollari",
  "ASUS ROG Xbox Ally / Xbox Ally X (2025)", "ASUS",
  "RC73XA/RC73YA modelleri; Xbox tam ekran deneyimi ve surucu paketleri.",
  "https://www.asus.com/us/supportonly/rog%20xbox%20ally%20(2025)/helpdesk_download/",
  oncelik="zorunlu", dogrulama="resmi-sayfa")

S("legion_go", "09_Tasinabilir_El_Konsollari",
  "Lenovo Legion Go / Go S - Suruculer", "Lenovo",
  "8.8' Legion Go (2023) ve Go S: AMD suruculeri, ses, Wi-Fi, kol firmware. Destek 2029'a kadar.",
  "https://pcsupport.lenovo.com/us/en/products/laptops-and-netbooks/legion-series/legion-go-8apu1/downloads",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Lenovo Vantage / Legion Space 'System Update' de kullanilabilir."})

S("legion_go_s", "09_Tasinabilir_El_Konsollari",
  "Lenovo Legion Go S / SteamOS surumlu modeller", "Lenovo",
  "Go S (Z1 Extreme / Z2 Go) Windows suruculeri.",
  "https://pcsupport.lenovo.com/us/en/products/laptops-and-netbooks/legion-series/legion-go-s/downloads",
  oncelik="zorunlu", dogrulama="resmi-sayfa")

S("msi_claw", "09_Tasinabilir_El_Konsollari",
  "MSI Claw / Claw 8 AI+ Suruculeri", "MSI",
  "Claw A1M/A2VM: Intel Core Ultra, Arc suruculeri, Center M, ses/Wi-Fi.",
  "https://www.msi.com/Handheld/Claw-A1M/support",
  oncelik="zorunlu", dogrulama="resmi-sayfa")

S("ayaneo", "09_Tasinabilir_El_Konsollari",
  "Ayaneo el konsollari (Air/Next/2/Kun) suruculeri", "Ayaneo",
  "Ryzen tabanli Ayaneo modelleri; Ayaspace ve model bazli surucu paketleri.",
  "https://www.ayaneo.com/support",
  dogrulama="resmi-sayfa",
  EK={"not": "Model secimi sart; yanlis modelin surucusu (ozellikle dokunmatik) calismaz."})

S("gpd", "09_Tasinabilir_El_Konsollari",
  "GPD (Win Max/Win 4/Win Mini/Pocket) suruculeri", "GPD",
  "GPD mini laptop ve el konsollari; model bazli surucu arsivi.",
  "https://www.gpd.hk/download")

S("onexplayer", "09_Tasinabilir_El_Konsollari",
  "OneXPlayer (OneXFly/X1/F1) suruculeri", "One-Netbook",
  "OneXConsole ve model bazli suruculer.",
  "https://www.onexplayer.com/pages/download")

S("aya_space_arac", "09_Tasinabilir_El_Konsollari",
  "El konsolu ortak araclar (Handheld Companion)", "Handheld Companion",
  "Kol esleme, TDP, gyro, ekran donusu icin acik kaynak arayuz (Steam Deck/Ally/Claw).",
  "https://github.com/Valkirie/HandheldCompanion",
  lisans="ACIK KAYNAK", dogrulama="resmi-repo")

# ======================================================================
# 10  OEM LAPTOP / HAZIR SISTEM
# ======================================================================
S("lenovo", "10_OEM_Laptop_Marka",
  "Lenovo (ThinkPad/IdeaPad/Legion/Yoga) suruculeri", "Lenovo",
  "Model/seri ile arama; System Update / Vantage toplu guncelleme.",
  "https://pcsupport.lenovo.com/tr/tr/",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("hp", "10_OEM_Laptop_Marka",
  "HP (EliteBook/ProBook/Pavilion/Omen) suruculeri", "HP",
  "Model ile arama; HP Support Assistant.",
  "https://support.hp.com/tr-tr/drivers",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("dell", "10_OEM_Laptop_Marka",
  "Dell (Latitude/XPS/Inspiron/Alienware) suruculeri", "Dell",
  "Servis etiketi (Service Tag) ile tam eslesme; SupportAssist/Command Update.",
  "https://www.dell.com/support/home/tr-tr?app=drivers",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("asus", "10_OEM_Laptop_Marka",
  "ASUS (Vivobook/ZenBook/ROG/TUF) suruculeri", "ASUS",
  "Model ile arama; MyASUS / Armoury Crate.",
  "https://www.asus.com/tr/support/download-center/",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("acer", "10_OEM_Laptop_Marka",
  "Acer (Aspire/Swift/Nitro/Predator) suruculeri", "Acer",
  "Model/SNID ile arama; Acer Care Center.",
  "https://www.acer.com/tr-tr/support/drivers-and-manuals",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("msi_laptop", "10_OEM_Laptop_Marka",
  "MSI (Katana/GF/GS/Raider/Prestige) suruculeri", "MSI",
  "Model ile arama; MSI Center.",
  "https://www.msi.com/support/download",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("gigabyte", "10_OEM_Laptop_Marka",
  "Gigabyte / AORUS anakart ve laptop suruculeri", "Gigabyte",
  "Anakart revizyon numarasina dikkat (rev 1.0/1.1 farkli surucu).",
  "https://www.gigabyte.com/tr/Support",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("asrock", "10_OEM_Laptop_Marka",
  "ASRock anakart suruculeri", "ASRock",
  "Model ile arama; BIOS ve chipset/LAN/ses.",
  "https://www.asrock.com/support/index.tr.asp",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("biostar", "10_OEM_Laptop_Marka",
  "Biostar anakart suruculeri", "Biostar",
  "Chipset/LAN/ses paketleri.",
  "https://www.biostar.com.tw/app/en/support/index.php")

S("samsung_laptop", "10_OEM_Laptop_Marka",
  "Samsung (Galaxy Book/Odyssey/Notebook) suruculeri", "Samsung",
  "Model ile arama; Samsung Update.",
  "https://www.samsung.com/tr/support/",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("lg_laptop", "10_OEM_Laptop_Marka",
  "LG (Gram/Ultra) suruculeri", "LG",
  "Model ile arama; LG Update Center.",
  "https://www.lg.com/tr/destek/",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("huawei_laptop", "10_OEM_Laptop_Marka",
  "Huawei MateBook suruculeri", "Huawei",
  "PC Manager uzerinden toplu guncelleme.",
  "https://consumer.huawei.com/tr/support/",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("xiaomi_laptop", "10_OEM_Laptop_Marka",
  "Xiaomi Mi Notebook / RedmiBook suruculeri", "Xiaomi",
  "Model bazli surucu arsivi.",
  "https://www.mi.com/global/service/support/",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("monster", "10_OEM_Laptop_Marka",
  "Monster Notebook (Turkiye) suruculeri", "Monster",
  "Model ile arama; Monster servis/destek.",
  "https://www.monsternotebook.com.tr/destek/",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("casper", "10_OEM_Laptop_Marka",
  "Casper (Excalibur/Nirvana) suruculeri", "Casper",
  "Model ile arama; Casper destek.",
  "https://www.casper.com.tr/destek",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("fujitsu", "10_OEM_Laptop_Marka",
  "Fujitsu LifeBook suruculeri", "Fujitsu",
  "Model bazli surucu sayfasi.",
  "https://support.ts.fujitsu.com/IndexDownload.asp")

S("toshiba_dynabook", "10_OEM_Laptop_Marka",
  "Toshiba / Dynabook laptop suruculeri", "Dynabook",
  "Model bazli destek (eski Satellite/Portege dahil).",
  "https://www.dynabook.com/support/")

S("sony_vaio", "10_OEM_Laptop_Marka",
  "Sony VAIO (eski) suruculeri", "Sony",
  "Windows 7/8 cagi VAIO surucu arsivi; Windows 10/11'de kismen calisir.",
  "https://www.sony.com/electronics/support",
  windows=["7", "8", "8.1"])

S("clevo_tongfang", "10_OEM_Laptop_Marka",
  "Clevo / Tongfang (beyaz etiket) laptop suruculeri", "Clevo",
  "Monster/Casper/GameGaraj gibi markalarin altindaki modeller; model numarasi (orn. NH5x/NH7x) ile arama.",
  "https://www.clevo.com.tw/clevo_down.asp")

S("surface", "10_OEM_Laptop_Marka",
  "Microsoft Surface suruculeri ve firmware", "Microsoft",
  "Surface Pro/Laptop/Go/Studio/Book icin MSI paketleri (model + build secilir).",
  "https://support.microsoft.com/en-us/surface/download-drivers-and-firmware-for-surface-1892bb50-2f4d-4b4b-8e8a-59c5b2c3e5e3",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Eski modellerde MSI paketi Windows Update oncesi/sonrasi kurulabilir; ARM modelleri 18. kategoriye de bak."})

S("system76", "10_OEM_Laptop_Marka",
  "System76 laptop suruculeri", "System76",
  "Linux odakli; Windows'ta kisitli destek.",
  "https://support.system76.com/",
  windows=["11"])

# ======================================================================
# 11  APPLE BOOT CAMP
# ======================================================================
S("bootcamp", "11_Apple_BootCamp",
  "Apple Boot Camp - Windows Support Software", "Apple",
  "Intel Mac'lerde ses, Wi-Fi, BT, klavye izi, kamera, parlaklik icin Apple surucu paketi.",
  "https://support.apple.com/en-us/102465",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Dogru paket macOS'ta 'Boot Camp Assistant > Action > Download Windows Support Software' ile iner; Windows'ta Setup.exe / Repair."})

# ======================================================================
# 12  SANAL MAKINE
# ======================================================================
S("virtio_win", "12_Sanal_Makine",
  "virtio-win (QEMU/KVM Windows suruculeri) - ISO", "Red Hat / Fedora",
  "virtio disk/ag/balon/GPU ve serial suruculeri; virt-manager, Proxmox, Incus.",
  "https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso",
  yontem="direct", oncelik="zorunlu", dogrulama="resmi-cdn",
  EK={"not": "Surum ornegi 0.1.302 (2026-08-27), 837 MB. ISO icinden 'Surucu yukle' ile viostor/netkvm secilir."})

S("virtio_tools", "12_Sanal_Makine",
  "virtio-win guest tools (otomatik kurucu EXE/MSI)", "Red Hat / Fedora",
  "Tum virtio suruculerini tek tikla kurar + QEMU guest agent.",
  "https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win-guest-tools.exe",
  yontem="direct", oncelik="onerilen", dogrulama="resmi-cdn")

S("virtualbox_ga", "12_Sanal_Makine",
  "Oracle VirtualBox Guest Additions", "Oracle",
  "Paylasilan klasor, pano, ekran cozunurlugu; VM icinde 'Insert Guest Additions CD' ile kurulur.",
  "https://download.virtualbox.org/virtualbox/",
  yontem="page", oncelik="zorunlu", dogrulama="resmi-cdn",
  EK={"not": "Bu adres SURUM KLASORLERI listesidir. En ustteki surum klasorune gir, VBoxGuestAdditions_<surum>.iso indir. (VM icinde 'Insert Guest Additions CD' de ayni isi yapar.)"})

S("vmware_tools", "12_Sanal_Makine",
  "VMware Tools (Windows)", "Broadcom / VMware",
  "VMware Workstation/Fusion/ESXi icin suruculer; Workstation menusunden 'Install VMware Tools'.",
  "https://packages.vmware.com/tools/releases/latest/windows/",
  yontem="page", oncelik="zorunlu", dogrulama="resmi-cdn",
  EK={"not": "VMware Workstation menusunden 'VM > Install VMware Tools' en dogru yol (surum host'la eslesir). Bu sayfa yalnizca elle indirme icin."})

S("hyperv", "12_Sanal_Makine",
  "Hyper-V entegrasyon bilesenleri", "Microsoft",
  "Hyper-V VM'lerinde ag/disk/grafik entegrasyonu (Windows'ta yerlesik).",
  "https://learn.microsoft.com/en-us/virtualization/hyper-v-on-windows/about/",
  lisans="YERLESIK")

S("qemu_ga", "12_Sanal_Makine",
  "QEMU Guest Agent (Windows)", "QEMU projesi",
  "Anlik goruntu/yedek tutarliligi ve host-VM iletisimi.",
  "https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/",
  yontem="page", lisans="ACIK KAYNAK",
  EK={"not": "qemu-guest-agent MSI ayni klasordedir; virtio-win ISO icinden de kurulabilir (bu yuzden virtio_win once gelir)."})

S("parallels_tools", "12_Sanal_Makine",
  "Parallels Desktop suruculeri (Mac host)", "Parallels",
  "Parallels VM'lerinde Apple Silicon uzerinde Windows 11 ARM suruculeri.",
  "https://kb.parallels.com/",
  mimari=["arm64"])

# ======================================================================
# 13  CEVRE BIRIMI / OYUN KOLU
# ======================================================================
S("vigembus", "13_CevreBirimi_Oyun",
  "ViGEmBus (sanal oyun kolu veriyolu) 1.22.0", "Nefarius",
  "DS4Windows, x360ce, reWASD gibi araclarin sanal Xbox/DualShock kolu olusturmasini saglar.",
  "https://github.com/ViGEm/ViGEmBus/releases",
  yontem="github", github_repo="ViGEm/ViGEmBus",
  github_asset="ViGEmBus_1.22.0_x64_x86_arm64.exe",
  sha256="89220a7865076b342892f98865f3499fb7c4cfd673159e89d352c360fd014c6a",
  boyut_mb=6.0, mimari=["x64", "x86", "arm64"],
  lisans="ACIK KAYNAK (BSD-3)", oncelik="oyun-icin",
  EK={"not": "Son surum (2023-11-02, 'It's dead, Jim'). Kernel surucusudur; imza dogrulanmadan KURMA."})

S("hidhide", "13_CevreBirimi_Oyun",
  "HidHide (fiziksel kolu gizle) 1.5.230", "Nefarius",
  "Cift girdi sorunu: fiziksel kol oyuna gorunmez olur, DS4Windows/x360ce gorur.",
  "https://github.com/ViGEm/HidHide/releases",
  yontem="github", github_repo="ViGEm/HidHide",
  github_asset="HidHide_1.5.230_x64.exe",
  lisans="ACIK KAYNAK", oncelik="oyun-icin")

S("ds4windows", "13_CevreBirimi_Oyun",
  "DS4Windows 3.5 (DualShock/DualSense -> Xbox kolu)", "DS4Windows ekibi",
  "PS4/PS5 kollarini Xbox 360 kolu gibi gosterir; BT/USB, dokunmatik panel, isik cubugu.",
  "https://github.com/ds4windowsapp/DS4Windows/releases",
  yontem="github", github_repo="ds4windowsapp/DS4Windows",
  github_asset="DS4Windows-Official.zip",
  sha256="135e42528bce65e96b1bea1d9f510bc36565e9175679d03fc2bb9e78dba0c045",
  lisans="ACIK KAYNAK", oncelik="oyun-icin",
  EK={"not": "ViGEmBus + .NET Desktop Runtime + VC++ gerektirir."})

S("x360ce", "13_CevreBirimi_Oyun",
  "X360CE 4.32 (eski/ucuz kollari Xbox kolu yap)", "x360ce ekibi",
  "Genel USB kol/direksiyon icin xinput1_3.dll sarmalayici; oyun klasorune kopyalanir.",
  "https://github.com/x360ce/x360ce/releases",
  yontem="github", github_repo="x360ce/x360ce",
  github_asset="x360ce.zip",
  sha256="c63251f46e855ab8ffe9a10c23439493942d64385b13ef63b783b18ee9cb0e1c",
  lisans="ACIK KAYNAK", oncelik="oyun-icin",
  EK={"not": "Surucu kurMAZ; DLL olarak oyunun yanina konur. Bazi anti-cheat oyunlarda RISKLI."})

S("dualsensex", "13_CevreBirimi_Oyun",
  "DualSenseX (PS5 kolu gelismis ozellikler)", "Paliverse",
  "Adaptif tetik, dokunmatik, haptik; DS5 kolunu Xbox gibi gosterir.",
  "https://github.com/Paliverse/DualSenseX/releases",
  yontem="github", github_repo="Paliverse/DualSenseX",
  github_asset="DualSenseX-Setup.zip",
  lisans="ACIK KAYNAK", oncelik="oyun-icin",
  EK={"not": "Son surum 1.4.9 (2021); Windows 11'de ViGEmBus ile calisir."})

S("bthps3", "13_CevreBirimi_Oyun",
  "BthPS3 (PS3 kolu Bluetooth surucusu) 3.2.1", "Nefarius",
  "DualShock 3'u Windows'a Bluetooth ile tanitir (normalde kablo/ozel adaptor gerekir).",
  "https://github.com/nefarius/BthPS3/releases",
  yontem="github", github_repo="nefarius/BthPS3",
  github_asset="Nefarius_BthPS3_Drivers_x64_arm64_v3.2.1.msi",
  lisans="ACIK KAYNAK", oncelik="oyun-icin")

S("vjoy", "13_CevreBirimi_Oyun",
  "vJoy (sanal joystick)", "Shaul Eizikovich / topluluk",
  "HOTAS/direksiyon birlestirme; Joystick Gremlin ile birlikte kullanilir.",
  "https://sourceforge.net/projects/vjoystick/",
  lisans="ACIK KAYNAK", oncelik="oyun-icin",
  EK={"not": "Son resmi 2.2.2 (2020). Windows 10/11'de topluluk fork'lari daha sorunsuz."})

S("joystick_gremlin", "13_CevreBirimi_Oyun",
  "Joystick Gremlin", "WhiteMagic",
  "HOTAS/kol eksenlerini vJoy'a esler; profillerle oyun basina ayar.",
  "https://whitemagic.github.io/JoystickGremlin/download/",
  lisans="ACIK KAYNAK")

S("interception", "13_CevreBirimi_Oyun",
  "Interception (klavye/mouse filtre surucusu) 1.0.1", "Francisco Lopes",
  "Klavye/mouse olaylarini uygulama seviyesinde yakalama (macro/remap).",
  "https://github.com/oblitum/Interception/releases",
  yontem="github", github_repo="oblitum/Interception",
  github_asset="Interception.zip",
  lisans="ACIK KAYNAK", oncelik="istege_bagli",
  EK={"not": "Kernel surucusudur; anti-cheat oyunlarda KULLANMA."})

S("opentabletdriver", "13_CevreBirimi_Oyun",
  "OpenTabletDriver 0.6.8.1", "OpenTabletDriver",
  "Wacom/Huion/XP-Pen tabletleri icin acik kaynak evrensel surucu (Windows+Linux).",
  "https://github.com/OpenTabletDriver/OpenTabletDriver/releases",
  yontem="github", github_repo="OpenTabletDriver/OpenTabletDriver",
  lisans="ACIK KAYNAK", oncelik="istege_bagli",
  EK={"not": "Mevcut uretici surucusu VARSA once onu kaldir (cakisma yapar)."})

S("logitech_ghub", "13_CevreBirimi_Oyun",
  "Logitech G HUB / SetPoint", "Logitech",
  "G serisi mouse/klavye/kulaklik; surucu + macro + RGB.",
  "https://www.logitechg.com/en-us/innovation/g-hub.html")

S("razer_synapse", "13_CevreBirimi_Oyun",
  "Razer Synapse", "Razer",
  "Razer cevre birimleri; surucu + macro + Chroma RGB.",
  "https://www.razer.com/synapse-4",
  uyari="Synapse 4 bazi eski cihazlari desteklemez; o cihazlar icin Synapse 3.")

S("steelseries_gg", "13_CevreBirimi_Oyun",
  "SteelSeries GG (Engine)", "SteelSeries",
  "Arctis kulaklik, Apex klavye, Rival mouse surucu/ayar merkezi.",
  "https://steelseries.com/gg")

S("corsair_icue", "13_CevreBirimi_Oyun",
  "Corsair iCUE", "Corsair",
  "Klavye, mouse, fan, RGB, PSU (i serisi) kontrolu.",
  "https://www.corsair.com/us/en/icue")

S("openrgb", "13_CevreBirimi_Oyun",
  "OpenRGB 1.1 (tum markalar RGB)", "CalcProgrammer1",
  "Anakart/RAM/fan/klavye RGB'sini tek arayuzden; Linux'ta da calisir.",
  "https://openrgb.org/",
  lisans="ACIK KAYNAK", oncelik="onerilen",
  EK={"not": "Windows'ta 'SMBus' ve bazi cihazlar icin kernel surucusu kurar; Linux'ta i2c-dev gerekir."})

S("fancontrol", "13_CevreBirimi_Oyun",
  "FanControl V287", "Rem0o",
  "Kasa/CPU/GPU fan egrisi; marka yazilimlarinin yerine gecer.",
  "https://github.com/Rem0o/FanControl.Releases",
  lisans="ACIK KAYNAK (ucretsiz)", oncelik="onerilen",
  EK={"not": ".NET 4.8 gerekir. Laptop fanlari icin ek eklenti (FanControl.Laptop) gerekebilir."})

S("librehardwaremonitor", "13_CevreBirimi_Oyun",
  "LibreHardwareMonitor 0.9.6", "LibreHardwareMonitor",
  "Sicaklik, voltaj, fan, watt izleme; Windows ve Linux.",
  "https://github.com/LibreHardwareMonitor/LibreHardwareMonitor/releases",
  lisans="ACIK KAYNAK (MPL-2.0)", oncelik="onerilen")

S("hwmonitor", "13_CevreBirimi_Oyun",
  "CPUID HWMonitor", "CPUID",
  "Sensor izleme (HWiNFO'ya alternatif).",
  "https://www.cpuid.com/softwares/hwmonitor.html")

S("hwinfo", "13_CevreBirimi_Oyun",
  "HWiNFO (detayli donanim/sensor raporu)", "Martin Malik",
  "Tum sensorler + donanim envanteri; rapor alip destek icin paylasilabilir.",
  "https://www.hwinfo.com/download/",
  oncelik="onerilen")

S("coretemp", "13_CevreBirimi_Oyun",
  "Core Temp", "ALCPU",
  "Intel/AMD cekirdek sicakliklari.",
  "https://www.alcpu.com/CoreTemp/")

S("msi_afterburner", "13_CevreBirimi_Oyun",
  "MSI Afterburner + RTSS", "MSI / Guru3D",
  "GPU overclock/undervolt, fan egrisi, FPS/frametime OSD.",
  "https://www.msi.com/Landing/afterburner/graphics-cards",
  oncelik="onerilen",
  EK={"not": "Tek dogru indirme adresi MSI'dir; 'afterburner' aramalari sahte sitelere cikar."})

S("rtss", "13_CevreBirimi_Oyun",
  "RivaTuner Statistics Server", "Guru3D",
  "FPS siniri ve OSD (Afterburner ile birlikte gelir).",
  "https://www.guru3d.com/download/rtss-rivatuner-statistics-server-download/")

S("gpu_z", "13_CevreBirimi_Oyun",
  "TechPowerUp GPU-Z 2.72", "TechPowerUp",
  "Ekran karti dogrulama (sahte kart tespiti), BIOS yedekleme, sensorler.",
  "https://www.techpowerup.com/gpuz/",
  oncelik="onerilen")

S("cpu_z", "13_CevreBirimi_Oyun",
  "CPU-Z / HWiNFO ile islemci dogrulama", "CPUID",
  "Islemci, anakart, RAM kimligi ve sahtecilik kontrolu.",
  "https://www.cpuid.com/softwares/cpu-z.html")

S("throttlestop", "13_CevreBirimi_Oyun",
  "ThrottleStop", "Kevin Glynn (unclewebb)",
  "Intel laptop islemcilerinde termal/throttle ve undervolt (dikkatli kullan).",
  "https://www.techpowerup.com/download/techpowerup-throttlestop/",
  uyari="Yanlis ayar sistem kilitlenmesine yol acar; once geri yukleme noktasi al.")

S("amd_software", "13_CevreBirimi_Oyun",
  "AMD Software: Adrenalin Edition (oyun/ayar)", "AMD",
  "Radeon ayarlari, kayit, FSR, gecikme azaltma (GPU surucusuyle ayni paket).",
  "https://www.amd.com/en/products/software/adrenalin.html")

S("armoury_crate", "13_CevreBirimi_Oyun",
  "ASUS Armoury Crate + Aura", "ASUS",
  "ASUS anakart/laptop RGB ve fan profilleri; surucu guncellemesi.",
  "https://www.asus.com/campaign/aura/global/")

S("dragon_center", "13_CevreBirimi_Oyun",
  "MSI Dragon Center / MSI Center", "MSI",
  "MSI laptop/anakart fan, RGB, surucu guncellemesi.",
  "https://www.msi.com/Landing/MSI-Center")

S("logitech_gaming_software", "13_CevreBirimi_Oyun",
  "Logitech Gaming Software (eski cihazlar)", "Logitech",
  "G HUB'in desteklemedigi eski G serisi cihazlar.",
  "https://support.logi.com/",
  windows=["7", "8.1", "10"])

# ======================================================================
# 14  YAZICI / TARAYICI
# ======================================================================
S("hp_print", "14_Yazici_Tarayici",
  "HP yazici/tarayici suruculeri (HP Smart)", "HP",
  "DeskJet/OfficeJet/LaserJet/Envy; model ile arama + HP Smart uygulamasi.",
  "https://support.hp.com/us-en/drivers/printers",
  oncelik="zorunlu", dogrulama="resmi-hub")

S("canon_print", "14_Yazici_Tarayici",
  "Canon yazici suruculeri (PIXMA/Maxify/i-SENSYS)", "Canon",
  "Model bazli surucu; tarayici icin CanoScan/IJ Scan Utility.",
  "https://www.canon.com.tr/support/")

S("epson_print", "14_Yazici_Tarayici",
  "Epson yazici suruculeri (EcoTank/WorkForce/L series)", "Epson",
  "Model bazli surucu + Epson Scan.",
  "https://epson.com.tr/Support")

S("brother_print", "14_Yazici_Tarayici",
  "Brother yazici suruculeri (HL/DCP/MFC)", "Brother",
  "Model bazli tam paket (yazdir/tara/faks).",
  "https://support.brother.com/")

S("samsung_print", "14_Yazici_Tarayici",
  "Samsung yazici suruculeri (HP'ye devredildi)", "HP (Samsung)",
  "Eski Samsung yazicilar artik HP destek sitesinde.",
  "https://support.hp.com/us-en/drivers/printers")

S("lexmark_print", "14_Yazici_Tarayici",
  "Lexmark yazici suruculeri", "Lexmark",
  "Ofis laser yazicilar.",
  "https://support.lexmark.com/")

S("xerox_print", "14_Yazici_Tarayici",
  "Xerox yazici suruculeri", "Xerox",
  "WorkCentre/VersaLink/Phaser.",
  "https://www.support.xerox.com/")

S("kyocera_print", "14_Yazici_Tarayici",
  "Kyocera yazici suruculeri", "Kyocera",
  "ECOSYS/TASKalfa ofis yazicilari.",
  "https://www.kyoceradocumentsolutions.com/support/")

S("ricoh_print", "14_Yazici_Tarayici",
  "Ricoh yazici/tarayici suruculeri", "Ricoh",
  "Aficio/IM serisi ofis makineleri.",
  "https://www.ricoh.com.tr/support")

S("zebra_print", "14_Yazici_Tarayici",
  "Zebra barkod/etiket yazicilari (Setup Utilities)", "Zebra",
  "ZPL etiket yazicilari; surucu + ayar araci.",
  "https://www.zebra.com/us/en/support-downloads/printer-software/printer-utilities.html",
  oncelik="ozel")

S("godex_print", "14_Yazici_Tarayici",
  "Godex etiket yazicilari", "Godex",
  "Barkod/etiket yazicilari.",
  "https://www.godexprinters.com/download/")

S("bixolon_print", "14_Yazici_Tarayici",
  "Bixolon fis/etiket yazicilari", "Bixolon",
  "POS fis yazicilari (SRP serisi).",
  "https://www.bixolon.com/")

S("epson_tm", "14_Yazici_Tarayici",
  "Epson TM (POS fis) yazicilari", "Epson",
  "Kasa fis yazicilari; Advanced Printer Driver.",
  "https://epson.com.tr/Support")

S("dymo", "14_Yazici_Tarayici",
  "DYMO LabelWriter etiket yazicilari", "DYMO",
  "LabelWriter 450/550 ve Dymo Label yazilimi.",
  "https://www.dymo.com/support")

S("brother_pt", "14_Yazici_Tarayici",
  "Brother P-touch etiket yazicilari", "Brother",
  "PT serisi etiket makineleri, P-touch Editor.",
  "https://support.brother.com/")

S("3d_printer_drivers", "14_Yazici_Tarayici",
  "3D yazici (Marlin/Klipper) USB suruculeri", "Topluluk",
  "CH340/CP210x/FTDI USB-serial cipler; 3D yazici ve Arduino baglantisi.",
  "https://www.silabs.com/developers/usb-to-uart-bridge-vcp-drivers",
  lisans="UCRETSIZ (uretici)", oncelik="ozel",
  EK={"not": "CH340 icin WCH, FTDI icin ftdichip.com resmi surucusu."})

S("wch_ch340", "14_Yazici_Tarayici",
  "WCH CH340/CH341 USB-Serial surucusu", "WCH",
  "Arduino klonlari, 3D yazici kartlari, bazi POS cihazlari.",
  "https://www.wch-ic.com/downloads/CH341SER_EXE.html")

S("ftdi", "14_Yazici_Tarayici",
  "FTDI USB-Serial (FT232/VCP) surucusu", "FTDI",
  "Endustriyel USB-serial adaptorler, 3D yazici.",
  "https://ftdichip.com/drivers/vcp-drivers/")

S("prolific", "14_Yazici_Tarayici",
  "Prolific PL2303 USB-Serial surucusu", "Prolific",
  "Eski USB-serial adaptorler (PL2303HXA/HXD).",
  "https://www.prolific.com.tw/US/ShowProduct.aspx?p_id=225&pcid=41",
  windows=["7", "8.1", "10", "11"])

# ======================================================================
# 15  AG / DEPOLAMA / NAS / RAID KARTI
# ======================================================================
S("mellanox", "15_Ag_Depolama_NAS",
  "NVIDIA/Mellanox ConnectX suruculeri (10/25/40/100G)", "NVIDIA",
  "ConnectX-4/5/6 kurumsal NIC'ler; WinOF-2 paketi.",
  "https://network.nvidia.com/products/adapter-software/ethernet/windows/winof-2/")

S("broadcom_nic", "15_Ag_Depolama_NAS",
  "Broadcom NetXtreme/NetXtreme-E suruculeri", "Broadcom",
  "Kurumsal 1/10/25G NIC'ler.",
  "https://www.broadcom.com/products/ethernet-connectivity/network-adapters")

S("intel_nic_server", "15_Ag_Depolama_NAS",
  "Intel kurumsal NIC suruculeri (X710/E810/I350)", "Intel",
  "Sunucu sinifi Intel NIC'ler.",
  "https://www.intel.com/content/www/us/en/download/15084/intel-ethernet-adapter-complete-driver-pack.html")

S("realtek_25g", "15_Ag_Depolama_NAS",
  "Realtek 2.5G/5G/10G (RTL8125/8126/8127) NIC", "Realtek",
  "Oyun/ev NAS'lari icin 2.5G-10G yongalar (ayni Realtek paketi).",
  "https://www.realtek.com/Download/List?cate_id=584")

S("lsi_hba", "15_Ag_Depolama_NAS",
  "Broadcom/LSI HBA ve RAID (SAS 3008/3108, MegaRAID)", "Broadcom",
  "Sunucu HBA/RAID kartlari; StorCLI ve surucu.",
  "https://www.broadcom.com/products/storage/raid-controllers")

S("adaptec_raid", "15_Ag_Depolama_NAS",
  "Microchip Adaptec RAID kartlari", "Microchip",
  "SmartRAID/ASR kartlari ve maxView Storage Manager.",
  "https://www.microchip.com/en-us/products/storage/raid-controllers")

S("highpoint_raid", "15_Ag_Depolama_NAS",
  "HighPoint RAID/HBA kartlari", "HighPoint",
  "RocketRAID ve SSD7100 serisi.",
  "https://www.highpoint-tech.com/support")

S("synology", "15_Ag_Depolama_NAS",
  "Synology NAS - istemci araclari (DSM/Drive)", "Synology",
  "Synology Assistant, Drive Client, Surveillance Station; NAS'in kendisi surucu istemez.",
  "https://www.synology.com/tr-tr/support/download")

S("qnap", "15_Ag_Depolama_NAS",
  "QNAP NAS - istemci araclari (Qfinder)", "QNAP",
  "Qfinder Pro, Qsync; SMB istemci tarafi Windows yerlesik.",
  "https://www.qnap.com/tr-tr/download")

S("truenas", "15_Ag_Depolama_NAS",
  "TrueNAS / OpenMediaVault (NAS isletim sistemi)", "iXsystems / topluluk",
  "Kendi NAS'ini kurmak isteyenler icin; istemci tarafi yine SMB.",
  "https://www.truenas.com/download-truenas-core/",
  lisans="ACIK KAYNAK")

S("winserver_nic", "15_Ag_Depolama_NAS",
  "Windows Server NIC/HBA surucu merkezi", "Microsoft",
  "Update Catalog uzerinden sunucu surucu aramasi (19_ araclar).",
  "https://www.catalog.update.microsoft.com/")

# ======================================================================
# 16  USB / THUNDERBOLT / KART OKUYUCU
# ======================================================================
S("intel_tb", "16_USB_Thunderbolt_Kart_Okuyucu",
  "Intel Thunderbolt / USB4 DCH suruculeri", "Intel",
  "Thunderbolt 3/4 ve USB4 denetleyicileri; dock ve eGPU icin.",
  "https://www.intel.com/content/www/us/en/download/19620/thunderbolt-software-and-drivers-for-windows-10.html",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Thunderbolt 4/USB4 icin BIOS'ta 'Thunderbolt Boot/PCIe Support' ve Security Level acik olmali."})

S("displaylink", "16_USB_Thunderbolt_Kart_Okuyucu",
  "DisplayLink USB grafik surucusu", "Synaptics",
  "USB dock/monitor adaptorlerinde ekran cikisi; Windows 11 24H2 uyumlu surum.",
  "https://www.synaptics.com/products/displaylink-graphics/downloads/windows",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Surucu kurmadan dock'taki monitorler GORUNMEZ."})

S("asmedia_usb", "16_USB_Thunderbolt_Kart_Okuyucu",
  "ASMedia USB 3.x denetleyicileri", "ASMedia",
  "ASM1042/1142/2142/3142/3242; genelde Windows yerlesik surucusu yeter.",
  "https://www.asmedia.com.tw/support")

S("renesas_usb", "16_USB_Thunderbolt_Kart_Okuyucu",
  "Renesas/NEC USB 3.0 denetleyicileri (uPD720200/201)", "Renesas",
  "Eski USB 3.0 kartlari; Windows 10/11'de yerlesik surucu genelde yeter.",
  "https://www.renesas.com/us/en/document/mat/usb-30-host-controllers-driver-download")

S("vli_usb", "16_USB_Thunderbolt_Kart_Okuyucu",
  "VIA VL805/VL806 USB 3.x denetleyicileri", "VIA Labs",
  "Bazi anakart/USB kartlari; Windows yerlesik xHCI surucusu genelde yeter.",
  "https://www.via-labs.com/support.php")

S("ftdi_usb", "16_USB_Thunderbolt_Kart_Okuyucu",
  "FTDI USB suruculeri (VCP + D2XX)", "FTDI",
  "USB-serial adaptorler, programlama kartlari.",
  "https://ftdichip.com/drivers/")

S("sd_reader", "16_USB_Thunderbolt_Kart_Okuyucu",
  "Kart okuyucu suruculeri (Realtek/GenesysLogic)", "Realtek",
  "Kart okuyucu chipsetleri; Windows 10/11'de cogu zaman yerlesik surucu yeter.",
  "https://www.realtek.com/Download/List?cate_id=597")

S("genesys_sd", "16_USB_Thunderbolt_Kart_Okuyucu",
  "Genesys Logic kart okuyucu suruculeri", "Genesys Logic",
  "GL827/GL3224/GL3231; USB/SD kart okuyucular.",
  "https://www.genesyslogic.com.tw/en/download.php")

S("usb_over_ip", "16_USB_Thunderbolt_Kart_Okuyucu",
  "usbipd-win 5.3 (USB'yi ag uzerinden paylasma)", "dorssel",
  "WSL2/Hyper-V VM'lerine veya baska PC'ye USB aygiti (kol, yazici, dongle) aktarir.",
  "https://github.com/dorssel/usbipd-win/releases",
  yontem="github", github_repo="dorssel/usbipd-win",
  lisans="ACIK KAYNAK (GPL-3.0)", oncelik="istege_bagli")

# ======================================================================
# 17  ESKI DONANIM
# ======================================================================
S("win7_legacy_hub", "17_Eski_Donanim",
  "Windows 7/8.1 eski donanim surucu merkezleri", "Microsoft",
  "Destegi biten isletim sistemleri icin uretici arsivleri.",
  "https://support.microsoft.com/en-us/windows/windows-7-support-ended-on-january-14-2020-b75d4580-2cc7-895a-2c9c-146686570a2a",
  windows=["7", "8", "8.1"],
  EK={"not": "Bu makinelere Windows 10/11 kurmak genelde daha guvenli; eski surucu yalnizca gecis doneminde kullanilir."})

S("legacy_nvidia", "17_Eski_Donanim",
  "NVIDIA 2010-2015 oncesi kartlar (Tesla/Fermi/Kepler)", "NVIDIA",
  "Geforce 8/9/200/400/500/600/700 serisi son suruculer.",
  "https://www.nvidia.com/en-us/drivers/",
  windows=["7", "8", "10"],
  EK={"not": "Guncel surucu kurulamaz: 'no compatible hardware found' hatasi normaldir."})

S("legacy_amd", "17_Eski_Donanim",
  "AMD HD 2000-7000 / R7-R9 eski kartlar", "AMD",
  "Legacy Catalyst/Adrenalin arsivi.",
  "https://www.amd.com/en/support/download/drivers.html",
  windows=["7", "8.1", "10"])

S("legacy_intel", "17_Eski_Donanim",
  "Intel 1.-6. Nesil eski grafik suruculeri", "Intel",
  "HD Graphics 2000-530; Windows 10 icin son surumler.",
  "https://www.intel.com/content/www/us/en/download-center/home.html",
  windows=["7", "8.1", "10"])

S("legacy_soundblaster", "17_Eski_Donanim",
  "Creative Sound Blaster (eski X-Fi/Audigy)", "Creative",
  "Eski ses kartlari; Windows 10/11 icin sorunlu calisabilir.",
  "https://support.creative.com/")

S("legacy_asio", "17_Eski_Donanim",
  "ASIO4ALL (ucusuz ses kartlari icin low-latency)", "Michael Tippach",
  "Muzik prodüksiyonunda gercek ASIO surucusu olmayan kartlar icin.",
  "https://www.asio4all.org/",
  lisans="UCRETSIZ")

S("legacy_winpe", "17_Eski_Donanim",
  "Windows PE surucu entegrasyonu (dism)", "Microsoft",
  "WinPE ISO'suna depolama/ag surucusu gomme (boot.wim).",
  "https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/winpe-add-packages--optional-components-reference",
  lisans="YERLESIK")

# ======================================================================
# 18  ARM WINDOWS
# ======================================================================
S("qualcomm_x", "18_Arm_Windows",
  "Qualcomm Snapdragon X / X Elite suruculeri", "Qualcomm",
  "Snapdragon X laptoplar (Copilot+ PC) icin Adreno GPU ve platform suruculeri; 'Snapdragon Control Panel'.",
  "https://www.qualcomm.com/products/mobile-computers/snapdragon-x-series",
  mimari=["arm64"], oncelik="zorunlu", dogrulama="resmi-hub",
  EK={"not": "Surucu dagitimi OEM uzerinden yurur (Lenovo/HP/Dell/Samsung/Surface). Qualcomm UGD ile GPU surucusu dogrudan da inebilir."})

S("arm_generic", "18_Arm_Windows",
  "Windows on ARM genel bilgi + ISO", "Microsoft",
  "ARM64 Windows 11 ISO ve ARM'de surucu mimarisi kurallari.",
  "https://www.microsoft.com/en-us/software-download/windows11arm64",
  mimari=["arm64"], oncelik="zorunlu")

S("arm_surface", "18_Arm_Windows",
  "Surface ARM modelleri (Pro 11/12, Laptop 7)", "Microsoft",
  "SurfaceLaptop7_ARM / SurfacePro*_ARM MSI paketleri.",
  "https://support.microsoft.com/en-us/surface/download-drivers-and-firmware-for-surface-pro",
  mimari=["arm64"], oncelik="zorunlu")

S("arm_raspberry", "18_Arm_Windows",
  "Raspberry Pi 5 / ARM SBC Windows (WoR)", "Topluluk",
  "Raspberry Pi 4/5 uzerinde Windows on ARM denemesi; surucu destegi sinirli.",
  "https://github.com/worproject/RPi-Windows-Drivers",
  yontem="github", github_repo="worproject/RPi-Windows-Drivers",
  mimari=["arm64"], lisans="ACIK KAYNAK",
  uyari="Resmi olmayan topluluk projesidir; gunluk kullanim icin onerilmez.")

S("arm_chromeos", "18_Arm_Windows",
  "Chromebook / ARM laptop Linux alternatifi", "Topluluk",
  "ARM cihazda Windows surucu bulunamazsa Linux + ARM firmware secenegi.",
  "https://gitlab.com/kernel-firmware/linux-firmware",
  mimari=["arm64"], lisans="ACIK KAYNAK")

# ======================================================================
# 19  SURUCU ARACLARI
# ======================================================================
S("catalog", "19_Surucu_Araclari",
  "Microsoft Update Catalog (HWID ile surucu ara)", "Microsoft",
  "Aygit Yoneticisi > Ayrintilar > Donanim Kimlikleri'ndeki VEN_/DEV_ ile resmi surucu bul.",
  "https://www.catalog.update.microsoft.com/",
  oncelik="zorunlu", lisans="YERLESIK",
  EK={"not": "Kurumsal/WHQL imzali suruculer buradadir. Windows Update 'Istege bagli guncellemeler' de ayni havuzu kullanir."})

S("dse", "19_Surucu_Araclari",
  "DriverStore Explorer (RAPR) 1.0.75", "lostindark",
  "Surucu deposunu listeler, eski/gereksiz paketleri kaldirir, INF'leri yedekler.",
  "https://github.com/lostindark/DriverStoreExplorer/releases",
  yontem="github", github_repo="lostindark/DriverStoreExplorer",
  github_asset="DriverStoreExplorer-v1.0.75.zip",
  sha256="a3c4a37a27b07981187f5932db48ddc4299eebe5a102a90f95d04aeb8afc2047",
  lisans="ACIK KAYNAK (MIT)", oncelik="onerilen",
  EK={"not": "Yonetici olarak calistir. 'Force Deletion' secenegi dikkatli kullanilmalidir."})

S("hwid_kopyala", "19_Surucu_Araclari",
  "HWID kopyalayici (yerel betik)", "Paket",
  "Bilinmeyen aygitin Donanim Kimlikleri'ni panoya kopyalar; Catalog'da aramaya hazir.",
  "hwid-kopyala",
  yontem="yerel", oncelik="onerilen", lisans="ACIK KAYNAK",
  EK={"not": "19_HWID_Kopyala.bat. Aygit Yoneticisi'nden secilen aygitin kimliklerini alir."})

S("pnputil", "19_Surucu_Araclari",
  "pnputil / DISM / drvload (Windows yerlesik)", "Microsoft",
  "Surucu ekle/sil/disa aktar (pnputil), WinPE'de canli yukle (drvload), ISO'ya gom (dism).",
  "https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax",
  lisans="YERLESIK", oncelik="zorunlu",
  EK={"not": "Bu paketteki tum surucu kurulumu pnputil ile yapilir; dogrulama da pnputil/dism ciktisindan okunur."})

S("devcon", "19_Surucu_Araclari",
  "DevCon (WDK komut satiri)", "Microsoft",
  "Aygit listeleme/devre disi birakma (pnputil'in eski ustasi).",
  "https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/devcon",
  lisans="UCRETSIZ (WDK)")

S("usbtreeview", "19_Surucu_Araclari",
  "USB Device Tree Viewer", "Uwe Sieber",
  "USB agacini, port gucunu, VID/PID'leri ve descriptor'lari gosterir.",
  "https://www.uwe-sieber.de/usbtreeview_e.html",
  lisans="UCRETSIZ")

S("autoruns", "19_Surucu_Araclari",
  "Sysinternals Autoruns", "Microsoft",
  "Surucu/otomatik baslangic temizligi; bozuk surucu yukleyicilerini bul.",
  "https://learn.microsoft.com/en-us/sysinternals/downloads/autoruns",
  lisans="UCRETSIZ")

S("process_monitor", "19_Surucu_Araclari",
  "Process Monitor (ProcMon)", "Microsoft",
  "Surucu kurulumu sirasinda dosya/registry hatalarini izle.",
  "https://learn.microsoft.com/en-us/sysinternals/downloads/procmon")

S("sigcheck", "19_Surucu_Araclari",
  "Sigcheck (imza dogrulama)", "Microsoft",
  "Toplu Authenticode imza kontrolu.",
  "https://learn.microsoft.com/en-us/sysinternals/downloads/sigcheck")

S("dsim_hub", "19_Surucu_Araclari",
  "Windows ADK / DISM araclari", "Microsoft",
  "WinPE olusturma, surucu gomme, offline bakim.",
  "https://learn.microsoft.com/en-us/windows-hardware/get-started/adk-install")

# ======================================================================
# 20  LINUX
# ======================================================================
S("linux_firmware", "20_Linux_Firmware",
  "linux-firmware (kernel.org resmi)", "Linux Kernel Ekibi",
  "Tum Wi-Fi/GPU/ses/NIC firmware blob'lari; paket yoneticisi kaynagi.",
  "https://gitlab.com/kernel-firmware/linux-firmware",
  lisans="ACIK (cesitli yeniden-dagitilabilir)", oncelik="zorunlu",
  EK={"not": "Debian/Ubuntu: firmware-linux; Fedora: linux-firmware; Arch: linux-firmware. Firmware surucu DEGILDIR."})

S("fwupd_lvfs", "20_Linux_Firmware",
  "fwupd + LVFS (donanim firmware guncelleme)", "fwupd projesi / Linux Vendor Firmware Service",
  "UEFI/SSD/dock/TPM firmware'ini Linux icinden gunceller (firmware, surucu degil).",
  "https://fwupd.org/",
  lisans="ACIK KAYNAK (LGPL)", oncelik="onerilen",
  EK={"not": "Komutlar: fwupdmgr get-devices / get-updates / update."})

S("nvidia_linux", "20_Linux_Firmware",
  "NVIDIA Linux suruculeri (proprietary)", "NVIDIA",
  "GeForce/RTX icin .run ve dagitim paketleri; Secure Boot'ta MOK kaydi gerekir.",
  "https://www.nvidia.com/en-us/drivers/unix/",
  oncelik="zorunlu", dogrulama="resmi-hub",
  EK={"not": "Mint/Ubuntu: Surucu Yoneticisi; Fedora: akmod-nvidia (RPM Fusion); Arch: nvidia-dkms."})

S("amd_linux", "20_Linux_Firmware",
  "AMD Linux (amdgpu + AMDGPU-PRO)", "AMD",
  "Radeon kernel surucusu (amdgpu) + ROCm/AMDGPU-PRO gerekirse.",
  "https://www.amd.com/en/support/linux-drivers")

S("intel_linux", "20_Linux_Firmware",
  "Intel Linux grafik + Wi-Fi", "Intel",
  "Mesa (i915/xe), iwlwifi; cekirdege gomulu, firmware linux-firmware'den.",
  "https://www.intel.com/content/www/us/en/support/articles/000005520/graphics.html")

S("firmware_guncelle", "20_Linux_Firmware",
  "Linux firmware yukleme (yerel betik)", "Paket",
  "firmware-linux paketini + eksik firmware'i lib/firmware'a dogrular.",
  "linux-firmware-yukle",
  yontem="yerel", oncelik="onerilen", lisans="ACIK KAYNAK")

S("linux_printer", "20_Linux_Firmware",
  "Linux yazici suruculeri (CUPS, HPLIP, Gutenprint)", "Topluluk",
  "HP icin hplip, genel icin gutenprint/cups-filters.",
  "https://developers.hp.com/hp-linux-imaging-and-printing",
  lisans="ACIK KAYNAK")

S("linux_gamepad", "20_Linux_Firmware",
  "Linux oyun kolu (xpadneo, xone, ds4/ds5)", "Topluluk",
  "Xbox/PS kollari icin cekirdek modulleri ve araclar.",
  "https://github.com/atar-axis/xpadneo",
  yontem="github", github_repo="atar-axis/xpadneo",
  lisans="ACIK KAYNAK",
  EK={"not": "xpadneo Xbox BT kolu, xone Xbox One/Series, hid-playstation PS5 icin."})

S("linux_tablet", "20_Linux_Firmware",
  "Linux tablet surucusu (OpenTabletDriver)", "OpenTabletDriver",
  "Wacom/Huion/XP-Pen icin Linux'ta evrensel surucu.",
  "https://opentabletdriver.net/",
  lisans="ACIK KAYNAK")

S("linux_steam", "20_Linux_Firmware",
  "Steam / Proton / MangoHud / gamemode (oyun katmani)", "Valve / topluluk",
  "Windows oyunlarini Linux'ta calistirma; anti-cheat'li oyunlar (Valorant/LoL) CALISMAZ.",
  "https://github.com/ValveSoftware/Proton",
  lisans="ACIK KAYNAK")

S("linux_nas_client", "20_Linux_Firmware",
  "Linux NAS/ag istemcisi (SMB/NFS)", "Topluluk",
  "cifs-utils, nfs-common; NAS erisimi.",
  "https://wiki.archlinux.org/title/Samba")

S("linux_secureboot_mok", "20_Linux_Firmware",
  "Secure Boot MOK kaydi (NVIDIA/akmod)", "Topluluk",
  "Secure Boot acikken imzasiz kernel modulu reddedilir; MOK ile anahtar kaydi yapilir.",
  "https://wiki.ubuntu.com/UEFI/SecureBoot",
  lisans="ACIK KAYNAK")

S("linux_winusb", "20_Linux_Firmware",
  "Linux'ta Windows surucusu calistirma (Wine/VM/USB passthrough)", "Topluluk",
  "Windows'a ozel bir aygit Linux'ta calismiyorsa: wine, KVM + USB passthrough veya cift boot.",
  "https://www.winehq.org/",
  lisans="ACIK KAYNAK",
  uyari="Kernel surucusu gerektiren aygitlar Wine ile calismaz; cozum VM/passthrough veya Windows.")

# ======================================================================
# 21  BIOS / UEFI / FIRMWARE
# ======================================================================
S("bios_msi", "21_BIOS_UEFI_Firmware",
  "MSI BIOS (B550 GAMING GEN3 / MS-7B86)", "MSI",
  "Bu kasa icin en guncel kararli BIOS ornegi 7B86vPB4 (2026-08-21); M-FLASH ile.",
  "https://www.msi.com/Motherboard/B550-GAMING-GEN3/support#bios",
  oncelik="zorunlu", dogrulama="resmi-sayfa",
  uyari="Yanlis anakart BIOS'u anakarti brick eder. Modeli CPU-Z ile dogrula.")

S("bios_asus", "21_BIOS_UEFI_Firmware",
  "ASUS BIOS / EZ Flash", "ASUS",
  "ASUS anakart BIOS guncellemeleri (EZ Flash 3).",
  "https://www.asus.com/tr/support/download-center/")

S("bios_gigabyte", "21_BIOS_UEFI_Firmware",
  "Gigabyte BIOS / Q-Flash", "Gigabyte",
  "Gigabyte/AORUS anakart BIOS (revizyon numarasina dikkat).",
  "https://www.gigabyte.com/tr/Support")

S("bios_asrock", "21_BIOS_UEFI_Firmware",
  "ASRock BIOS / Instant Flash", "ASRock",
  "ASRock anakart BIOS.",
  "https://www.asrock.com/support/index.tr.asp")

S("bios_intel_microcode", "21_BIOS_UEFI_Firmware",
  "Intel islemci mikrokod / guvenlik yamalari", "Intel",
  "Spectre/Meltdown ve sonrasi mikrokod guncellemeleri (BIOS veya isletim sistemi uzerinden).",
  "https://www.intel.com/content/www/us/en/developer/topic-technology/software-security-guidance/processors-affected-consolidated-product-cpu-model.html",
  lisans="MICROSOFT/INTEL")

S("amd_microcode", "21_BIOS_UEFI_Firmware",
  "AMD islemci mikrokod / AGESA", "AMD",
  "AGESA guncellemeleri BIOS ile gelir; chipset surucusuyle karistirilmamali.",
  "https://www.amd.com/en/support/download/drivers.html")

S("bios_lenovo", "21_BIOS_UEFI_Firmware",
  "Lenovo BIOS (ThinkPad/ThinkCentre)", "Lenovo",
  "Lenovo System Update veya BIOS Update Utility.",
  "https://pcsupport.lenovo.com/tr/tr/")

S("bios_hp", "21_BIOS_UEFI_Firmware",
  "HP BIOS (HP Notebook/Desktop)", "HP",
  "HP Support Assistant veya BIOS Update Utility.",
  "https://support.hp.com/tr-tr/drivers")

S("bios_dell", "21_BIOS_UEFI_Firmware",
  "Dell BIOS (Latitude/XPS/Optiplex)", "Dell",
  "Dell Command Update; BIOS .exe veya faturali .cab.",
  "https://www.dell.com/support/home/tr-tr?app=drivers")

S("bios_apple", "21_BIOS_UEFI_Firmware",
  "Apple firmware / Boot Camp (EFI)", "Apple",
  "Mac'lerde firmware macOS guncellemesiyle gelir; Boot Camp Windows tarafinda ayri kurulum yok.",
  "https://support.apple.com/en-us/102465")

S("tpm_kontrol", "21_BIOS_UEFI_Firmware",
  "TPM 1.2/2.0 & Secure Boot durumu (yerel)", "Paket",
  "Windows 11 ve Valorant icin fTPM 2.0 + Secure Boot acik olmali; bu arac durumu gosterir.",
  "tpm-durum",
  yontem="yerel", lisans="ACIK KAYNAK", oncelik="onerilen",
  EK={"not": "TPM yoksa BIOS'ta 'AMD fTPM switch' / 'Intel PTT' acilir."})

S("fwupd_linux_bios", "21_BIOS_UEFI_Firmware",
  "Linux'tan BIOS guncelleme (fwupd)", "fwupd",
  "LVFS destekli anakart/laptop BIOS'unu Linux icinden gunceller.",
  "https://fwupd.org/lvfs/devices/",
  lisans="ACIK KAYNAK")

# ======================================================================
# 22  EVRENSEL ARACLAR
# ======================================================================
S("windows_update", "22_Evrensel_Araclar",
  "Windows Update - Istege Bagli Suruculer", "Microsoft",
  "Ayarlar > Windows Update > Gelismis > Istege bagli guncellemeler: WHQL suruculer.",
  "ms-settings:windowsupdate-optionalupdates",
  yontem="yerel", lisans="YERLESIK", oncelik="onerilen",
  EK={"not": "Once bunu dene; en guvenli surucu kaynagi Microsoft imzali WHQL paketleridir."})

S("windows_update_ps", "22_Evrensel_Araclar",
  "Windows Update surucu aramasini zorla (yerel)", "Paket",
  "PSWindowsUpdate modulu olmadan COM ile 'surucu guncellemelerini' tarar.",
  "wu-surucu-tara",
  yontem="yerel", lisans="ACIK KAYNAK")

S("oem_assistant_hub", "22_Evrensel_Araclar",
  "Uretici asistanlari (Dell/Lenovo/HP/ASUS/MSI)", "OEM",
  "Marka modeline gore toplu surucu guncellemesi (tek tek aramaktan hizli).",
  "oem-asistan",
  yontem="yerel", lisans="UCRETSIZ", oncelik="onerilen",
  EK={"not": "Kurumsal ortamda gereksiz yazilim kurar; 'sadece surucu' secenegini kullan."})

S("snappy_evrensel", "22_Evrensel_Araclar",
  "SDIO (tum Windows surucu evreni)", "Glenn Delahoy",
  "Cevrimici/cevrimdisi tek arac; XP'den 11'e tum Windows suruculerini eslestirir.",
  "https://www.glenn.delahoy.com/snappy-driver-installer-origin/",
  lisans="ACIK KAYNAK", oncelik="onerilen",
  EK={"not": "06_SDIO_Offline klasorundeki surum ayni araci calistirir."})

S("driver_store_temizle", "22_Evrensel_Araclar",
  "Surucu deposu temizligi (yerel betik)", "Paket",
  "pnputil ile kullanilmayan eski surucu paketlerini listeler/siler; disk alani acar.",
  "surucu-depo-temizle",
  yontem="yerel", lisans="ACIK KAYNAK")

S("sistem_geri_yukleme", "22_Evrensel_Araclar",
  "Surucu kurulumu oncesi geri yukleme noktasi (yerel)", "Paket",
  "Her kurulumdan once 'Surucu_Oncesi_<saat>' noktasi alir; bozulursa tek tikla geri donulur.",
  "geri-yukleme-noktasi",
  yontem="yerel", lisans="ACIK KAYNAK", oncelik="zorunlu")

S("ag_kesif", "22_Evrensel_Araclar",
  "Ag/internet hizli teshis (yerel)", "Paket",
  "Surucu yok mu, DNS mi, kablo mu? Tek tikla katman katman olcer.",
  "ag-teshis",
  yontem="yerel", lisans="ACIK KAYNAK")

S("windows_yeniden_baslat_gerekli", "22_Evrensel_Araclar",
  "Bekleyen yeniden baslatma denetimi (yerel)", "Paket",
  "Surucu kurulumundan sonra yeniden baslatmanin gercekten gerekip gerekmedigini ve pending islemleri gosterir.",
  "bekleyen-islemler",
  yontem="yerel", lisans="ACIK KAYNAK")

# ======================================================================
# ARTIKLAR (kapsam disi / bilerek yok)
# ======================================================================
# ======================================================================
# 23  OYUN / PROGRAM GEREKSINIMLERI  (runtime; "dll eksik" hatalarinin ilaci)
# ======================================================================
S("directx_june2010", "23_Oyun_Program_Gereksinimleri",
  "DirectX End-User Runtime (June 2010, 9.29.1974.1)", "Microsoft",
  "DX9/10/11 oyunlari icin eksik d3dx9_*.dll, xinput1_3, d3dcompiler_* dosyalarini kurar. Windows 10/11'de DirectX 12 hazir gelir ama 2010 runtime GELMEZ.",
  "https://download.microsoft.com/download/8/4/a/84a35bf1-dafe-4ae8-82af-ad2ae20b6b14/directx_Jun2010_redist.exe",
  yontem="direct", oncelik="zorunlu", dogrulama="resmi-cdn",
  EK={"sessiz": "/Q /T:%TEMP%\\DX && %TEMP%\\DX\\DXSETUP.exe /silent",
      "not": "95.6 MB. Kurulumdan sonra DXSETUP.exe /silent. Steam oyunlarinin cogu bunu ister."})

S("vcredist_all", "23_Oyun_Program_Gereksinimleri",
  "Visual C++ Redistributable 2015-2022 (x64 + x86)", "Microsoft",
  "MSVCP140.dll / VCRUNTIME140.dll hatalarinin tek cozumu; neredeyse her oyun ve program bunu kullanir. x86 ve x64 AYRI kurulur.",
  "https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist",
  yontem="page", oncelik="zorunlu", dogrulama="resmi-sayfa",
  EK={"not": "Ayni sayfada x86 ve x64 baglantilari var; IKISINI de kur. Paket ayrica Programlar\\Kurulumlar icinde hazir olabilir."})

S("vcredist_legacy", "23_Oyun_Program_Gereksinimleri",
  "Visual C++ 2005 / 2008 / 2010 / 2012 / 2013 Redistributable", "Microsoft",
  "Eski oyunlar (2005-2014 arasi) kendi yilinin runtime'ini ister; 2015-2022 paketi bunlari KAPSAMAZ.",
  "https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist",
  yontem="page", oncelik="onerilen", dogrulama="resmi-sayfa",
  EK={"not": "Sayfanin altindaki 'Other versions' bolumu. Steam bir oyunda 'MSVCR100.dll eksik' diyorsa buradan 2010 x86 gelir."})

S("dotnet_runtime", "23_Oyun_Program_Gereksinimleri",
  ".NET Desktop Runtime 8 + 9 (x64 + x86)", "Microsoft",
  "Modern uygulamalar ve bazi oyun araclari icin; Windows 11'de .NET 4.8 yerlesik, 8/9 DEGIL.",
  "https://dotnet.microsoft.com/en-us/download/dotnet",
  yontem="page", oncelik="onerilen", dogrulama="resmi-sayfa",
  EK={"not": "Her surum icin 'Desktop Runtime' (ASP.NET degil) x64 ve x86 indir."})

S("dotnet_framework", "23_Oyun_Program_Gereksinimleri",
  ".NET Framework 4.8.1 (Windows 7/8.1 icin)", "Microsoft",
  "Windows 10/11'de 4.8 yerlesik; Windows 7/8.1 kurulumunda bircok program bunu ister.",
  "https://dotnet.microsoft.com/en-us/download/dotnet-framework/net481",
  yontem="page", oncelik="onerilen", dogrulama="resmi-sayfa")

S("vulkan_runtime", "23_Oyun_Program_Gereksinimleri",
  "Vulkan Runtime (LunarG)", "LunarG / Khronos",
  "Vulkan kullanan oyunlar/emulatorler (RPCS3, DXVK, bazi Unity oyunlari) icin. Windows'ta yalnizca GPU surucusu yetmez: vulkan-1.dll gerekir.",
  "https://vulkan.lunarg.com/sdk/home#windows",
  yontem="page", oncelik="onerilen", dogrulama="resmi-sayfa", lisans="ACIK KAYNAK",
  EK={"not": "SDK degil 'Runtime' bileşenini indir. NVIDIA/AMD surucusu bazen kendi Vulkan runtime'ini getirir; o zaman gerek olmayabilir."})

S("openal", "23_Oyun_Program_Gereksinimleri",
  "OpenAL 1.1 (Creative)", "Creative Technology",
  "Eski oyunlarda (Quake, Unreal, bazi Source oyunlari) 3D ses icin. 'OpenAL32.dll eksik' hatasinin cozumu.",
  "https://www.openal.org/downloads/",
  yontem="page", oncelik="istege_bagli", dogrulama="resmi-sayfa")

S("physx", "23_Oyun_Program_Gereksinimleri",
  "NVIDIA PhysX System Software", "NVIDIA",
  "PhysX kullanan eski oyunlar (Batman, Borderlands 2, Mirror's Edge) icin. GPU surucusunden AYRI pakettir.",
  "https://www.nvidia.com/en-us/drivers/physx/physx-9-21-0713-driver/",
  yontem="page", oncelik="istege_bagli", dogrulama="resmi-sayfa",
  EK={"not": "Yalnizca NVIDIA ekran karti gerekmez; PhysX CPU'da da calisir, paket her sistemde kurulabilir."})

S("java_runtime", "23_Oyun_Program_Gereksinimleri",
  "Java Runtime (Eclipse Temurin JRE 21)", "Eclipse Adoptium",
  "Minecraft Java Edition ve Java tabanli kurumsal programlar.",
  "https://adoptium.net/tr/temurin/releases/?version=21&os=windows&arch=x64&package=jre",
  yontem="page", oncelik="istege_bagli", dogrulama="resmi-sayfa", lisans="ACIK KAYNAK",
  EK={"not": "Oracle Java degil Temurin: ucretsiz, lisans sorunu yok. Minecraft kendi Java'sini getirebilir."})

S("webview2", "23_Oyun_Program_Gereksinimleri",
  "Microsoft Edge WebView2 Runtime", "Microsoft",
  "Xbox uygulamasi, Steam overlay bazi pencereleri, EA/Ubisoft launcherlari WebView2 ister. Windows 11'de var, temiz Windows 10'da YOK olabilir.",
  "https://developer.microsoft.com/en-us/microsoft-edge/webview2/",
  yontem="page", oncelik="onerilen", dogrulama="resmi-sayfa",
  EK={"not": "'Evergreen Standalone Installer' (x64) indir."})

S("xna_framework", "23_Oyun_Program_Gereksinimleri",
  "XNA Framework Redistributable 4.0", "Microsoft",
  "Terraria, Stardew Valley gibi XNA oyunlarinin eski surumleri icin.",
  "https://www.microsoft.com/en-us/download/details.aspx?id=20914",
  yontem="page", oncelik="istege_bagli", dogrulama="resmi-sayfa")

S("media_feature_pack", "23_Oyun_Program_Gereksinimleri",
  "Media Feature Pack (Windows N surumleri)", "Microsoft",
  "Windows 10/11 'N' surumlerinde Media Player/medya bilesenleri yoktur; bazi oyunlar ve video oynaticilar calismaz.",
  "https://support.microsoft.com/en-us/topic/media-feature-pack-list-for-windows-n-editions-c1c6ff34-d74b-4b7a-850c-cbd6b8e9e0a2",
  yontem="page", oncelik="ozel", dogrulama="resmi-sayfa",
  EK={"not": "Yalnizca Windows N surumu kullaniyorsan gerekir (winver ile kontrol et)."})

S("xbox_support", "23_Oyun_Program_Gereksinimleri",
  "Xbox / Gaming Services (Microsoft Store)", "Microsoft",
  "Game Pass, Xbox uygulamasi ve bazi oyunlarin lisans servisi. Bozulursa oyunlar acilmaz.",
  "gaming-services-onar",
  yontem="yerel", oncelik="istege_bagli", dogrulama="resmi-hub", lisans="YERLESIK",
  EK={"not": "Arac Xbox/Gaming Services paket durumunu gosterir; onarim Microsoft Store uzerinden yapilir (kendisi indirmez)."})

S("steam_runtime", "23_Oyun_Program_Gereksinimleri",
  "Steam / Steamworks ortak bilesenleri", "Valve",
  "Steam oyunlarinin buyuk kismi Steamworks ve Steam runtime (SteamLinuxRuntime) ister.",
  "https://store.steampowered.com/about/",
  yontem="page", oncelik="onerilen", dogrulama="resmi-sayfa")

S("easyanticheat_eac", "23_Oyun_Program_Gereksinimleri",
  "Easy Anti-Cheat / BattlEye servisleri", "Epic / BattlEye",
  "Cok oyunculu oyunlarin anti-hile servisi; oyunla birlikte gelir ama bazen 'servis kurulamadi' hatasi verir.",
  "https://www.easy.ac/en-us/support/",
  yontem="page", oncelik="ozel", dogrulama="resmi-sayfa",
  EK={"not": "KURULUMU OYUNUN KENDISI yapar; buradan yalnizca destek/sorun giderme. Elle kurcalamak oyunu bozar."})

S("dotnet_legacy_35", "23_Oyun_Program_Gereksinimleri",
  ".NET Framework 3.5 (Windows Ozellikleri)", "Microsoft",
  "Eski programlar ve bazi kurulum sihirbazlari 3.5 ister; Windows 10/11'de kapali gelir.",
  "netfx3-ac",
  yontem="yerel", oncelik="onerilen", dogrulama="resmi-hub", lisans="YERLESIK",
  EK={"not": "Arac NetFx3 durumunu olcer; kapaliysa DISM ile acmayi ONCE SORAR (yonetici gerekir, internet ister)."})

ARTIKLAR = [
    {"ad": "KMS / crack / aktivasyon araclari", "neden": "Yasadisi; Windows lisansi gerekir. Kisayol: gecerli dijital lisans veya kurumsal lisans."},
    {"ad": "3. parti 'suruсu paketi' siteleri (driverpak, driverpack uzerine kurulu reklam paketleri)", "neden": "Reklam/zararli yazilim riski. Resmi uretici + SDIO + Update Catalog yeterli."},
    {"ad": "Hile/anti-cheat atlatma araclari, kernel cheat", "neden": "Ban ve guvenlik riski; yasal degil."},
    {"ad": "Uretici tarafindan dagitilmayan Windows surumleri (Ghost/Superlite) icin ozel surucu", "neden": "Bu surumler Windows Update/surucu servislerini kapatabilir; cozum resmi ISO + manuel surucu."},
    {"ad": "Modifiyeli/inzali GPU BIOS", "neden": "Karti brick edebilir, garanti disi birakir."},
    {"ad": "Rastgele 'AI driver updater' uygulamalari", "neden": "Yanlis surucu ve abonelik tuzagi; resmi kaynak yok."},
    {"ad": "Bootloader/Secure Boot anahtari kiran araclar (osoyoo, ventoy mod vb.)", "neden": "Guvenlik zincirini bozar; yalnizca acik onay + geri donus planiyla."},
    {"ad": "Uretici hesabi/abonelik isteyen 'bulut surucu' hizmetleri", "neden": "Cevrimdisi kurtarma icin ise yaramaz."},
]

# ======================================================================
# CIKTI
# ======================================================================

def main():
    out = {
        "schema": "surucu-ekosistemi/v1",
        "surum": SURUM,
        "dogrulama_tarihi": TARIH,
        "kapsam": {
            "isletim_sistemleri": ["Windows 7", "Windows 8.1", "Windows 10", "Windows 11", "Windows Server 2016+", "Linux", "Windows on ARM"],
            "uretim_yillari": "2006-2026 (17_Eski_Donanim bolumune bakin)",
            "mimariler": ["x86", "x64", "arm64"],
            "kanallar": ["kablo/PCIe", "USB", "Bluetooth", "Thunderbolt/USB4", "Ag (NAS/VM)"],
        },
        "kurallar": [
            "Her surucu kurulumundan ONCE geri yukleme noktasi alinir (22_/geri-yukleme-noktasi).",
            "Dosya indirilir, SHA-256 verildiyse dogrulanir; EXE/MSI ise Authenticode imzasi kontrol edilir.",
            "Imza gecersizse KURULMAZ; '.REDDEDILDI' olarak saklanir.",
            "Suruculer pnputil /add-driver ... /install ile kurulur; INF olmayan kurucular kendi sessiz parametreleriyle calisir.",
            "Kurulumdan sonra Aygit Yoneticisi'nde kalan '!' aygitlar raporlanir; 'basarili' yalnizca aygit gercekten calisiyorsa yazilir.",
            "Kaynaklar YALNIZCA uretici resmi siteleri / resmi GitHub depolaridir; ayna siteler listelenmez.",
        ],
        "kategoriler": [
            {"id": k[0], "ad": k[1], "aciklama": k[2], "notlar": k[3],
             "kapsam_notu": KATEGORI_KAPSAM_NOTU.get(k[0], ""),
             "kesif": KESIF.get(k[0], "")} for k in KATEGORILER
        ],
        "kapsam_matrisi": [
            {"donanim_sinifi": m[0], "ornek_hwid": m[1], "kategoriler": m[2], "nasil_kapaniyor": m[3]}
            for m in KAPSAM_MATRISI
        ],
        "suruculer": KAYITLAR,
        "artiklar": ARTIKLAR,
        "istatistik": {
            "kategori": len(KATEGORILER),
            "kayit": len(KAYITLAR),
            "dogrudan_indirilen": sum(1 for r in KAYITLAR if r["yontem"] == "direct"),
            "github_ile": sum(1 for r in KAYITLAR if r["yontem"] == "github"),
            "sha256_kilidi": sum(1 for r in KAYITLAR if r.get("sha256")),
            "kapsam_sinifi": len(KAPSAM_MATRISI),
        },
    }
    bu = os.path.dirname(os.path.abspath(__file__))
    hedef = os.path.join(bu, "..", "sablon", "Suruculer", "suruculer.json")
    hedef = os.path.normpath(hedef)
    with open(hedef, "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("yazildi:", hedef)
    print("kategori:", len(KATEGORILER), "kayit:", len(KAYITLAR))




# ======================================================================
# KAPSAM MATRISI  -  "hangi donanim sinifi hangi kategoriyle kapaniyor"
# ======================================================================
KAPSAM_MATRISI = [
    ("Ekran karti (PCI 0x03)", "PCI\\VEN_10DE&DEV_...", ["03_Ekran_Karti", "17_Eski_Donanim", "09_Tasinabilir_El_Konsollari", "18_Arm_Windows"], "NVIDIA/AMD/Intel + eski kart + el konsolu APU + ARM Adreno"),
    ("Ses (PCI/USB 0x04)", "PCI\\VEN_10EC&DEV_0B00", ["04_Ses_Bluetooth", "01_Chipset", "20_Linux_Firmware"], "Realtek/Intel/VIA/C-Media + HDMI ses + Linux"),
    ("Ag (PCI 0x02, USB VID/PID)", "PCI\\VEN_10EC&DEV_8168", ["02_LAN_WiFi", "15_Ag_Depolama_NAS", "09_Tasinabilir_El_Konsollari", "18_Arm_Windows", "20_Linux_Firmware"], "Realtek/Intel/MediaTek/Qualcomm + 10G/25G + el konsolu + ARM + Linux"),
    ("Kablosuz + Bluetooth (USB/SDIO)", "USB\\VID_8087&PID_0026", ["02_LAN_WiFi", "04_Ses_Bluetooth", "13_CevreBirimi_Oyun"], "Intel/Realtek/MediaTek/Qualcomm + BT ses profili + BT kol"),
    ("Depolama denetleyici (SATA/NVMe/RAID)", "PCI\\VEN_8086&DEV_9A0B", ["05_RST_VMD", "01_Chipset", "15_Ag_Depolama_NAS", "17_Eski_Donanim"], "Intel RST/VMD, AMD RAID, ASMedia/JMicron/Marvell, HBA"),
    ("Yonga seti / ME / Serial IO", "PCI\\VEN_8086&DEV_...", ["01_Chipset", "07_MSI_B550_BIOS", "10_OEM_Laptop_Marka"], "Intel INF/ME/SerialIO + AMD chipset + OEM"),
    ("USB denetleyici (xHCI)", "PCI\\VEN_1B21&DEV_2142", ["16_USB_Thunderbolt_Kart_Okuyucu", "01_Chipset", "17_Eski_Donanim"], "ASMedia/VIA/Renesas + yerlesik xHCI + eski kartlar"),
    ("Thunderbolt / USB4", "PCI\\VEN_8086&DEV_1137", ["16_USB_Thunderbolt_Kart_Okuyucu", "21_BIOS_UEFI_Firmware"], "Intel TB DCH + BIOS Security Level + DisplayLink"),
    ("Kart okuyucu (SD/microSD)", "PCI\\VEN_10EC&DEV_5250", ["16_USB_Thunderbolt_Kart_Okuyucu", "09_Tasinabilir_El_Konsollari"], "Realtek/Genesys + Steam Deck BayHub"),
    ("Yazici (USB/IPP/WSD)", "USB\\CLASS_07", ["14_Yazici_Tarayici", "02_LAN_WiFi"], "Marka yazicilar + ag yazicisi + POS + 3D"),
    ("Tarayici (WIA eSCL)", "USB\\VID_04A9&PID_...", ["14_Yazici_Tarayici"], "Canon/Epson/HP/Brother tarama bilesenleri"),
    ("Klavye/fare (HID)", "USB\\CLASS_03", ["13_CevreBirimi_Oyun", "16_USB_Thunderbolt_Kart_Okuyucu"], "Yerlesik HID + marka araclari + USB filtreleme"),
    ("Oyun kolu / direksiyon (HID)", "USB\\VID_054C&PID_0CE6", ["13_CevreBirimi_Oyun", "20_Linux_Firmware"], "DS4/DualSense/Xbox/PS3 + ViGEm/HidHide + Linux xpadneo/xone"),
    ("Tablet (Wacom/Huion/XP-Pen)", "USB\\VID_056A&PID_...", ["13_CevreBirimi_Oyun", "20_Linux_Firmware"], "OpenTabletDriver (Windows + Linux) veya uretici surucusu"),
    ("Ses aygitlari (kulaklik/USB DAC)", "USB\\CLASS_01", ["04_Ses_Bluetooth", "13_CevreBirimi_Oyun"], "USB Audio Class + marka araclari (iCUE/G HUB) + VB-Audio"),
    ("Kamera / webcam (UVC)", "USB\\CLASS_0E", ["16_USB_Thunderbolt_Kart_Okuyucu", "10_OEM_Laptop_Marka"], "UVC surucusuz calisir; ozel modlar icin OEM yazilimi"),
    ("Parmak izi / IR kamera (biyometri)", "USB\\VID_06CB&PID_...", ["10_OEM_Laptop_Marka", "19_Surucu_Araclari"], "OEM'e ozel (Synaptics/Goodix/ELAN) - marka sayfasi"),
    ("Dokunmatik panel / dokunmatik ekran", "HID\\VEN_04F3", ["10_OEM_Laptop_Marka", "01_Chipset", "09_Tasinabilir_El_Konsollari"], "ELAN/Synaptics/Goodix - OEM + Intel Serial IO"),
    ("Pil / guc yonetimi (ACPI)", "ACPI\\PNP0C0A", ["10_OEM_Laptop_Marka", "01_Chipset"], "Microsoft ACPI + OEM guc surucusu"),
    ("Fan / termal / RGB", "ACPI\\PNP0C0B", ["13_CevreBirimi_Oyun", "20_Linux_Firmware"], "FanControl, OpenRGB, LibreHardwareMonitor, CoolerControl"),
    ("Sanal makine aygitlari", "PCI\\VEN_1AF4&DEV_1001", ["12_Sanal_Makine"], "virtio-win, VMware Tools, VirtualBox GA, Hyper-V"),
    ("El konsolu (Steam Deck/ROG/Legion/Claw)", "ACPI\\VEN_...", ["09_Tasinabilir_El_Konsollari", "03_Ekran_Karti", "13_CevreBirimi_Oyun"], "Valve/ASUS/Lenovo/MSI paketleri + Handheld Companion"),
    ("Apple Mac (Intel) donanimi", "PCI\\VEN_106B", ["11_Apple_BootCamp", "10_OEM_Laptop_Marka"], "Boot Camp Windows Support Software"),
    ("ARM64 laptop (Snapdragon X)", "ACPI\\QCOM...", ["18_Arm_Windows", "10_OEM_Laptop_Marka", "21_BIOS_UEFI_Firmware"], "Qualcomm UGD + OEM (Lenovo/HP/Dell/Samsung/Surface)"),
    ("NAS / ag depolama istemcisi", "SMB/NFS", ["15_Ag_Depolama_NAS", "20_Linux_Firmware"], "Synology/QNAP/TrueNAS istemcileri + SMB"),
    ("Kurumsal NIC / HBA", "PCI\\VEN_15B3&DEV_1017", ["15_Ag_Depolama_NAS"], "Mellanox/Broadcom/Intel/LSI/Adaptec/HighPoint"),
    ("BIOS / UEFI / TPM / Secure Boot", "UEFI", ["21_BIOS_UEFI_Firmware", "07_MSI_B550_BIOS", "22_Evrensel_Araclar"], "Anakart OEM BIOS + fwupd/LVFS + TPM arac"),
    ("Linux firmware/surucu", "her sinif", ["20_Linux_Firmware", "12_Sanal_Makine"], "linux-firmware, fwupd, NVIDIA/AMD, xpadneo, CUPS"),
    ("Oyun/program runtime (DirectX, VC++, .NET, Vulkan)", "YAZILIM - HWID yok", ["23_Oyun_Program_Gereksinimleri", "03_Ekran_Karti", "04_Ses_Bluetooth"], "DirectX June 2010 + tum VC++ yillari + .NET 3.5/4.8/8/9 + Vulkan + OpenAL + PhysX + Java + WebView2 + XNA + Media Feature Pack"),
    ("Bilinmeyen / emin olunamayan aygit", "HERHANGI", ["19_Surucu_Araclari", "22_Evrensel_Araclar", "06_SDIO_Offline"], "HWID -> Update Catalog, SDIO, OEM asistani, surucu deposu"),
]


# ======================================================================
# KESIF  -  "bu kategori hangi aygitlar icin?" (HWID/sinif kurali)
# akilli kurulum bu kurallari kullanarak makineye hangi kategorinin
# gerektigini tespit eder; kesif bos ise kategori "elle secilir" sayilir.
# ======================================================================
KESIF = {
 "00_Bu_PC_Yedek": "Her makine: format oncesi pnputil /export-driver ile bu PC'nin kendi 3. parti surucu yedegi (en guvenli kaynak)",
 "01_Chipset": "PCI VEN_1022/8086 sinif 0x0600 (ISA koprusu) veya ACPI PNP0A08; Intel ME: PCI VEN_8086 sinif 0x0780; SerialIO: PCI VEN_8086 sinif 0x0C80",
 "02_LAN_WiFi": "PCI sinif 0x0200 (Ethernet) / 0x0280 (Wi-Fi); USB VID_0BDA/8087/0CF3/148F/0E8D sinif 0xE0/0xFF; SDIO",
 "03_Ekran_Karti": "PCI sinif 0x0300 (VGA) / 0x0302 (3D) / 0x0380 (Display)",
 "04_Ses_Bluetooth": "PCI sinif 0x0403 (HD Audio) veya USB sinif 0x01; BT: USB VID_8087/0A12/0BDA sinif 0xE0",
 "05_RST_VMD": "PCI sinif 0x0104 (RAID) / 0x0106 (SATA) / 0x0108 (NVMe); VEN_8086 DEV_9A0B/467F",
 "06_SDIO_Offline": "Kalan '!' aygitin HWID'sini SDIO'ya ver (son care)",
 "07_MSI_B550_BIOS": "Win32_BaseBoard.Product = 'B550 GAMING GEN3' veya 'MS-7B86'",
 "08_MSI_B550_Cevrimdisi_Suruculer": "Ayni taban + internet yok",
 "09_Tasinabilir_El_Konsollari": "Win32_ComputerSystem.Model icinde Steam Deck / ROG Ally / Legion Go / Claw / AYANEO / GPD / ONEXPLAYER",
 "10_OEM_Laptop_Marka": "Win32_ComputerSystem.Manufacturer (Lenovo/HP/Dell/ASUSTeK/Acer/MSI/Samsung/LG/HUAWEI/Monster/Casper)",
 "11_Apple_BootCamp": "Win32_ComputerSystem.Manufacturer = 'Apple Inc.' ve Intel islemci",
 "12_Sanal_Makine": "Model VirtualBox / VMware / Virtual Machine veya BIOS Hyper-V / QEMU",
 "13_CevreBirimi_Oyun": "HID sinif 0x03; VID_054C (Sony) 045E (Xbox) 046D (Logitech) 1532 (Razer) 056A (Wacom) 04F3 (ELAN)",
 "14_Yazici_Tarayici": "USB sinif 0x07 veya TCP 9100/631; WIA servisi",
 "15_Ag_Depolama_NAS": "PCI sinif 0x0200 (10G/25G: VEN_15B3/14E4/8086); HBA sinif 0x0107; UNC NAS paylasimi",
 "16_USB_Thunderbolt_Kart_Okuyucu": "PCI sinif 0x0C03 (USB) / 0x0880 (Thunderbolt); DisplayLink VID_17E9; sinif 0x08 (kart okuyucu)",
 "17_Eski_Donanim": "2015 oncesi BIOS/PCI revizyon veya Windows 7/8.1",
 "18_Arm_Windows": "PROCESSOR_ARCHITECTURE = ARM64",
 "19_Surucu_Araclari": "Her '!' aygit: HWID -> catalog.update.microsoft.com",
 "20_Linux_Firmware": "Linux: lspci / dmesg | grep -i firmware / fwupdmgr get-updates",
 "21_BIOS_UEFI_Firmware": "Win32_BIOS.SMBIOSBIOSVersion + Win32_BaseBoard.Product + Get-Tpm",
 "23_Oyun_Program_Gereksinimleri": "Her Windows masaustunde: DirectX June 2010 + VC++ 2015-2022 (x86+x64) zorunlu; .NET 3.5 kapaliysa acilir; Windows N ise Media Feature Pack; oyun/launcher 'dll eksik' diyorsa bu kategori",
 "22_Evrensel_Araclar": "Her durum: Windows Update istege bagli + OEM asistani + SDIO",
}


KATEGORI_KAPSAM_NOTU = {
    "00_Bu_PC_Yedek": "Bu klasor kayit degil cikti tutar: pnputil /export-driver sonucu INF/CAT/SYS. Ayni makineyi geri kurmak icin en guvenli kaynaktir.",
    "01_Chipset": "Intel (INF+ME+SerialIO) ve AMD (AM4/AM5/TRX) eksiksiz. OEM'e ozel chipset bilesenleri 10_ kategorisindedir.",
    "02_LAN_WiFi": "Yaygin 5 uretici + modem/tethering acil planlari var. Broadcom/Qualcomm eski kartlar icin surucu OEM'de; 19_ (Catalog) ile kapanir.",
    "03_Ekran_Karti": "NVIDIA/AMD/Intel'in guncel + eski + is istasyonu + APU surumleri var; DDU/NVCleanstall temiz kurulum araclari da listelendi.",
    "04_Ses_Bluetooth": "Realtek/Intel/VIA/C-Media/ASMedia + sanal ses (VB-Audio, EqualizerAPO). HDMI ses GPU surucusuyle gelir (03_).",
    "05_RST_VMD": "Intel RST/VMD, AMD RAIDXpert2, 3. parti SATA (ASMedia/JMicron/Marvell) ve SSD araclari var. NVMe icin ek surucu gerekmez (stornvme).",
    "23_Oyun_Program_Gereksinimleri": "Surucu degil RUNTIME katmani: format sonrasi 'oyun acilmiyor / dll eksik' hatalarinin kaynagi. Hepsi resmi Microsoft(NVIDIA/LunarG/Adoptium) imzali ve kumulatif.",
    "06_SDIO_Offline": "Uygulama + resmi torrent + changelog. SDIO'nun kendi paket havuzu (~77 GB) bu katalogun disindadir; 06 klasorunde calisir.",
    "07_MSI_B550_BIOS": "Bu kasa icin BIOS + M-FLASH + MSI genel merkez. Baska anakart icin 21_ kullanilir.",
    "08_MSI_B550_Cevrimdisi_Suruculer": "Cevrimdisi LAN/ses/chipset + indirici betik. Kendi kendine yeterlidir (internet yokken kurulur).",
    "09_Tasinabilir_El_Konsollari": "Steam Deck (LCD+OLED+Steam Machine), ROG Ally/Xbox Ally, Legion Go/Go S, Claw, Ayaneo, GPD, OneXPlayer + Handheld Companion.",
    "10_OEM_Laptop_Marka": "21 marka/hub + Clevo/Surface/System76. Model bazli eslesme ZORUNLU; 19_ (HWID) ile desteklenir.",
    "11_Apple_BootCamp": "Intel Mac icin resmi yol anlatildi; Apple Silicon icin Boot Camp YOKTUR (18_ ARM bolumune bakilir).",
    "12_Sanal_Makine": "virtio-win (ISO + guest tools), VMware Tools, VirtualBox GA, Hyper-V, QEMU agent, Parallels. Hypervisor'a ozel paketler tam.",
    "13_CevreBirimi_Oyun": "Kol/direksiyon/HOTAS/tablet/klavye/mouse/RGB/fan izleme. En genis kategori (29 kayit).",
    "14_Yazici_Tarayici": "16 marka + POS/etiket + 3D yazici (CH340/CP210x/FTDI/Prolific).",
    "15_Ag_Depolama_NAS": "Kurumsal NIC + HBA/RAID + NAS isletim sistemleri + istemci araclari.",
    "16_USB_Thunderbolt_Kart_Okuyucu": "Thunderbolt/USB4, DisplayLink, ASMedia/VIA/Renesas, kart okuyucular, usbipd-win.",
    "17_Eski_Donanim": "Windows 7/8.1/XP cagi donanim + WinPE surucu gomme. Destek bitmis olsa da resmi son surumler listelendi.",
    "18_Arm_Windows": "Snapdragon X/X2, Surface ARM, Raspberry Pi topluluk, ARM ISO. x64 surucu ARM'de CALISMAZ kurali vurgulanir.",
    "19_Surucu_Araclari": "HWID -> Catalog, DSE, pnputil/DISM/drvload, USB Tree, Autoruns/ProcMon/Sigcheck, ADK.",
    "20_Linux_Firmware": "linux-firmware, fwupd/LVFS, NVIDIA/AMD/Intel, yazici, kol, tablet, Steam/Proton, Secure Boot MOK.",
    "21_BIOS_UEFI_Firmware": "MSI/ASUS/Gigabyte/ASRock + Lenovo/HP/Dell/Apple + Intel/AMD mikrokod + TPM kontrolu + fwupd.",
    "23_Oyun_Program_Gereksinimleri": "Her Windows masaustunde: DirectX June 2010 + VC++ 2015-2022 (x86+x64) zorunlu; .NET 3.5 kapaliysa acilir; Windows N ise Media Feature Pack; oyun/launcher 'dll eksik' diyorsa bu kategori",
 "22_Evrensel_Araclar": "Windows Update (istege bagli), OEM asistanlari, SDIO, depo temizligi, geri yukleme noktasi, ag teshisi, bekleyen islemler."
}


if __name__ == "__main__":
    main()


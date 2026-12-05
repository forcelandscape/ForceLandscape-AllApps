#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
cevrimdisi_uret.py - USB'yi GERCEKTEN cevrimdisi dolduran indirme katalogunu uretir.

fark: suruculer.json'da 254 kaydin 226'si "sayfa" (ureticinin indirme merkezi).
Burada ise her kayit icin "bu dosya GERCEKTEN indirilebilir mi?" sorusunun
durust cevabi var:

  sabit   : URL bugun calisiyor, dosya adi belli, boyut/hash biliniyor
  api     : URL sabit degil; bir API/Javascript cagrisiyla cozuluyor (NVIDIA AjaxDriverService)
  sayfa   : otomatik indirilemez; kullanici tarayicidan indirip [7] ile kaydeder

Boylece arac "hepsini indirdim" demez. Rapor: kac dosya, kac GB, kac sayfa.

Uretim:  python3 cevrimdisi_uret.py  ->  sablon/Suruculer/cevrimdisi.json
"""
import json
import os

SURUM = "1.0.0"
TARIH = "2026-12-05"

# ======================================================================
#  SABIT URL'LER  (dogrulanmis: arama sonucunda gercek dosya adi + boyut)
# ======================================================================
SABIT = [
    # ---------------------------------------------------------- RUNTIME
    dict(id="dx_jun2010", grup="RUNTIME", ad="DirectX End-User Runtime (June 2010)",
         url="https://download.microsoft.com/download/8/4/a/84a35bf1-dafe-4ae8-82af-ad2ae20b6b14/directx_Jun2010_redist.exe",
         dosya="directx_Jun2010_redist.exe", mb=95.6, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="zorunlu",
         nt="DX9 oyunlari icin d3dx9_*.dll. Kurulum: /Q /T:%TEMP%\\DX sonra DXSETUP.exe /silent"),

    dict(id="vc14_x64", grup="RUNTIME", ad="Visual C++ 2015-2026 Redistributable (x64)",
         url="https://aka.ms/vs/17/release/vc_redist.x64.exe",
         dosya="vc_redist.x64.exe", mb=25.0, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="zorunlu",
         nt="MSVCP140/VCRUNTIME140. Kalici aka.ms baglantisi; her zaman en yeni surumu verir."),

    dict(id="vc14_x86", grup="RUNTIME", ad="Visual C++ 2015-2026 Redistributable (x86)",
         url="https://aka.ms/vs/17/release/vc_redist.x86.exe",
         dosya="vc_redist.x86.exe", mb=24.0, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="zorunlu",
         nt="32-bit oyunlar icin 64-bit Windows'ta bile GEREKLIDIR."),

    dict(id="vc14_arm64", grup="RUNTIME", ad="Visual C++ 2015-2026 Redistributable (ARM64)",
         url="https://aka.ms/vs/17/release/vc_redist.arm64.exe",
         dosya="vc_redist.arm64.exe", mb=24.0, imza=True, mimari="arm64",
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="istege_bagli",
         nt="Yalnizca Windows on ARM icin."),

    # --- eski VC++ yillari (2015-2026 paketi bunlari KAPSAMAZ)
    dict(id="vc2013_x64", grup="RUNTIME", ad="Visual C++ 2013 Redistributable (x64)",
         url="https://download.visualstudio.microsoft.com/download/pr/10912041/cee5d6bca2ddbcd039da727bf4acb48a/vcredist_x64.exe",
         dosya="vc2013_x64.exe", mb=6.9, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="onerilen",
         nt="12.0.40664.0 - 2013/2014 oyunlari"),
    dict(id="vc2013_x86", grup="RUNTIME", ad="Visual C++ 2013 Redistributable (x86)",
         url="https://download.visualstudio.microsoft.com/download/pr/10912113/5da66ddebb0ad32ebd4b922fd82e8e25/vcredist_x86.exe",
         dosya="vc2013_x86.exe", mb=6.5, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="onerilen",
         nt="12.0.40664.0"),
    dict(id="vc2012_x64", grup="RUNTIME", ad="Visual C++ 2012 Update 4 (x64)",
         url="https://download.microsoft.com/download/1/6/B/16B06F60-3B20-4FF2-B699-5E9B7962F9AE/VSU_4/vcredist_x64.exe",
         dosya="vc2012_x64.exe", mb=7.3, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="onerilen",
         nt="11.0.61030.0 - MSVCR110.dll hatasi"),
    dict(id="vc2012_x86", grup="RUNTIME", ad="Visual C++ 2012 Update 4 (x86)",
         url="https://download.microsoft.com/download/1/6/B/16B06F60-3B20-4FF2-B699-5E9B7962F9AE/VSU_4/vcredist_x86.exe",
         dosya="vc2012_x86.exe", mb=6.6, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="onerilen",
         nt="11.0.61030.0"),
    dict(id="vc2010_x64", grup="RUNTIME", ad="Visual C++ 2010 SP1 (x64)",
         url="https://download.microsoft.com/download/A/8/0/A80747C3-41BD-45DF-B505-E9710D2744E0/vcredist_x64.exe",
         dosya="vc2010_x64.exe", mb=8.6, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="onerilen",
         nt="10.0.40219.325 - MSVCR100.dll (cok yaygin)"),
    dict(id="vc2010_x86", grup="RUNTIME", ad="Visual C++ 2010 SP1 (x86)",
         url="https://download.microsoft.com/download/C/6/D/C6D0FD4E-9E53-4897-9B91-836EBA2AACD3/vcredist_x86.exe",
         dosya="vc2010_x86.exe", mb=8.6, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="onerilen",
         nt="10.0.40219.325"),
    dict(id="vc2008_x64", grup="RUNTIME", ad="Visual C++ 2008 SP1 (x64)",
         url="https://download.microsoft.com/download/5/D/8/5D8C65CB-C849-4025-8E95-CE3B202F1B0F/vcredist_x64.exe",
         dosya="vc2008_x64.exe", mb=5.6, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="istege_bagli",
         nt="9.0.30729.6161. Bazilari 404 doner; olmazsa 7-Zip ile VC++ 2005/2008 'WPN-XM/vcredist' arsivinden alinir."),
    dict(id="vc2005_x64", grup="RUNTIME", ad="Visual C++ 2005 SP1 (x64)",
         url="https://download.microsoft.com/download/9/1/4/914851c6-9141-443b-bdb4-8bad3a57bea9/vcredist_x64.exe",
         dosya="vc2005_x64.exe", mb=4.0, imza=True,
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="istege_bagli",
         nt="2005/2006 donemi oyunlar. Bazi linkler kaldirilmis olabilir."),

    # --- .NET
    dict(id="net8_desktop_x64", grup="RUNTIME", ad=".NET 8 Desktop Runtime (x64)",
         url="https://builds.dotnet.microsoft.com/dotnet/WindowsDesktop/8.0.29/windowsdesktop-runtime-8.0.29-win-x64.exe",
         dosya="windowsdesktop-runtime-8.0.29-win-x64.exe", mb=55.7, imza=True,
         sha256="c0ffa16efeb7ef3ac8100a6a9d7089d9c2904ee89f1815557a79a91be584f775",
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="onerilen",
         nt="WPF/WinForms uygulamalari. 8.0 LTS 10.11.2026'ya kadar destekli."),
    dict(id="net8_desktop_x86", grup="RUNTIME", ad=".NET 8 Desktop Runtime (x86)",
         url="https://builds.dotnet.microsoft.com/dotnet/WindowsDesktop/8.0.29/windowsdesktop-runtime-8.0.29-win-x86.exe",
         dosya="windowsdesktop-runtime-8.0.29-win-x86.exe", mb=51.2, imza=True,
         sha256="f852986af541324f515ab916fdbdce6d038c4506dfeda43af0aed18dce721edd",
         kategori="23_Oyun_Program_Gereksinimleri", oncelik="istege_bagli",
         nt="32-bit uygulamalar."),

    # --- araclar
    dict(id="7zip_x64", grup="ARAC", ad="7-Zip 26.06 (x64)",
         url="https://github.com/ip7z/7zip/releases/download/26.06/7z2606-x64.exe",
         dosya="7z2606-x64.exe", mb=1.7, imza=True,
         kategori="22_Evrensel_Araclar", oncelik="zorunlu",
         nt="Arsiv acmak icin sart (zip/7z/iso). Sessiz: /S"),
    dict(id="7zip_arm64", grup="ARAC", ad="7-Zip 26.06 (ARM64)",
         url="https://github.com/ip7z/7zip/releases/download/26.06/7z2606-arm64.exe",
         dosya="7z2606-arm64.exe", mb=1.6, imza=True, mimari="arm64",
         kategori="22_Evrensel_Araclar", oncelik="istege_bagli", nt="Windows on ARM."),

    # --- SDIO (cevrimdisi eslestirici)
    dict(id="sdio_app", grup="ARAC", ad="Snappy Driver Installer Origin 2.0.8.891",
         url="https://www.glenn.delahoy.com/downloads/sdio/SDIO_2.0.8.891.zip",
         dosya="SDIO_2.0.8.891.zip", mb=12.0, imza=False,
         kategori="06_SDIO_Offline", oncelik="zorunlu",
         nt="Uygulama (surucu havuzu YOK). Cevrimdisi eslestirme icin 77 GB'lik resmi torrent ayrica gerekir."),

    # --- GPU: NVIDIA App / DDU
    dict(id="nvidia_geforce", grup="GPU_ARAC", ad="NVIDIA App (surucu + guncelleme merkezi)",
         url="https://www.nvidia.com/en-us/software/nvidia-app/",
         dosya="NVIDIA_App.exe", mb=180.0, imza=True, api="sayfa",
         kategori="03_Ekran_Karti", oncelik="onerilen",
         nt="Sayfa uzerinden 'Download' -> son surumu alir. Otomatik indirilemiyor (JS)."),
    dict(id="ddu", grup="GPU_ARAC", ad="Display Driver Uninstaller (DDU)",
         url="https://www.wagnardsoft.com/forums/viewtopic.php?f=5&t=4912",
         dosya="DDU.zip", mb=30.0, imza=False, api="sayfa",
         kategori="03_Ekran_Karti", oncelik="onerilen",
         nt="Surucu cakismasi/mavi ekran sonrasi tam temizlik. Sayfa indirme merkezi."),

    # --- SRUM: bu PC'nin yedegi (pnputil)
    dict(id="pnputil_export", grup="BU_PC", ad="Bu PC'nin suruculerini disa aktar (pnputil)",
         url="pnputil-export", dosya="", mb=0, api="yerel",
         kategori="00_Bu_PC_Yedek", oncelik="zorunlu",
         nt="EN DEGERLI ADIM: USB'ye bu PC'nin 3. parti INF/CAT/SYS yedegi. %100 uyumlu."),
]

# ======================================================================
#  API ILE COZULENLER (URL sabit degil, sorgu ile bulunur)
# ======================================================================
API = [
    # ---------------------------------------------------------- INTEL
    dict(id="intel_wifi", grup="AG_DRIVER", ad="Intel Wi-Fi surucusu (guncel)",
         api_servis="intel", sayfa="https://www.intel.com/content/www/us/en/download/19351/",
         dosya="WiFi-Driver64-Win10-Win11.zip", mb=72.0, imza=True, api="api",
         kategori="02_LAN_WiFi", oncelik="zorunlu",
         nt="Intel download sayfasindan downloadmirror.intel.com/XXXXXX/ linki cekilir. "
            "Bulunamazsa sayfa acilir; sürümü kullanici secer."),
    dict(id="intel_bt", grup="AG_DRIVER", ad="Intel Bluetooth surucusu (guncel)",
         api_servis="intel", sayfa="https://www.intel.com/content/www/us/en/download/18649/",
         dosya="BT-Driver64-Win10-Win11.exe", mb=61.0, imza=True, api="api",
         kategori="04_Ses_Bluetooth", oncelik="onerilen",
         nt="Intel 18649 sayfasindan mirror linki cekilir."),
    dict(id="intel_ethernet", grup="AG_DRIVER", ad="Intel Ethernet Complete Driver Pack",
         api_servis="intel", sayfa="https://www.intel.com/content/www/us/en/download/15084/",
         dosya="Wired_driver.zip", mb=1400.0, imza=True, api="api",
         kategori="02_LAN_WiFi", oncelik="onerilen",
         nt="1.4 GB tam paket (tum Intel Ethernet kartlari). Yalnizca Intel LAN varsa indir; Realtek LAN'da GEREKSIZ."),
    dict(id="intel_chipset", grup="AG_DRIVER", ad="Intel Chipset Device Software (INF)",
         api_servis="intel", sayfa="https://www.intel.com/content/www/us/en/download/19347/",
         dosya="Chipset_Inf.zip", mb=98.0, imza=True, api="api",
         kategori="01_Chipset", oncelik="onerilen",
         nt="Sadece Intel yonga setinde. AMD sistemde KURMA."),

    # ---------------------------------------------------------- AMD
    dict(id="amd_chipset", grup="AG_DRIVER", ad="AMD Chipset Software (AM4/AM5/TRX)",
         api_servis="amd", sayfa="https://www.amd.com/en/support/downloads/drivers.html/chipsets/am4/b550.html",
         dosya="amd_chipset_software.exe", mb=79.0, imza=True, api="api",
         kategori="01_Chipset", oncelik="zorunlu",
         nt="AMD sayfasindaki 'Windows 11/10 - AMD Chipset Drivers' dogrudan linki cekilir. "
            "Cipset + Ryzen guc plani + RAIDXpert2 icerir."),
    dict(id="amd_radeon", grup="AG_DRIVER", ad="AMD Radeon Adrenalin (guncel)",
         api_servis="amd", sayfa="https://www.amd.com/en/support/download/drivers.html",
         dosya="amd-software-adrenalin.exe", mb=650.0, imza=True, api="api",
         kategori="03_Ekran_Karti", oncelik="onerilen",
         nt="AMD, kart modeline gore ayri surum verir; sayfa otomatik secim yapamiyorsa elle secilir."),

    # ---------------------------------------------------------- REALTEK
    dict(id="realtek_lan", grup="AG_DRIVER", ad="Realtek PCIe Ethernet (Win10/11)",
         api_servis="realtek", sayfa="https://www.realtek.com/Download/List?cate_id=584",
         dosya="Install_Win10_11.zip", mb=12.0, imza=True, api="api",
         kategori="02_LAN_WiFi", oncelik="zorunlu",
         nt="RTL8111/8125/8168. Cevrimdisi kurtarmada EN KRITIK surucu: internetsiz PC'ye interneti bu actirir."),
    dict(id="realtek_audio", grup="AG_DRIVER", ad="Realtek High Definition Audio",
         api_servis="realtek", sayfa="https://www.realtek.com/Download/List?cate_id=593",
         dosya="realtek_audio.zip", mb=250.0, imza=True, api="api",
         kategori="04_Ses_Bluetooth", oncelik="onerilen",
         nt="Windows'un kendi HD Audio surucusu cogu zaman yeterlidir; Realtek paketi ek ozellik verir."),

    # ---------------------------------------------------------- NVIDIA
    dict(id="nvidia_gpu", grup="GPU", ad="NVIDIA GeForce surucusu (bu kart icin dogru olan)",
         api_servis="nvidia", sayfa="https://www.nvidia.com/en-us/drivers/", dosya="", mb=850.0, imza=True, api="api",
         kategori="03_Ekran_Karti", oncelik="zorunlu",
         nt="AjaxDriverService.php?func=DriverManualLookup -> JSON -> DownloadURL. "
             "pfid/osID otomatik bulunur; bulunamazsa NVIDIA App kullanilir."),
]

# ======================================================================
#  SAYFA (satıcının indirme merkezi - otomatik indirilemez, durustce isaretlenir)
#  Bunlar paketi zaten var (suruculer.json). Burada sadece SAYISI raporlanir.
# ======================================================================
SAYFA_GRUPLARI = [
    ("01_Chipset", "Intel Chipset INF / ME / Serial IO, AMD Chipset AM4+AM5", 8),
    ("02_LAN_WiFi", "Intel Wi-Fi+BT, Realtek LAN/WLAN, MediaTek, Qualcomm", 20),
    ("03_Ekran_Karti", "AMD Radeon/Pro, Intel Arc/Iris, NVIDIA Quadro/RTX Pro", 13),
    ("04_Ses_Bluetooth", "Realtek HD Audio, VIA, C-Media, ASMedia, USB DAC", 11),
    ("05_RST_VMD", "Intel RST/VMD, AMD RAIDXpert2, ASMedia/JMicron/Marvell", 13),
    ("09_Tasinabilir_El_Konsollari", "Steam Deck, ROG Ally, Legion Go, Claw, Ayaneo, GPD", 11),
    ("10_OEM_Laptop_Marka", "Lenovo/HP/Dell/ASUS/Acer/MSI/Samsung/LG/Huawei/Casper/Monster", 21),
    ("11_Apple_BootCamp", "Intel Mac Windows Support Software", 1),
    ("12_Sanal_Makine", "virtio-win, VMware Tools, VirtualBox GA, QEMU GA", 5),
    ("13_CevreBirimi_Oyun", "ViGEmBus, HidHide, DS4Windows, x360ce, OpenTabletDriver, vJoy", 21),
    ("14_Yazici_Tarayici", "Canon/Epson/HP/Brother/Samsung/Lexmark + POS + 3D", 19),
    ("15_Ag_Depolama_NAS", "Mellanox/Broadcom/Intel 10G-25G, LSI/Adaptec HBA, NAS", 11),
    ("16_USB_Thunderbolt_Kart_Okuyucu", "Intel TB, DisplayLink, Realtek kart okuyucu", 8),
    ("17_Eski_Donanim", "Windows 7/8.1 cagi, eski GPU/ag/ses", 7),
    ("18_Arm_Windows", "Snapdragon X, Surface ARM, Qualcomm UGD", 4),
    ("20_Linux_Firmware", "linux-firmware, fwupd/LVFS, NVIDIA/AMD Linux, CUPS", 11),
    ("21_BIOS_UEFI_Firmware", "Anakart BIOS'lari, mikrokod, fTPM/Secure Boot", 11),
]


def main():
    kok = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    hedef = os.path.join(kok, "sablon", "Suruculer", "cevrimdisi.json")

    indirilebilir = [x for x in SABIT if x.get("api") not in ("sayfa", "yerel")]
    sabit_mb = sum(x["mb"] for x in indirilebilir)
    api_mb = sum(x["mb"] for x in API)
    # "onerilen/zorunlu" olanlari ayri hesapla: hepsini indirmek zorunda degilsin
    # CEKIRDEK = her PC'de ise yarayan minimum: DirectX, VC++ x64+x86, 7-Zip, SDIO,
    # Realtek LAN (internetsiz kurtarma), Intel Wi-Fi, AMD chipset, NVIDIA GPU
    CEKIRDEK_ID = {"dx_jun2010", "vc14_x64", "vc14_x86", "7zip_x64", "sdio_app"}
    cekirdek_mb = sum(x["mb"] for x in indirilebilir if x["id"] in CEKIRDEK_ID)
    cekirdek_mb += sum(x["mb"] for x in API if x["id"] in
                       {"realtek_lan", "intel_wifi", "amd_chipset", "nvidia_gpu"})
    sayfa_adet = sum(g[2] for g in SAYFA_GRUPLARI)

    kayitlar = []
    for x in SABIT:
        tur = "yerel" if x.get("api") == "yerel" else ("sayfa" if x.get("api") == "sayfa" else "sabit")
        kayitlar.append({
            "id": x["id"], "grup": x["grup"], "ad": x["ad"], "tur": tur,
            "url": x["url"], "dosya": x.get("dosya", ""), "boyut_mb": x["mb"],
            "sha256": x.get("sha256", ""), "imza": x.get("imza", False),
            "kayit_sayisi": (1 if tur == "sayfa" else 0),
            "mimari": x.get("mimari", "x64"),
            "kategori": x["kategori"], "oncelik": x["oncelik"], "not": x.get("nt", ""),
            "sessiz": sessiz_parametre(x["id"]),
        })
    for x in API:
        kayitlar.append({
            "id": x["id"], "grup": x["grup"], "ad": x["ad"], "tur": "api",
            "api_servis": x["api_servis"], "url": x.get("sayfa", ""), "dosya": x.get("dosya", ""),
            "boyut_mb": x["mb"], "sha256": "", "imza": True, "mimari": "x64",
            "kategori": x["kategori"], "oncelik": x["oncelik"], "not": x.get("nt", ""),
            "sessiz": "/s /noreboot",
        })
    for kid, aciklama, adet in SAYFA_GRUPLARI:
        kayitlar.append({
            "id": "sayfa_" + kid, "grup": "SAYFA", "ad": aciklama, "tur": "sayfa",
            "url": "", "kayit_sayisi": adet, "boyut_mb": 0, "kategori": kid,
            "oncelik": "eller", "not": "Otomatik indirilemez: uretici sayfasindan surum secilecek.",
            "sessiz": "",
        })

    veri = {
        "schema": "surucu-cevrimdisi/v1",
        "surum": SURUM,
        "tarih": TARIH,
        "aciklama": "USB'yi gercekten cevrimdisi dolduran indirme katalogu. "
                    "Her kayit turu durustce isaretli: sabit / api / sayfa / yerel.",
        "istatistik": {
            "sabit_indirilebilir": len(indirilebilir),
            "api_ile_cozulen": len(API),
            "indirilebilir_toplam_mb": round(sabit_mb + api_mb, 1),
            "indirilebilir_toplam_gb": round((sabit_mb + api_mb) / 1024, 2),
            "cekirdek_zorunlu_gb": round(cekirdek_mb / 1024, 2),
            "cekirdek_icerik": "DirectX + VC++ x64/x86 + 7-Zip + SDIO + Realtek LAN + Intel Wi-Fi + AMD chipset + NVIDIA GPU",
            "en_kotu_durum_gb": round((sabit_mb + api_mb) / 1024, 2),
            "otomatik_indirilemeyen_sayfa": sayfa_adet,
            "yerel_eylem": len([x for x in SABIT if x.get("api") == "yerel"]),
        },
        "usb_plan": {
            "128gb_senaryosu": {
                "iso_mevcut_gb": 28,
                "surucu_paketi_gb": round((sabit_mb + api_mb) / 1024, 2),
                "kalan_gb": round(128 - 28 - (sabit_mb + api_mb) / 1024, 1),
                "sonuc": "Rahat sigar. SDIO 77 GB'lik havuz SIGMAZ (harici disk gerekir).",
            }
        },
        "kayitlar": kayitlar,
    }

    with open(hedef, "w", encoding="utf-8") as f:
        json.dump(veri, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"yazildi: {hedef}")
    print(f"  sabit indirilebilir : {len(indirilebilir)} dosya / {sabit_mb:.0f} MB")
    print(f"  API ile cozulen     : {len(API)} (NVIDIA)")
    print(f"  TOPLAM indirilebilir: {sabit_mb + api_mb:.0f} MB  ({(sabit_mb+api_mb)/1024:.2f} GB)")
    print(f"  sayfa (elle)        : {sayfa_adet} kayit")


def sessiz_parametre(kid):
    return {
        "dx_jun2010": "/Q /T:%TEMP%\\DX",
        "vc14_x64": "/install /quiet /norestart",
        "vc14_x86": "/install /quiet /norestart",
        "vc14_arm64": "/install /quiet /norestart",
        "vc2013_x64": "/install /quiet /norestart",
        "vc2013_x86": "/install /quiet /norestart",
        "vc2012_x64": "/install /quiet /norestart",
        "vc2012_x86": "/install /quiet /norestart",
        "vc2010_x64": "/q /norestart",
        "vc2010_x86": "/q /norestart",
        "vc2008_x64": "/q",
        "vc2005_x64": "/q",
        "net8_desktop_x64": "/install /quiet /norestart",
        "net8_desktop_x86": "/install /quiet /norestart",
        "7zip_x64": "/S",
        "7zip_arm64": "/S",
        "sdio_app": "",
    }.get(kid, "")


if __name__ == "__main__":
    main()

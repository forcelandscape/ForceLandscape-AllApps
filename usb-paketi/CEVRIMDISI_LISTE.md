# CEVRIMDISI LISTE - USB'de GERCEKTEN ne olacak?

> Olcum tarihi: **05.12.2026** | Kaynak: `Suruculer\cevrimdisi.json`
> Bu belge "hepsi var" demiyor. **Ne var, ne yok** yaziyor.

---

## KISA CEVAP

| Soru | Cevap |
|---|---|
| Su an USB'de surucu dosyasi var mi? | **HAYIR. 0 tane.** Sadece 5 ISO + bu kasa icin 67 INF var. |
| Indiriciyi calistirinca ne olur? | USB'ye **1.14 GB cekirdek** veya **3.73 GB tam set** gercek dosya iner. |
| Bu kadar dosya her PC'yi kurar mi? | **Hayir.** 195 kayit hala uretici sayfasindan elle secilecek. |
| 128 GB USB yeter mi? | **Evet, rahat.** 28 GB ISO + 3.7 GB surucu = ~32 GB, 96 GB bos kalir. |
| 77 GB SDIO havuzu sigar mi? | **Hayir.** Harici disk gerekir. |

---

## 1) CEKIRDEK SET - 1.17 GB (her PC'de ise yarar)

Bunu indirirsen **internet olmayan bir PC'yi ayaga kaldirabilirsin**.

| MB | Dosya | Nasil | Not |
|---:|---|---|---|
| 95.6 | DirectX End-User Runtime (June 2010) | sabit URL | DX9 oyunlari, `d3dx9_*.dll` |
| 25.0 | Visual C++ 2015-2026 (x64) | sabit URL | `MSVCP140.dll` |
| 24.0 | Visual C++ 2015-2026 (x86) | sabit URL | 32-bit oyunlar icin **sart** |
| 1.7 | 7-Zip 26.06 (x64) | sabit URL | arsiv acmak icin |
| 12.0 | SDIO 2.0.8.891 | sabit URL | cevrimdisi eslestirici (surucusuz) |
| 12.0 | Realtek PCIe Ethernet | API | **interneti bu actirir** |
| 72.0 | Intel Wi-Fi | API | dizustu/kablosuz |
| 79.0 | AMD Chipset (AM4/AM5) | API | Ryzen guc plani + RAIDXpert2 |
| 850.0 | NVIDIA GeForce (bu kart icin) | API | gercek API'den cozulur |
| **1171** | **TOPLAM** | | |

## 2) EK SET - (+2.5 GB) cihaza gore

| MB | Dosya | Nasil |
|---:|---|---|
| 24.0 | VC++ ARM64 | sabit |
| 6.9 + 6.5 | VC++ 2013 x64 + x86 | sabit |
| 7.3 + 6.6 | VC++ 2012 Update 4 x64 + x86 | sabit |
| 8.6 + 8.6 | VC++ 2010 SP1 x64 + x86 | sabit |
| 5.6 | VC++ 2008 SP1 x64 | sabit |
| 4.0 | VC++ 2005 SP1 x64 | sabit |
| 55.7 + 51.2 | .NET 8 Desktop Runtime x64 + x86 | sabit |
| 61.0 | Intel Bluetooth | API |
| 98.0 | Intel Chipset INF | API |
| 1400.0 | Intel Ethernet Complete Pack | API (**sadece Intel LAN'da**) |
| 650.0 | AMD Radeon Adrenalin | API |
| 250.0 | Realtek HD Audio | API |

**Tam set = 3.73 GB.**

## 3) OTOMATIK OLMAYAN - 195 kayit (elle indirilecek)

Bunlar **surucu dosyasi degil, ureticinin indirme merkezidir**. Paket onlari acar,
hash + imza kontroluyle kaydeder, ama **dosyayi sen secersin**.

| Kategori | Kayit | Ornek |
|---|---:|---|
| 01 Chipset | 8 | Intel INF/ME/Serial IO |
| 02 LAN/WiFi | 20 | MediaTek, Qualcomm, Realtek WLAN |
| 03 Ekran Karti | 13 | AMD Radeon, Intel Arc, NVIDIA RTX Pro |
| 04 Ses/Bluetooth | 11 | VIA, C-Media, ASMedia, USB DAC |
| 05 RST/VMD | 13 | Intel RST, JMicron, Marvell |
| 09 El Konsolu | 11 | Steam Deck, ROG Ally, Legion Go |
| 10 OEM Laptop | 21 | Lenovo/HP/Dell/ASUS/Acer/MSI... |
| 11 Boot Camp | 1 | Intel Mac |
| 12 Sanal Makine | 5 | virtio, VMware, VBox |
| 13 Cevre Birimi | 21 | ViGEmBus, DS4Windows, tablet |
| 14 Yazici | 19 | 16 marka + POS + 3D |
| 15 NAS/HBA | 11 | Mellanox, LSI, Synology |
| 16 USB/TB | 8 | Thunderbolt, DisplayLink |
| 17 Eski Donanim | 7 | Win7 cagi |
| 18 ARM Windows | 4 | Snapdragon X |
| 20 Linux | 11 | linux-firmware, CUPS |
| 21 BIOS | 11 | anakart BIOS'lari |
| **TOPLAM** | **195** | |

---

## 4) "Hicbir surucu eksik olmasin" gercekten kac GB?

| Seviye | Icerik | Boyut | Yorum |
|---|---|---:|---|
| A | Bu PC'nin yedegi (pnputil) | 0.5-2 GB | **En garantili.** Ama sadece bu kasa. |
| B | Yukaridaki cekirdek + ek | **3.7 GB** | 2015-2026 PC'lerin ~%85'i |
| C | SDIO resmi torrent (XP-11, tum markalar) | **~77 GB** | USB'ye SIGMAZ, harici disk |
| D | Surface/Dell/Lenovo lisansli OEM paketleri | 300 GB+ | Pratik degil |

**B'yi sectigin icin:** 128 GB USB'de 3.7 GB surucu + 28 GB ISO = ~32 GB. Geriye 96 GB kalir.
Istersen C'nin harici disk surumunu sonra ekleriz.

---

## 5) Nasil calistirilir

```
USB kokunde:  CEVRIMDISI_INDIRICI.bat
  [1] KURU KOSU  -> hicbir sey indirmez, plan + boyut gosterir
  [2] CEKIRDEK   -> ~1.2 GB
  [3] HEPSI      -> ~3.7 GB
```

Veya menuden: `Suruculer\0_SURUCU_MERKEZI.bat` -> `[C]`

Dosyalar suraya iner:
```
<USB>\Suruculer\_Cevrimdisi\<kategori>\<dosya>
<USB>\CEVRIMDISI_INDIRME_RAPORU.txt     <- ne indi, ne inmedi
```

---

## 6) DURUST SINIRLAR (tekrar)

1. **Realtek** indirme linkleri oturum/cerez istiyor -> API calismaz, sayfaya duser.
2. **AMD** ekran karti surucusu kart modeline gore ayri link -> sayfaya duser.
3. **Intel** mirror ID'leri surumle degisiyor -> her seferinde sayfadan cozulur; sayfa
   JavaScript ile yukleniyorsa **bulunamaz** ve sayfaya duser.
4. **195 kayit** otomatik degil. Bu sayi kucultulmedi.
5. Bu paket **PowerShell calistirilmadan** yazildi; sozdizimi/semantik/katalog denetimi
   temiz ama **runtime testi yok**. Ilk calistirmada hata olursa rapor dosyasini gonder.

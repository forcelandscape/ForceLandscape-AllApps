# SURUCU EKOSISTEMI - EKSIKSIZ SURUCU KATALOGU (v6.0)

> Dogrulama tarihi: **05.12.2026** | Kapsam: **Windows 7/8.1/10/11, Windows Server, Windows on ARM, Linux**
> Katalog: `Suruculer\suruculer.json` | **24 kategori, 254 kayit, 30 donanim sinifi**
> Giris: `S_SURUCU_EKOSISTEMI.bat` (USB koku) veya `Suruculer\0_SURUCU_MERKEZI.bat`

Bu belge, "eksik tek bir surucu kalmasin" talebinin **denetlenebilir** halidir: her kayit
ureticinin **kendi resmi** indirme sayfasina ya da resmi GitHub/depo adresine baglanir;
hicbir ucuncu taraf "driver pack" sitesi kullanilmaz. Kapsam matrisi, hangi donanimin
hangi kategoriyle kapandigini (ya da neden kapanmadigini) satir satir gosterir.

---

## 0. ONCE BUNU OKU: USB'de gercekten surucu var mi?

**Hayir.** Bu depoda sadece katalog (adresler) var, **surucu dosyalari yok**.
Gercek dosyalari indirmek icin: `CEVRIMDISI_INDIRICI.bat`

| Soru | Cevap |
|---|---|
| Cekirdek set (~1.2 GB) | DirectX, VC++ x64+x86, 7-Zip, SDIO, Realtek LAN, Intel Wi-Fi, AMD chipset, NVIDIA GPU |
| Tam set (~3.7 GB) | + eski VC++ yillari, .NET 8, Intel BT/Chipset/Ethernet, AMD Radeon, Realtek Audio |
| Otomatik olmayan | **195 kayit** - uretici sayfasindan elle secilir |
| 128 GB USB | 3.7 GB surucu + 28 GB ISO = ~32 GB, **96 GB bos kalir** |

Tam liste: **`CEVRIMDISI_LISTE.md`**

## 1. Ne ile baslamaliyim? (60 saniye)

| Adim | Yapilacak | Dosya |
|---|---|---|
| 1 | **Bu makinenin suruculerini USB'ye yedekle** (format oncesi en degerli adim) | `3_Bu_PC_Suruculerini_Yedekle_YONETICI.bat` |
| 2 | **Surucu ekosistemini mevcut USB'ne ekle** (silme yok) | `AG_SURUCU_EKOSISTEMI_EKLE.bat -UsbDrive G` |
| 3 | **Kapsam testini calistir** (kac donanim sinifi kapandi, eksik var mi) | `SURUCU_KAPSAM_TESTI.bat` |
| 4 | Format sonrasi sirali kur | USB -> `S_SURUCU_EKOSISTEMI.bat` -> `[A] AKILLI KURULUM` |
| 5 | Kalan sari unlem varsa | `[E] Eksik aygitlar` -> HWID -> Update Catalog / SDIO |

> Adim 2 **hicbir seyi silmez**: mevcut 5 ISO, 67 INF, `Yedekler\` ve 01-08 klasorleri aynen
> korunur; yalnizca eksik dosyalar eklenir. Rapor: USB kokunde `SURUCU_EKLENDI_RAPORU.txt`.

---

## 2. Ana menu nasil calisir

`0_SURUCU_MERKEZI.bat` (yonetici onayi ister) -> 24 kategori listesi.
Her satirda **gercek durum** yazar:

| Etiket | Anlami |
|---|---|
| `[HAZIR]` | Kategorideki **tum** dosyalar USB'de var |
| `[KISMI]` | Bazi dosyalar var |
| `[BOS ]` | Hic indirilmemis |
| `[SAYFA]` | Kategoride otomatik indirilebilir dosya yok; kayitlar ureticinin **surum secme sayfasi** |
| `[-]` | **Bu makinede o kategoriye ait donanim yok** (or. MSI B550 BIOS kategorisi baska anakartta) |

> **DURUSTLUK NOTU - neden `[SAYFA]` var?** Katalogdaki 254 kaydin buyuk kismi ureticinin
> **indirme merkezi** adresidir (Intel, AMD, NVIDIA, OEM...). Bu adreslerden "dosya" indirmek
> HTML kaydetmek olur. Bu yuzden program **sayfayi acar**, surumu sen secersin, indirdigin
> dosyayi `[7]` ile kaydeder; kaydederken SHA-256 + imza kontrolu yine yapilir. Paket
> "kendisi indirdim" demez; cunku indirmez.

Ekran secenekleri:

```
[A] AKILLI KURULUM       makineyi tanir (CPU/GPU/model/eksik aygit) ve sirayi kendisi kurar
[E] EKSIK AYGITLAR       sari unlemli aygitlar, HWID'yi panoya kopyala, rapor, SDIO
[H] ARAMA                tum katalogda kelime ile ara
[M] KAPSAM MATRISI       30 donanim sinifi -> hangi kategorilerle kapaniyor
[L] LINUX YARDIMCISI     20_Linux_Firmware icin bash betigi uretir
[1..24] KATEGORI         indir / kur / dogrula
```

**Katalogda ne var, ne yok (5 Aralık 2026 itibarıyla, kendini kandırmadan):**
254 kayıt = 15 otomatik indirilebilir (3 doğrudan URL + 12 GitHub asset) + 13 yerel araç
+ 226 üretici sayfası. Yani "hepsini kendi indiriyor" **demiyoruz**; sayfaları açıyor,
indirdiğini hash+imzayla kaydediyor, indirebildiğini gerçekten indiriyor.

`[A] AKILLI KURULUM` artik **kapsam matrisine** dayanir: `Test-KategoriGerekli` ile bu
makinede olmayan kategorileri (MSI B550 BIOS, el konsolu, Boot Camp, ARM, sanal makine)
planin **disinda** birakir; sirayi `00 -> 01 -> 02 -> 03 -> 04 -> 05 -> 23 -> ...` olarak
kurar ve sonunda `yapilan / atlanan / basarisiz` sayisini **gectigi kanitla** birlikte yazar.

Kategori icinde her kayit icin: `[1] indir` (sayfa kaydinda: sayfayi ac) / `[2] indir+kur` /
`[3] sadece INF kur` / `[4] yeniden dogrula` / `[5] resmi sayfayi ac` / `[6] klasoru ac` /
`[7] tarayicidan indirdigin dosyayi kaydet (SHA-256 + imza)`. Kayit listesinde **tip** sutunu
`indir / github / sayfa / yerel` olarak gercek durumu gosterir.

---

## 3. Kapsam matrisi (30 sinif)

| Donanim sinifi | Kapanis yolu |
|---|---|
| Ekran karti (PCI 0x03) | 03 (NVIDIA/AMD/Intel guncel+eski+APU), 09 (el konsolu), 17 (eski), 18 (ARM) |
| Ses (PCI/USB) | 04 (Realtek/Intel/VIA/C-Media/ASMedia), 01, 20 |
| Ag (Ethernet) | 02 (Realtek/Intel/MediaTek/Qualcomm), 15 (10G/25G), 09, 18, 20 |
| Kablosuz + BT | 02 (Intel/Realtek/MediaTek/Qualcomm), 04 (BT ses), 13 (BT kol) |
| Depolama (SATA/NVMe/RAID) | 05 (Intel RST/VMD, AMD RAID, ASMedia/JMicron/Marvell), 01, 15, 17 |
| Yonga seti / ME / Serial IO | 01 (Intel INF+ME+SerialIO, AMD AM4/AM5/TRX), 07, 10 |
| USB denetleyici | 16 (ASMedia/VIA/Renesas), 01, 17 |
| Thunderbolt / USB4 | 16 (Intel TB DCH + DisplayLink), 21 (BIOS Security Level) |
| Kart okuyucu | 16 (Realtek/Genesys), 09 (Steam Deck BayHub) |
| Yazici / tarayici | 14 (16 marka + POS/etiket + 3D), 02 (ag yazicisi) |
| Klavye/fare (HID) | 13, 16 |
| Oyun kolu / direksiyon / HOTAS | 13 (ViGEmBus, HidHide, DS4Windows, x360ce, BthPS3, vJoy), 20 (xpadneo/xone) |
| Tablet (Wacom/Huion/XP-Pen) | 13 (OpenTabletDriver Win), 20 (Linux) |
| Kamera (UVC) | 16, 10 (ozel modlar icin OEM) |
| Parmak izi / IR kamera | 10 (Synaptics/Goodix/ELAN - OEM'e ozel), 19 |
| Dokunmatik panel/ekran | 10 (ELAN/Synaptics/Goodix), 01 (Serial IO), 09 |
| Pil / guc (ACPI) | 10, 01 |
| Fan / termal / RGB | 13 (FanControl, OpenRGB, LibreHWMonitor), 20 (CoolerControl) |
| Sanal makine aygitlari | 12 (virtio-win, VMware Tools, VBox GA, Hyper-V, QEMU GA) |
| El konsolu (Deck/Ally/Legion/Claw/Ayaneo/GPD/OneX) | 09 + 03 + 13 |
| Apple Mac (Intel) | 11 (Boot Camp Windows Support Software) |
| ARM64 laptop (Snapdragon X) | 18 (Qualcomm UGD + OEM) + 10 + 21 |
| NAS / ag depolama | 15 (Synology/QNAP/TrueNAS + SMB) |
| Kurumsal NIC / HBA | 15 (Mellanox, Broadcom, Intel, LSI, Adaptec, HighPoint) |
| BIOS / UEFI / TPM / Secure Boot | 21, 07, 22 |
| Linux firmware/surucu | 20 (linux-firmware, fwupd/LVFS, NVIDIA/AMD/Intel, CUPS, xpadneo) |
| **Oyun/program runtime** (DirectX, VC++, .NET, Vulkan) | 23 (DirectX June 2010, tum VC++ yillari, .NET 3.5/4.8/8/9, Vulkan, OpenAL, PhysX, Java, WebView2, XNA, Media Pack) |
| **Bilinmeyen / emin olunamayan** | 19 (HWID -> Update Catalog) -> 06 (SDIO) -> 22 (OEM asistani) |

`suruculer.json -> kapsam_matrisi` alani bu tablonun makine-okunur halidir;
`SURUCU_KAPSAM_TESTI.bat` bu tabloyu ve **bu makinenin gercek VID'lerini** birlikte denetler.

---

## 4. Guvenlik zinciri (her kurulumda ayni)

1. **Geri yukleme noktasi** (`Surucu_Oncesi_<id>`) - kurulumdan once.
2. **Indirme**: `curl` ile yeniden-baslatmali; varsa **SHA-256 zorunlu**.
   Tutmazsa dosya `.REDDEDILDI_SHA256` olarak ayrilir ve **calistirilmaz**.
3. **Authenticode**: `.exe/.msi/.sys/.cat` icin imza + imzalayan adi kontrol edilir.
4. **Kurulum**: INF'ler `pnputil /add-driver ... /install`; kurucular kendi sessiz parametresiyle.
5. **Dogrulama**: "kuruldu" demek icin `pnputil /enum-drivers` + `Get-PnpDevice` kaniti aranir.
   Kanit yoksa **"kuruldu" yazilmaz**; kalan `!` aygit sayisi gosterilir.

SHA-256 kilidi hazir olanlar (ornek): ViGEmBus 1.22.0, DS4Windows 3.5, x360ce 4.32,
DriverStore Explorer 1.0.75, virtio-win ISO (resmi CDN), DirectX June 2010, SDIO.

---

## 5. Bu kasadaki (MSI B550 GAMING GEN3 / MS-7B86) sira

`sablon\Suruculer\00_Kurulum_Sirasi.txt` aynen gecerli; ekosistem onu **bozmaz**, besler:

| # | Kur | Kategori |
|---|---|---|
| 1 | Bu PC yedegi (INF/CAT/SYS) | 00 |
| 2 | AMD B550 Chipset (Ryzen guc plani + PCIe/USB) | 01 |
| 3 | LAN (Realtek RTL8111H) -> internet | 02 / 08 |
| 4 | NVIDIA App veya manuel GeForce surucusu | 03 |
| 5 | Realtek HD Audio (+BT) | 04 |
| 6 | **Oyun/program runtime**: DirectX June 2010 + VC++ 2015-2022 (x86+x64) | 23 |
| 7 | Yeniden baslat -> 7-Zip/VC++/programlar | - |

**Hic internet yoksa:** Android USB Tethering (02) -> 08 cevrimdisi paket -> 06 SDIO (yalniz
Network paketleri) -> Hiren's BootCD PE icinde `WinPE_DRVLOAD_Inf_Yukle.bat`.

---

## 6. Durust sinirlar (yalan yok)

- **Kapali/kaynak kodlu OEM surucusu** (dokunmatik panel, parmak izi, guc yonetimi)
  yalnizca ureticinin sayfasindan gelir; bu katalog o sayfaya **yonlendirir**, dosyayi tasimaz.
  Cozum: 10 (marka/model) + 19 (HWID -> Update Catalog).
- **Surucu dosyalari paket icinde tasinmaz** (telif + 2 GB+ boyut). Katalog **adres + dogrulama**
  zinciridir; indirme senin makinende, senin internetinle olur.
- **Otomatik indirilen kayit sayisi 15'tir** (3 dogrudan + 12 GitHub). Kalan 228 kayit
  uretici **sayfasidir**: paket sayfayi acar, dosyayi sen secersin, `[7]` ile kaydederken yine
  hash/imza kontrolu yapilir. "238'ini de kendi indirdi" demek yalan olurdu; demiyoruz.
- **Intel 7-10. nesil grafik** icin eski surumler 2026'da Intel tarafindan merkezden kaldirildi;
  DSA veya OEM sayfasi gerekir (17).
- **Broadcom/Qualcomm eski Wi-Fi** kartlarinda uretici surucusu yoktur; Update Catalog ya da
  Boot Camp paketi (11) gerekir.
- **Linux'ta Valorant/LoL calismaz** (Vanguard/Riot politikasi). Bu bir surucu eksigi degildir.
- **Apple Silicon**'da Boot Camp yoktur; Windows ARM sanal makine ile calisir (12/18).
- **BIOS guncellemesi** sirasinda elektrik kesilmesi anakarti tuglaya cevirebilir; yalnizca
  dogrulanmis model + kesintisiz guc. BitLocker once askiya alinir.

---

## 6b. 23_Oyun_Program_Gereksinimleri - neden ayri kategori?

Kullanici geri bildirimi: *"oyunlar/programlar icin de gereken ne varsa"*. Surucu katalogu
tek basina yetmez; **runtime** katmani bunu tamamlar:

| Runtime | Ne zaman gerekir |
|---|---|
| DirectX June 2010 | D3D9 oyunlari, `d3dx9_*.dll` hatalari (Steam oyunlarinin cogu) |
| VC++ 2015-2022 (x64 + x86) | `MSVCP140.dll` / `VCRUNTIME140.dll` - en yaygin iki DLL hatasi |
| VC++ 2005-2013 | 2014 oncesi oyunlar (her yil ayri paket) |
| .NET 3.5 / 4.8.1 / 8-9 | Eski programlar, bazi launcher'lar, mod araclari |
| Vulkan Runtime | Emulatorler (RPCS3), DXVK, bazi Unity oyunlari |
| OpenAL / PhysX / XNA | Ses ve fizik kullanan spesifik oyunlar |
| WebView2 | Xbox uygulamasi, EA/Ubisoft launcher pencereleri |
| Media Feature Pack | Windows **N** surumleri (medya bilesenleri yok) |
| Gaming Services | Game Pass / Xbox oyunlari acilmiyorsa |

## 7. Bilerek katalog disi birakilanlar

| Sey | Neden |
|---|---|
| KMS/crack/aktivasyon araclari | Yasadisi; Windows lisansi gerekir |
| Ucuncu taraf "driver pack" siteleri | Reklam/zararli yazilim riski |
| Kernel hile/anti-cheat atlatma | Ban + guvenlik riski |
| Modifiyeli GPU BIOS | Karti tuglaya cevirir |
| "AI driver updater" abonelikleri | Yanlis surucu + tuzak |
| Secure Boot kiran bootloader'lar | Guvenlik zinciri; yalnizca acik onay + geri donus |

---

## 8. Dogrulama ekran goruntusu yerine: raporlar

| Rapor | Nerede |
|---|---|
| `SURUCU_EKLENDI_RAPORU.txt` | USB koku (ekleme sonrasi) |
| `Surucu_Kapsam_Raporu.txt` / `.json` | paket koku (kapsam testi) |
| `Suruculer\_Loglar\kurulum_<tarih>.log` | her pnputil/kurucu cagrisi |
| `Masaustu\Surucu_Raporu.txt` | kalan `!` aygitlar + surucu sayisi |

Bu dort dosya olmadan "tamam" denmez; denetim bunlarin uzerinden yapilir.

---

## 9. Hizli komutlar (istersen)

```powershell
# Ekosistemi USB'ye ekle (hicbir sey silinmez)
.\scripts\Surucu_Ekosistemi_Topla.ps1 -UsbDrive G

# Sadece paket icinde hazirla (USB'ye yazma)
.\scripts\Surucu_Ekosistemi_Topla.ps1 -NoUsbWrite

# Kapsam + donanim eslesmesini denetle
.\scripts\Surucu_Kapsam_Dogrula.ps1
```

```bat
:: USB'de surucu merkezi
Suruculer\0_SURUCU_MERKEZI.bat
```

---

*Bu belge ve katalog, `araclar/katalog_uret.py` + `araclar/pslex.py` ile uretilir/denetlenir.
Katalog elle de duzenlenebilir; sema: `surucu-ekosistemi/v1`.*

---

## 10. Denetim: bu paket nasil dogrulanir?

PowerShell calistirmadan (Linux/macOS/CI'da da) uygulanan dort kapili denetim:

```bash
bash araclar/denetle.sh
```

| Kapi | Araç | Ne yakalar |
|---|---|---|
| 1 | `araclar/pslex.py` | Kapanmamis tirnak, here-string, parantez dengesizligi |
| 2 | `araclar/pslint.py` | **P1** `@{ }` içinde değişken ataması (PS derlemez), **P2** boş koşul, **P3** `$Matches` sırası, **P7** `-not -match`, **P9** katalogdaki "yerel" eylemin motorda karşılığı yok, **P10** menüde duyurulan tuşun kodda dalı yok |
| 3 | katalog denetimi | Şema, 24 kategori, 30 kapsam sınıfı, tekrar eden id, https zorunluluğu, boş `kesif`/`kapsam_notu` |
| 4 | kodlama | `.ps1` UTF-8 BOM, `.bat` CRLF, `.sh` LF + 0755 |

> **Neden bu kadar önemli:** v6.0 geliştirilirken `return [pscustomobject]@{ $x = ... }`
> kalıbı menüyü **her kayıt açılışında** kıracaktı; `I=indir K=kur` ipucu ise hiç
> uygulanmayan tuşları vaat ediyordu. İkisi de bu dört kapıdan geçmez. Yani paket
> "çalışıyor" iddiasını **kendi denetimini geçerek** kazanıyor.

Katalog yeniden üretmek için:

```bash
cd araclar && python3 katalog_uret.py     # suruculer.json'u 254 kayıttan üretir
```

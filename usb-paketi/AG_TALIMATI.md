# Çoklu Kurulum & Acil Kurtarma USB'si — AG Devir ve Kurulum Talimatı

> **GÜNCEL SÜRÜM: v4 (04.12.2026)** — Ghost Win10 + Win11 birlikte, `Cift_Boot\` sihirbazı ve 55 kısayolun tek-tık kurulumu eklendi. Doğrudan **[Bölüm 11](#11-v4--win10--win11-bir-arada-sıfır-sorun-çift-boot--55-programlık-tek-tık-kurulum-04122026)** bölümüne bakabilirsin.


> **Amaç:** Tek USB'den istenirse **sadece Ghost Windows 10**, istenirse **sadece Linux Mint**, istenirse **ikisini yan yana (dual-boot)** kurabilmek; Windows çöktüğünde **Hiren's BootCD PE (Mini Windows)** açıp **7-Zip, veri kurtarma, yedekleme, şifre sıfırlama** araçlarını kullanabilmek.
>
> Tüm linkler ve SHA-256 değerleri **4 Aralık 2026** tarihinde resmî kaynaklardan doğrulanmıştır.

---

## 1. Donanım Gereksinimi
- **USB Bellek:** En az 32 GB USB 3.0+ (sistem yedekleri de USB'de tutulacaksa 64 GB önerilir).
- **Hedef PC:** Intel/AMD 64-bit işlemci. Hiren's BootCD PE için UEFI ve en az 4 GB RAM gerekir.
- **Uyarı:** Adım 1'deki Ventoy kurulumu USB'deki her şeyi siler; hedef PC'de bölüm silme/biçimlendirme öncesi kişisel dosyalar yedeklenmelidir.

## 2. Otomatik Hazırlık (Sırayla Çalıştır)
Paketi bir klasöre çıkar ve sırayla çalıştır:

| Sıra | Dosya | Ne yapar? |
|---|---|---|
| 1 | `1_Ventoy_Indir_ve_Ac.bat` | Ventoy 1.1.19'u indirir, SHA-256 doğrular, çıkarır ve `Ventoy2Disk.exe`'yi açar. **Option → Secure Boot Support** işaretle, **MBR** kalsın → **Install**. |
| 2 | `2_USB_Klasorlerini_Kur.bat` | USB harfini sorar; `ISO`, `Suruculer`, `Programlar`, `Yedekler`, `_Linkler` klasörlerini ve `ventoy\ventoy.json` dosyasını (UTF-8 BOM'suz) oluşturur. Hiçbir dosyayı silmez. |
| 3 | `3_Bu_PC_Suruculerini_Yedekle_YONETICI.bat` | **Format atmadan önce hedef PC'de çalıştır!** `pnputil` ile çalışan tüm 3. parti sürücüleri `Suruculer\00_Bu_PC_Yedek` içine aktarır. Marka/modeli okuyup `Suruculer\BU_PC_RESMI_SURUCU_SAYFASI.url` ve `Donanim_Bilgisi.txt` üretir. |
| 4 | `4_ISO_ve_Programlari_Otomatik_Indir.bat` | `9` = hepsi: Mevcut Ghost ISO'nu pencereden seçtirir → `ISO\Ghost_Win10.iso` olarak kopyalar; ardından Mint, Hiren's, Rescuezilla, GParted, 7-Zip 26.06 ve SDIO'yu indirip doğrular. |

> **SDIO (Snappy Driver Installer Origin) notu:** `Suruculer\06_SDIO_Offline` içindeki `SDIO_x64_*.exe` açıldığında **sadece Network (LAN/Wi-Fi) paketlerini** indir. Tüm sürücü paketleri ~77 GB'tır, USB'yi doldurma!

## 3. USB'deki Son Klasör Yapısı
```text
Ventoy (E:)
├── BENI_OKU.txt / AG_TALIMATI.md
├── ISO/                                  ← Ventoy menüsü sadece burayı tarar
│   ├── Ghost_Win10.iso
│   ├── LinuxMint_22.3.iso
│   ├── HBCD_PE_x64.iso
│   ├── rescuezilla-2.6.2-64bit.resolute.iso
│   └── gparted-live-1.8.1-6-amd64.iso
├── Suruculer/
│   ├── 00_Bu_PC_Yedek/                   (pnputil yedeği)
│   ├── 01_Chipset/  02_LAN_WiFi/  03_Ekran_Karti/  04_Ses_Bluetooth/  05_RST_VMD/
│   ├── 06_SDIO_Offline/
│   ├── BU_PC_RESMI_SURUCU_SAYFASI.url
│   ├── Donanim_Bilgisi.txt
│   └── Suruculeri_Topluca_Yukle_YONETICI.bat
├── Programlar/
│   ├── 7-Zip_Portable/                   (kurulumsuz 7za.exe + kütüphaneler)
│   └── Kurulumlar/                       (7z2606-x64.exe vb.)
├── Yedekler/                             (Rescuezilla / AOMEI sistem imajları)
├── _Linkler/                             (A_Kurulum_ISO, B_Suruculer_Driver, C_Format_Sonrasi_Programlar .url dosyaları)
└── ventoy/
    ├── ventoy.json                       (Türkçe menü, Türkçe Q klavye, ana menü süresiz bekler, 10 sn ikincil normal boot)
    └── themes/GhostRescue/               (v3 ikonlu grafik tema + Türkçe alt açıklama)
```

## 4. Bilgisayara Kurulum Senaryoları
**Ortak başlangıç:** PC'yi USB takılıyken başlat → Boot Menu (`F12` / `F11` / `F9` / `F8` / `Esc`) → **`UEFI: <USB adı>`** seç → Ventoy menüsünden seçim yap (ana menü sen seçene kadar bekler; Enter sonrası `10 sn` içinde normal modda başlar).

### A) Sadece Windows 10 (Ghost Toolbox)
1. `[1] Windows 10 (Ghost Toolbox) - Kurulum` seç.
2. Özel (Custom) kurulum → hedef diski/bölümü seç (bölüm silersen veriler gider).
3. Kurulum bitince USB'den `Suruculer\Suruculeri_Topluca_Yukle_YONETICI.bat` çalıştır → sonra `Programlar\Kurulumlar` içinden 7-Zip ve diğer uygulamaları kur.
4. Ghost sürümlerde Defender / Windows Update kapalı olabilir; gerekiyorsa Ghost Toolbox'tan etkinleştir, etkinleştirmeyi kontrol et.

### B) Sadece Linux (veya kurmadan deneme)
1. `[2] Linux Mint 22.3` seç → canlı masaüstü açılır (kurmadan Wi-Fi/ses/ekran test edilir).
2. **Install Linux Mint** → diskin tamamı Linux olacaksa **"Diski sil ve kur"**.

### C) Windows + Linux Yan Yana (Dual-Boot)
1. **Önce Windows 10'u kur.**
2. Windows'ta `Win + R` → `diskmgmt.msc` → **C:** sağ tık → **Birimi Küçült** → en az **60.000–100.000 MB** küçült. Alan **Ayrılmamış (Unallocated)** kalsın; Windows'ta yeni birim oluşturma!
3. Windows'ta **Hızlı Başlat**'ı kapat (*Güç Seçenekleri → Güç düğmelerinin yapacaklarını seçin → Hızlı başlatmayı aç tikini kaldır*) ve **BitLocker / Cihaz Şifrelemesi** açıksa kurtarma anahtarını yedekleyip duraklat.
4. USB'den yine **`UEFI:`** modunda `[2] Linux Mint 22.3` aç → kurulumda **"Windows Boot Manager'ın yanına kur"** seç.
   - Çıkmazsa manuel bölümlemede **ayrılmamış** alanda `ext4` kök (`/`) oluştur; mevcut **EFI** bölümünü biçimlendirme/silme.
5. Açılışta **GRUB** menüsünden Linux veya Windows seçilir.

## 5. Sorun Giderme
- **Secure Boot hatası / mavi MOK ekranı:** BIOS'tan geçici `Secure Boot = Disabled` yap **veya** `Allow Microsoft 3rd Party UEFI CA` açıp ilk açılışta Ventoy anahtarını tanıt (Enroll key). (`https://www.ventoy.net/en/doc_secure.html`)
- **"Windows'un yanına kur" görünmüyor:** USB `UEFI:` ile açılmamıştır, Windows Hızlı Başlat açıktır veya BitLocker aktiftir.
- **Linux ISO normal modda açılmazsa:** Ventoy menüsünde `Ctrl + r` (GRUB2 modu) ile dene.
- **Ghost / özel Windows ISO normal modda takılırsa:** `w` (wimboot) yalnızca resmî ISO'lar içindir. Bunun yerine `[3] ACIL KURTARMA (Hiren's)` aç → Mini Windows'ta Ghost ISO'yu bağla (Mount) → **WinNTSetup** ile ISO içindeki `sources\install.wim` (veya `install.esd`) dosyasını seçip diske kur.
- **Kurulumda NVMe SSD görünmüyor:** Intel VMD/RST açık olabilir; `Suruculer\05_RST_VMD` içindeki ilgili sürücüyü "Sürücü yükle" ekranından göster.
- **Bilgisayardaki kurulu Windows açılmıyor ama disk sağlam:** Ventoy menüsünde `F4 (LocalBoot) → Search and boot Windows` dene.
- **İkonlu / arka planlı tema (v3 dahili):** `ventoy\themes\GhostRescue\` otomatik kurulur ve `ventoy.json` ile bağlanır. Grafik tema yüklenemezse veya metin moduna geçmek istersen Ventoy menüsünde `F7` bas.

## 6. Doğrulanmış İndirme Kaynakları ve SHA-256
| Dosya | Resmî Kaynak | SHA-256 |
|---|---|---|
| Ventoy 1.1.19 Windows | https://github.com/ventoy/Ventoy/releases/latest | `08c5b2ffabcb81da89eb24fc3607842cb58ada3ee67579f16682208aef685b00` |
| Linux Mint 22.3 Cinnamon | https://www.linuxmint.com/edition.php?id=326 | `a081ab202cfda17f6924128dbd2de8b63518ac0531bcfe3f1a1b88097c459bd4` |
| Hiren's BootCD PE v1.0.8 | https://www.hirensbootcd.org/download/ | `8c4c670c9c84d6c4b5a9c32e0aa5a55d8c23de851d259207d54679ea774c2498` |
| Rescuezilla 2.6.2 (resolute) | https://github.com/rescuezilla/rescuezilla/releases/latest | `20dfdad31d3da56b8dd3978159721f19071916f65e123003a850fdecec85ae3f` |
| GParted Live 1.8.1-6 | https://gparted.org/gparted-live/stable/CHECKSUMS.TXT | `d789c38779f0d6f7026c12f44c2c52a04f66e28a1aea7d51f3045ad1bbf28411` |
| 7-Zip 26.06 x64 | https://www.7-zip.org/ | `9b697f65ecc2d9b0152f5ee96d72dde522a7827690349d9307935dacf40f42ec` |
| SDIO 2.0.8.891 | https://www.glenn.delahoy.com/snappy-driver-installer-origin/ | Resmî ZIP (betik arşiv bütünlüğünü açarak test eder) |

*Not: Windows 10 ücretsiz desteği 14 Ekim 2025'te sona erdi; Windows 10 kullanılacaksa **Ayarlar → Windows Update** üzerinden bireysel ESU kaydı (12 Ekim 2027'ye kadar güvenlik yamaları) değerlendirilmelidir.*


---

## 7. AG Tam Otomatik (Etkileşimsiz) Mod — v2
AG'nin insan sorusu beklemeden çalışması için `AG_TAM_OTOMATIK_YONETICI.bat` ve `manifest.json` eklendi.

**Kullanıcı AG'ye yalnızca `AG_PROMPT_KOPYALA.txt` dosyasını verir.** Örnek çağrılar:
```bat
:: USB'yi silip Ventoy kurar, tum araclari indirir/dogrular, suruculeri yedekler:
AG_TAM_OTOMATIK_YONETICI.bat -UsbDrive E -ConfirmUsbWipe

:: Elindeki (veya indirdigin) Ghost 7z/ISO dosyasini resmi MD5 ile dogrulayip ekler:
AG_TAM_OTOMATIK_YONETICI.bat -UsbDrive E -GhostPath "C:\Indirilenler\WIN10.PRO.AIO.U44.X64.(WPE).7z"

:: Yanina Fido ile taze link uretip resmi Windows 10 Turkce ISO da indirir:
AG_TAM_OTOMATIK_YONETICI.bat -UsbDrive E -OfficialWin 10tr

:: Ghost Spectre U32-2'yi Pixeldrain API'den tiklamadan indirip resmi ISO MD5 ile dogrular:
AG_TAM_OTOMATIK_YONETICI.bat -UsbDrive E -ConfirmUsbWipe -IncludeGhostU32

:: USB'ye hic dokunmadan tum agaci AG_Calisma\USB_Hazir_Agac altina hazirlar:
AG_TAM_OTOMATIK_YONETICI.bat -NoUsbWrite
```
- **Çıkış kodları:** `0` = her şey tamam (Ghost dahil), `2` = yalnızca Ghost resmî dosyası bekleniyor, `1` = hata.
- **Rapor:** `AG_Calisma\USB_HAZIRLIK_RAPORU.json` ve USB üzerinde `_Linkler\USB_HAZIRLIK_RAPORU.json`.
- **Güvenlik kilidi:** USB'de Ventoy yoksa `-ConfirmUsbWipe` olmadan asla format atmaz; `BusType` USB olmayan diski reddeder; birden fazla USB takılıysa `auto` yerine açık harf ister.

## 8. Ghost Spectre / Ghost Toolbox Windows 10 — Doğrulanmış Resmî Bağlantılar (04.12.2026)
- **Resmî sürüm merkezi:** https://ghostclouds.win/wp/g-w10-aio-x64/ (en güncel: **03.12.2026 — AIO Update 44, Build 19045.7850**)
- **Neden düz `curl` linki yok?** Resmî aynalar (UsersDrive / DataVaults) geri sayım + form POST kullanır. Üçüncü taraf bloglardaki "direkt" veya küçük `SETUP.EXE` indiricileri güvenli değildir; Ghost Spectre'ın kendi dokümanı da GoShare reklamlarından indirmemeyi söyler ve **MD5 doğrulamasını şart koşar**.

| Sürüm | Resmî Doküman (ayna linkleri burada) | 7z MD5 | Çıkan ISO MD5 |
|---|---|---|---|
| **U44** PRO U44 / HOME U13 (19045.7850) | https://docs.google.com/document/d/159NoAn8C3D9P_Vz8qxEZyyVoUD9EylmP5Zt3vHB8OCs/edit | `9b51f6ca29cee3b0eb6cbc97e9533d9c` | `f19df96cda27b973558bb3f924c7f481` |
| **U43** PRO U43 / HOME U12 (19045.7811) | https://docs.google.com/document/d/1g8t1v1otsbWl6F_Lltdmtk1ep6G5gCHXXF46VTLD_PY/edit | `41828fcf26af0f58c13fec5d969ab20c` | `59c1d03f6adb93380dbcf2a97b6a47c9` |
| **U32-2** PRO / HOME (19045.6456) | https://docs.google.com/document/d/1w9yCR_xmRtbFwgWjmWcpH8_QvVlkKmsXDWwWZJjmLBM/edit | `7af481d0e3a06fa027058e61884c3192` | PRO `b513142ed62d77fe4817160c4c9672e8` · HOME `190dd85f2054bcfe7369d363d5a47ddc` |

- **Tıklamasız doğrudan Ghost indirme (U32-2 Pixeldrain API):** `https://pixeldrain.com/api/file/wpz6y8xG` (boyut `4701873347` bayt, SHA-256 `22eac1940f1af814103c9c296fc9da2c292ee7169b691a932e73137258fa839c`). `AG_TAM_OTOMATIK_YONETICI.bat -IncludeGhostU32` parametresiyle AG hiç tıklamadan indirir; arşivi açıp **içindeki ISO'nun MD5'ini resmî PRO/HOME değeriyle** karşılaştırır, uyuşmazsa reddeder. Pixeldrain ücretsiz IP başına günde 6 GB transfer limiti uygular.

- **U44 doğrudan ayna sayfaları:** `https://usersdrive.com/afn9oad9q3d1.html` | `https://datavaults.co/gfb6a788gh4p/WIN10.PRO.AIO.U44.X64.(WPE).7z`
- **Ghost Toolbox Rev11 (güncel sunucu):** `https://app.mediafire.com/folder/ah5dx9u740rp8` — arşiv şifresi: `ghost1234` (eski Toolbox sürümleri yalnızca Japonya IP ile çalışıyordu; Rev11 güncel sunucu kullanır).
- **Önemli BIOS notu:** Ghost Spectre'ın resmî dokümanı, WPE+ ISO'yu USB'den kurmadan önce BIOS'ta **Secure Boot'un kapatılmasını** önerir.
- **Sen kendin indirip kalıcı otomatik link yapmak istersen:** Ghost `.7z`/`.iso` dosyasını bir kez kendi Google Drive'ına yükle → "Linki bilen herkes görüntüleyebilir" yap → AG'ye `-GhostUrl "<Drive linki>"` ver. Betik büyük dosya onayını çözüp indirir ve resmî MD5 ile doğrular.

## 9. Ek Otomatik Doğrulanan Bileşenler (v2)
| Bileşen | URL / Kaynak | Doğrulama |
|---|---|---|
| 7zr.exe + 7z2606-extra.7z (kurulumsuz 7za) | https://github.com/ip7z/7zip/releases/tag/26.06 | `7zr`: `e80db2dad715a6c5adabe292d31ed54e11f4e9b99ca349827b50573b175891bc` · `extra`: `396c180f12d2247c24b0b1fcd482c6fc2a2700f61211ffede1061dd971f5e104` |
| VC++ Redist x64 / x86 (evergreen) | `https://aka.ms/vs/17/release/vc_redist.x64.exe` · `https://aka.ms/vs/17/release/vc_redist.x86.exe` | Sürüm değişebildiği için sabit hash yerine **Microsoft Authenticode imza kontrolü** |
| Fido v1.72 (pakete gömülü, değiştirilmemiş) | https://github.com/pbatard/Fido | `89a26b4a8be2721e610ba3f563ec44024e6cf7975938ee5b61d624d2bfbf4643` |
| Ventoy CLI kurulum | `Ventoy2Disk.exe VTOYCLI /I /PhyDrive:<N>` | `cli_done.txt == 0` kontrolü (varsayılan MBR + Secure Boot destekli + exFAT) |


---

## 10. v3 Eksiksiz Tamamlama — 128 GB Tek Görevli Kurtarma & Kurulum USB'si
Mevcut USB'yi **silmeden** tamamlamak için: `AG_EKSIKSIZ_TAMAMLA_YONETICI.bat -UsbDrive G`

### Hiren's BootCD PE 1.0.8 zaten neleri içeriyor? (Tekrar indirilmedi)
- **Kurulum / Açılış:** WinNTSetup 5.3.3, BootIce, EasyBCD, Lazesoft Windows Recovery
- **Yedekleme / İmaj:** AOMEI Backupper 7.3.3, Macrium Reflect PE 7.3, Acronis (yalnızca geri yükleme trial), Drive Snapshot, Lazesoft Disk Image
- **Bölümleme:** DiskGenius 5.5, AOMEI Partition Assistant 10.2, EaseUS Partition Master, Macrorit
- **Veri Kurtarma:** Recuva, PhotoRec 7.2, TestDisk 7.2, DMDE 4.0.6, ReclaiMe, Puran, Linux Reader (ext4 okuma)
- **Disk Sağlığı / Silme:** Victoria 5.37, CrystalDiskInfo, GSmartControl, HDDScan, HDTune, Eraser, VeraCrypt
- **Donanım / Sistem:** CPU-Z, GPU-Z, HWiNFO, Speccy, Sysinternals Suite, Total Commander, Registry Backup, Regshot
- **Şifre / Lisans:** Windows Login Unlocker, NT Password Edit, Lazesoft Password Recovery, ShowKeyPlus
- **Ağ / Diğer:** PENetwork, Chrome, Firefox ESR, AnyDesk, WinSCP, PuTTY, 7-Zip, Notepad++, VLC, TreeSize, Rufus, SumatraPDF, McAfee Stinger

### v3 ile eklenen gerçek eksikler (04.12.2026 doğrulamalı)
| Kategori | Eklenen | Kaynak / Doğrulama |
|---|---|---|
| RAM / XMP testi | **Memtest86+ v9.10** (03.12.2026) → `ISO/memtest86plus_9.10_x64.iso` | `memtest.org` ZIP SHA-256 `cdac22082bda1ad1514fe1b0c102c96acde9c7d6f19228bbddd0edf5652af88c` (yedek GRUB ZIP `404b4be7…`) |
| Bozuk GRUB / çift-sistem açılışı | **Super Grub2 Disk 2.06s4 multiarch** → `ISO/supergrub2-2.06s4-multiarch.iso` | SourceForge resmî `SHA256SUMS`: `d26ee9cda990051fbe4c2b367659df5156a130a7ada29f0b4fb0e65928d8ebab` |
| Güvenli disk silme | **ShredOS 0.43.1 x86_64 (nwipe)** → `ISO/shredos-0.43.1-x86_64.iso` | GitHub `sha256:d0ffb8d7b346289db93094dbf1d2a64692b7f7cb179cc1ca76b74fdffbac1414` |
| Resmî Windows yedekleri | **Win10 22H2 TR** + **Win11 TR** → `ISO/Win10_22H2_TR.iso`, `ISO/Win11_TR.iso` | Gömülü Fido v1.72 taze MS URL + boyut + `7za l` (`sources/boot.wim` + `install.wim/esd`) kontrolü |
| İkonlu grafik ana menü | **`ventoy/themes/GhostRescue`** + `menu_tip` + güvenli varsayılan (`HBCD_PE_x64.iso`) | Özel 1080p arka plan + 13 sınıf ikonu + her ISO için Türkçe alt açıklama; mevcut `ventoy.json` yedeklenip birleştirilir |
| Masaüstü taşınabilir araçlar | CrystalDiskInfo **9.9.5** (reklamsız ZIP), Everything **1.4.1.1032**, Notepad++ **8.9.9.1**, HWiNFO **8.60**, Rufus **4.16p** | Sabit SHA-256 (`1a4cb60b…`, `698df475…`, `cbcefa34…`, `8351a56c…`); HWiNFO için ZIP + `HWiNFO64.EXE` Authenticode kontrolü |
| MSI B550 GAMING GEN3 (MS-7B86) | Resmî BIOS **7B86vPB4** (2026-08-21) + AMD B550 / Realtek / NVIDIA / AMD GPU kısayolları + AMD RAID notu | `download.msi.com` SHA-256 `a8e755911b631d4956ed000b676bc0f6f494f2d739a2b172c19c9d1c0a819f19` + `ONCE_OKU_BIOS_UYARISI.txt` |
| Format sonrası & güvenlik | `Format_Sonrasi\` (sürücü+7-Zip+VC++ kurucu, `winget` paket listesi, Ghost sağlık kontrolü), `Yedekler\Acilis_BitLocker_Registry_Yedekle_YONETICI.bat`, `WinPE_DRVLOAD_Inf_Yukle.bat`, `Dosya_Hash_Kontrol.bat`, `SDIO Backup Drivers 1.5.0` | Yerel Microsoft araçları (`pnputil`, `bcdedit`, `manage-bde`, `reg`, `Checkpoint-Computer`, `winget`) |

### Bilerek eklenmeyenler (nedenleri)
- **Crack / KMS / lisans kırıcılar, keylogger/şüpheli "activator" araçları:** Güvenlik ve lisans nedeniyle kesinlikle yok.
- **NirSoft şifre/anahtar toplayıcılar:** Defender'da sürekli yanlış pozitif/hack-tool uyarısı üretir; HBCD PE içindeki meşru kurtarma araçları yeterlidir.
- **77 GB'lık tam SDIO paketi:** 128 GB belleği boşuna doldurur; yalnızca gerektiğinde Network paketi indirilir. Kalan ~80+ GB alan Rescuezilla/AOMEI sistem imajları (`Yedekler\`) için boş bırakılır.

---

## 11. v4 — Win10 + Win11 Bir Arada, Sıfır Sorun Çift Boot & 55 Programlık Tek Tık Kurulum (04.12.2026)

### 11.1 Aynı USB'de Ghost Win10 + Ghost Win11
- Tek non-destrüktif komut: `.\AG_EKSIKSIZ_TAMAMLA_YONETICI.bat -UsbDrive G`
  (İndirdiğin `G-W11.P.24H2.U20.WPE64` dosyası `İndirilenler`, `Masaüstü` veya `G:\` kökündeyse otomatik bulunur;
  farklı yerdeyse `-GhostWin11Path "D:\...\G-W11.P.24H2.U20.WPE64"` ekle. En güncel U33 için `-IncludeGhostWin11U33`.)

| Ghost Win11 24H2 Sürümü | Arşiv Boyutu | Arşiv SHA-256 (Pixeldrain) | Resmî 7z MD5 | Çıkan ISO MD5 (şifre `24h2`) |
|---|---|---|---|---|
| **U20 PRO** (20.10.2025 · 26100.6899) | `5.397.850.244` B | `42396bd1ace7f6cd942f51893b69472e34b1db3b8cc7bd59fe19de79759976b0` | `4c14f28018912feb1b5105f890d64503` (+`f726bed41eea273fc233bf62e705b589`) | `4da53ee2e986534fd3a68c0129f6d539` |
| **U21 PRO** | — | — | `47300a46add44a9edc1181b071b29b10` | `c1e29c020cc2151a318c253d058596b0` |
| **U33 PRO** (22.11.2026 · 26100.9974) | `5.849.254.802` B | `328fede7a7e134854e9e7c2579c1a9c91e29fb9814a41dd2e1a465d8f58b75f2` | `39db2b1405700930684090de26405766` | `81e1b4d67316b3415aee32133f83f946` |

- Dört aşamalı kontrol: (1) arşiv SHA-256/MD5 → (2) `24h2` ile 7za çıkarma → (3) iç ISO resmî MD5 → (4) USB'ye kopyalanan ISO MD5. Geçici 5 GB çıkarma `C:` doluysa USB üzerinde yapılır ve bitince silinir.
- **USB kapasitesi:** Ghost Win10 + Ghost Win11 + resmî Win10/11 TR + HBCD PE + Linux Mint + kurtarma ISO'ları birlikte ~30–34 GB tutar. Tümünü + sistem imajlarını rahat taşımak için **64 GB veya 128 GB** USB önerilir (senin 128 GB belleğin fazlasıyla yeter).

### 11.2 Çift Boot Sihirbazı (`Cift_Boot\Cift_Boot_Sihirbazi_YONETICI.bat`)
| Menü | Ne yapar? | Güvenlik kilidi |
|---|---|---|
| **[1] Kurulum Öncesi Alan Ayır** | Seçtiğin NTFS bölümünü (C: veya D:) küçültüp sonunda **Ayrılmamış Alan** bırakır (Linux: 100 GB, 2. Windows: 150 GB öneri) | `chkdsk /scan` → MBR diskte durur (GPT şart) → `Get-PartitionSupportedSize` sınırı → kaynakta en az 40 GB boş kalır → BitLocker anahtarı `Yedekler\`'e yazılır + koruma askıya alınır → BCD yedeği → `KUCULT` onayı. **Bölüm silme/formatlama yok.** |
| **[2] Sadece Rapor** | UEFI/Legacy, GPT/MBR, Secure Boot, TPM, Fast Startup, BitLocker, küçültme sınırları | Salt-okunur; hiçbir ayara dokunmaz (`-SadeceRapor`) |
| **[3] Kurulum Sonrası Onarım** | Linux saat kayması için `RealTimeIsUniversal=1`, `HiberbootEnabled=0`, `bcdedit displaybootmenu yes` + 15 sn, eksik 2. Windows için `bcdboot X:\Windows /s S: /f UEFI /addlast`, GRUB `os-prober` / Super Grub2 talimatı | Önce `bcdedit /export` yedeği; EFI'ye verdiği geçici harfi `finally` bloğunda geri kaldırır |
| **[4] Ghost Win11 Oyun/Uyumluluk** | UAC (`EnableLUA=1`), TPM 2.0 + Secure Boot (Valorant Vanguard), SVM (LDPlayer), Microsoft imzalı **WebView2 Runtime**, Print Spooler, Xbox/Store servisleri | UAC'yi kapatmaz; WebView2 yalnız Microsoft Authenticode geçerse kurulur |

**Kritik sıra kuralları:**
1. Win10 + Win11 kuracaksan **önce Win10, sonra Win11** (tersi yapıldıysa [3] menüsü `bcdboot /addlast` ile düzeltir).
2. Windows + Linux kuracaksan **önce Windows, sonra Linux**. İkisi de **UEFI + GPT** olmalı.
3. Kurulum ekranında yalnızca **Ayrılmamış Alan** seçilir; mevcut **EFI System Partition asla silinmez/biçimlendirilmez**.
4. Mint 22 / Ubuntu 24.04+ GRUB menüsünde Windows çıkmazsa: `echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a /etc/default/grub && sudo update-grub`

### 11.3 Masaüstündeki 55 Kısayol — Tek Tık Kurulum (`Format_Sonrasi\4_Kisisel_55_Program_Tek_Tik_Kurulum_YONETICI.bat`)
Katalog: `Format_Sonrasi\kisisel_programlar.json` (v5'te **62 katalog adımı** = orijinal 55 kısayol + 24 yeni v5 aracı; PWA paketi 7 kısayol üretir).

| Kategori | Kapsadığı kısayollar | Yöntem / Doğrulama |
|---|---|---|
| 1. Sürücü & Donanım | **AMD B550 Chipset 8.11.26.148 (v5)**, NVIDIA App, NVIDIA Broadcast, MSI Afterburner (+RTSS), CPU-Z, CrystalDiskInfo, Twinkle Tray 1.17.2, HidHide 1.5.230, DS4Windows 3.9.9 (aktif schmaldeo fork), TURZX UsbMonitor, Ghost Toolbox | NVIDIA/MSI kurulum anında resmî sayfadan taze link + Authenticode; Broadcast **yalnız RTX** varsa; Twinkle SHA-256 `04714c95…`; HidHide SHA-256 `f4bbbcb8…` (winget CI); DS4Windows GitHub canlı varlık boyutu `4248352` + digest kontrolü; HidHide DS4Windows'tan önce kurulur |
| 2. Tarayıcı & PWA | Brave, Chrome, Opera GX + **Google Keep, Instagram, TikTok, YouTube, Google Docs, Sheets, Slides** | winget + resmî doğrudan yedek; PWA'lar `--app=` ile `Ortak Masaüstü\Programlar` klasörüne gerçek uygulama kısayolu olarak yazılır |
| 3. Ağ & Uzak | Tailscale, Parsec | `Tailscale.Tailscale`, `Parsec.Parsec` + resmî MSI/EXE imza kontrolü |
| 4. İletişim & P2P | Discord, AyuGram 7.2.9, Nicotine+ 3.3.11 | AyuGram SHA-256 `69aab831…`, Nicotine+ SHA-256 `27508b0e…` |
| 5. Medya & İndirme | mpv.net 7.1.2.0, foobar2000, Subtitle Edit 5.4.0 (+.NET), Pear YouTube Music 3.12.1, FDM, **YouTube_Indirici** | mpv.net `d9ad12a9…`, SE `d7f83a1b…`, Pear `ddc87114…`; YouTube_Indirici = **yt-dlp 2026.11.23** (`622ed480…`) + **FFmpeg 9.1** (`835b9a73…`) ile `C:\Tools\YouTube_Indirici\YouTube_Indirici.vbs` (MP4 / MP3 / Playlist / `-U` güncelleme) |
| 6. Oyun & Yayın | Steam, Epic Games, Riot Client (LoL/Valorant), Playnite 10.66, OBS 33.0.3, Insights Capture (Overwolf), LDPlayer 9 veya 14 Beta | Playnite `3af3eb1e…`, OBS `700be33c…`; Insights resmî `insights.gg` Overwolf imzalı; LDPlayer resmî `setup.ldrescdn.com` (9 kararlı varsayılan, 14 isteğe bağlı — çakışma kilidi var) |
| 7. Geliştirici & Bulut | Antigravity IDE (Google), Antigravity Tools 5.0.5, Google Drive | `Google.AntigravityIDE` + resmî Google yedek; Antigravity Tools MSI SHA-256 `f5223217…` (3. parti açık kaynak olduğu not edilir) |
| **8. Uzman Bakım & Gizlilik (v5)** | WinUtil 26.11.13 (yerel), O&O ShutUp10++ 3.7.1143, privacy.sexy 0.13.8, PowerToys 0.102.3290, FanControl V287, OpenRGB 1.1, LibreHardwareMonitor 0.9.6, LocalSend 1.19.0, BCUninstaller 6.3, UniGetUI 2026.3.6, Hasleo Backup Free 6.0.2, WizTree 4.34, BleachBit 6.0.6, ShareX 22.5.0, GPU-Z 2.72.0, NVCleanstall 1.19.0, qBittorrent 5.3.1 | GitHub digest veya Microsoft winget CI SHA-256 kilidi; portable EXE'ler `portable_to` ile kurulur; kurulan araçlar kendi kendine sistem ayarı DEĞİŞTİRMEZ |
| **9. Arayüz & Oyun Modları (v5 — Kapalı)** | Windhawk 1.7.3, ExplorerPatcher, Open-Shell 4.4.198, ReShade 6.8.0, DLSS Swapper 1.2.7.0, CapFrameX 1.9.2 + PresentMon 2.6.0 | `ui_shell_conflict_check` (EP/Open-Shell/StartIsBack/StartAllBack çakışma kilidi); ReShade `do_not_precache_license` (USB'ye gömülmez) + X.509 thumbprint `58969020…C49F` + anti-cheat uyarısı |
| 10. İsteğe Bağlı (Kapalı) | **AAF Optimus Audio** 11.10.10066.1 (739 MB modifiye Realtek DCH) | Sadece `-IncludeAAF` veya `AAFONAY` + gerçek `VEN_10EC` Realtek donanımı varsa; önce INF yedeği + geri yükleme noktası; SHA-256 `1f2702bc…` |
| 11. Hariç Tutulan | **Hydra Launcher** | Korsan oyun aracı olduğu için hiçbir koşulda indirilmez/kurulmaz |

**Ek komutlar:**
- Ön indirme (kurmadan önbelleğe al): `.\4_Kisisel_55_Program_Tek_Tik_Kurulum_YONETICI.bat -SadeceIndir -HepsiniKur`
- USB hazırlarken önbelleğe al: `.\AG_EKSIKSIZ_TAMAMLA_YONETICI.bat -UsbDrive G -OnbellegeProgramlar`
- Sadece hata verenleri tekrar dene: `.\4_Kisisel_55_Program_Tek_Tik_Kurulum_YONETICI.bat -Uygulamalar id1,id2`
- Oyun kayıtları (format öncesi & sonrası): `Format_Sonrasi\5_Oyun_Kayitlari_Ludusavi_Yedekle_Geri_Yukle.bat` → yedek konumu `Yedekler\Oyun_Kayitlari_Ludusavi`


---

## 12. v5 Mimarisi: Öngörülemeyen Senaryolar, WinUtil ve Windows+Linux Altyapısı (04.12.2026)

### 12.1 Format Öncesi Dijital Hayat Yedeği (`Format_Oncesi\` + `Yedekler\0_FORMAT_ONCESI_TAM_HAZIRLIK_YONETICI.bat`)
- **Tek menü**: `[1]` Dijital Hayat → `[2]` Ludusavi save → `[3]` BCD/BitLocker/Registry → `[4]` INF yedeği kontrolü → `[5]` Çift Boot sihirbazı; `[9]` hepsini sırayla çalıştırır.
- `Format_Oncesi_Dijital_Hayat_Yedekle.ps1` 10 aşamada `Yedekler\Dijital_Hayat_<PC>_<damga>` altına yazar:
  1. **Tüm sabit disklerin** BitLocker koruyucuları (`manage-bde -protectors X: -get`) — C: dışı şifreli diskte 48 haneli parola okunamazsa **kırmızı uyarı** verir.
  2. Wi-Fi profilleri (`netsh wlan export profile key=clear`) + okunur `02_WiFi_Sifreleri_OKU.txt`.
  3. BIOS gömülü OEM anahtarı (`OA3xOriginalProductKey`), `slmgr /dli` ve `/xpr`, anakart seri no.
  4. Kurulu program listesi (CSV/TXT), `winget export --include-versions`, Store AppX ve Scoop listeleri.
  5. Chromium yer imlerini **Netscape HTML**'e dönüştürür; yüklü eklentilerin `manifest.json` + `_locales` adlarını çözüp **mağaza bağlantılı HTML** üretir. Firefox `bookmarkbackups/*.jsonlz4` + `key4.db/logins.json/cert9.db` kopyalar. **DPAPI sınırı**: Chromium `Login Data`/`Cookies` yeni kurulumda çözülmez → rehber Sync/CSV uyarısı verir.
  6. Steam `libraryfolders.vdf` + tüm kütüphane yolları + `sharedconfig.vdf`/`localconfig.vdf`, Epic `*.item` manifestleri, Riot `RiotClientInstalls.json`, GOG kayıtları, XboxGames kökleri.
  7. OBS, Playnite, mpv/mpv.net, Afterburner `Profiles` (undervolt), FanControl `*.json`, DS4Windows, OpenRGB `*.orp`, qBittorrent config + `BT_backup` (`.fastresume`), ShareX, PowerToys, Windows Terminal, Notepad++, Everything, Twinkle Tray, VS Code/Cursor/Antigravity ayarları.
  8. `~/.ssh` (`_GIZLI_TUT` uyarısıyla), `.gitconfig`, `.wslconfig`, PowerShell profili, Sticky Notes `plum.sqlite`, kullanıcı font listesi.
  9. Statik IP/DNS, yazıcılar, `net use`/SMB eşlemeleri, AnyDesk ID, değiştirilmiş `hosts`, Microsoft dışı zamanlanmış görevler.
  10. `bcdedit /enum all` + (yöneticiyle) `bcdedit /export`, görev çubuğu sabitlenenler ve otomatik `0_ONCE_OKU_GERI_YUKLEME_REHBERI.txt`.

### 12.2 Kurulum Sırası: Ventoy `auto_install` ve `persistence` Güvenlik Kilitleri (`Ortak.ps1` → `Set-VentoyConfig`)
- Şablonlar `sablon\ventoy\answer_files\`:
  - `Win10_Win11_Guvenli_Kurulum.xml`: yalnızca `specialize` → `Microsoft-Windows-SecureStartup-FilterDriver` **`PreventDeviceEncryption=true`** + `Turkey Standard Time`. `<DiskConfiguration>` / `<ImageInstall>` / `<ProductKey>` **yoktur** → disk/bölüm seçimi %100 manueldir.
  - `Win11_TPM_Bypass_VE_YerelHesap.xml`: yalnızca `/ISO/Win11_TR.iso` için; ek olarak `LabConfig` (TPM/SecureBoot/RAM bypass), `BypassNRO=1` ve `HideOnlineAccountScreens=true`. B550'de normalde gerekmez.
- `Set-VentoyConfig` yalnızca **ISO ve şablon USB'de gerçekten mevcutsa** `auto_install` üretir; mevcut kullanıcı kayıtları dahil her kayda **`autosel = 0` ve `timeout = 0`** zorlar ve yazmadan önce JSON'u geri okuyup doğrular. (Ventoy'da `autosel` verilmezse varsayılan **1**'dir — bu tuzak kapatılmıştır.)
- `persistence` yalnızca hem ISO hem `.dat` backend dosyası USB'de mevcutsa eklenir (`autosel=0`, `timeout=0`).

### 12.3 WinUtil & İnce Ayar Merkezi (`Format_Sonrasi\6_WinUtil_ve_Ince_Ayar_Merkezi_YONETICI.bat`)
- `WinUtil_Guvenli_Baslat.ps1`:
  - Sabit sürüm `26.11.13` (`winutil.ps1`, 1.309.739 B, SHA-256 `e9d05a59d564b4fbb61fcfa1a594504a0f81e8d27c787119e72a99b57ddbe66d`); sırasıyla `C:\Tools\WinUtil` → USB `Programlar\Tasinabilir\WinUtil` → resmî GitHub indirme. Hash tutmazsa **çalıştırmaz**.
  - `-EnGuncelSurumuIndir` yalnızca GitHub `releases/latest` varlığı `sha256:` **digest** yayımladıysa kabul eder; yoksa sabit sürüme düşer.
  - Ghost Spectre / eksik Store / eksik Spooler algılayıp Superlite uyarısı basar (Toplu Debloat/Xbox/Store/WebView2 kaldırma yasak listesi).
  - Açılmadan önce `Checkpoint-Computer` (`WinUtil_Oncesi_<ts>`) + tüm hizmetlerin `Start` DWORD değerlerini Unicode `.reg` (`Servisler_Start_Once.reg`) + `Servisler_Once.csv` + `Gorevler_Once.csv` + `Policies` `.reg` dışa aktarımı + tek tık `1_TIKLA_Servisleri_Geri_Al_YONETICI.bat` üretir (`C:\Tools\WinUtil\Yedekler\WinUtil_Oncesi_<ts>\`).
  - WinUtil alt süreçte çalışır; kapandığında önce/sonra `StartMode` farklarını `Degisen_Servisler_Raporu.txt` olarak açar.
- Aynı menüden O&O ShutUp10++ (`ea279042…`), privacy.sexy (`0bb77a78…`), Sophia Script (W11 `13ff055b…` / W10 `ecc11da7…`) ve pratik karar rehberi açılır.

### 12.4 B550 Çevrimdışı Sürücüler ve Acil Kurtarma
- `Suruculer\5_MSI_B550_Cevrimdisi_Suruculer_Indir_YONETICI.bat`: `download.msi.com/dvr_exe/mb/realtek_pcielan_w11.zip`, `realtek_pcielan_w10.zip`, `realtek_audio_N_APO3.zip` + `drivers.amd.com/drivers/amd_chipset_software_8.11.26.148.exe`. MSI ZIP'lerinde açık SHA-256 olmadığından **WHQL `.cat` Authenticode** doğrulanır ve gerçekleşen SHA-256 `DOGRULAMA_RAPORU.txt`'ne yazılır; AMD EXE `Advanced Micro Devices` imzası şarttır.
- `Format_Sonrasi_Kur.ps1` (Adım 1) `00_Bu_PC_Yedek` sonrası Ethernet hâlâ yoksa imzalı çevrimdışı LAN INF'yi dener; yoksa **Android USB Tethering** acil planını gösterir.
- `Suruculer\WinPE_ve_Siyah_Ekran_Kurtarma_Komutlari.txt`: `DISM /RevertPendingActions`, ExplorerPatcher `dxgi.dll` devre dışı bırakma / `rstrui /offline`, `bcdboot /addlast` ve UEFI onarımı, çevrimdışı `sfc`/`chkdsk`.

### 12.5 Linux Öncesi / Sırası / Sonrası (`Linux_Kurulum_Sonrasi\`)
- `Linux_Kurulum_Sonrasi.sh` (**LF**, `0755`; v5.1'de `ortak_baslat.sh` üzerinden çift tıklanınca kendi terminalini açar; elle `bash` yazılmaz): Mint/Ubuntu/Debian (`apt`), Fedora (`dnf`), Arch (`pacman`), openSUSE (`zypper`) algılar.
  - `[1]` güncelleme + kodekler + RPM Fusion; `[2]` **Timeshift ilk snapshot** (NVIDIA'dan önce); `[3]` NVIDIA + **Secure Boot MOK enroll** (Fedora `kmodgenca`/`mokutil --import`, Arch `sbctl` notu, Valorant/LoL Linux'ta çalışmaz uyarısı); `[4]` `sensors-detect` + **CoolerControl** (kurulum betiği `/tmp`'ye iner, onayla çalışır; `fancontrol` servisi kapatılır) + **MSI Nuvoton `nct6687d-dkms` / `nct6683 force=1`** + USB'deki OpenRGB AppImage'i **SHA-256 `d556c227…` doğrulayıp `~/.local/bin`'e** kopyalar + `i2c-dev`; `[5]` Steam + MangoHud + gamemode + Heroic + ProtonUp-Qt (NTFS Proton `compatdata` tuzağı uyarısı); `[6]` GRUB `os-prober` + `timedatectl set-local-rtc 1` + `powercfg /h off` NTFS notu.
- `Ventoy_Kalici_Bellek_Olustur.sh`: dış betik indirmeden `dd` + `mkfs.ext4 -L casper-rw` ile `mint_casper_rw.dat` üretir (FAT32'de otomatik 3584 MB tavanı; önce `/tmp`'de oluşturup tek parça kopyalar, `sync` eder) ve gömülü Python ile `ventoy.json` `persistence` kayıtlarını idempotent biçimde `autosel=0, timeout=0` kilitli günceller.
- `ISO\netboot.xyz.iso` (multiarch, 4.1 MB, `6b2420bc…`) ve `ISO\netboot.xyz-sb.iso` (Secure Boot shim, 2.6 MB, `8e76056e…`) `AG_Eksiksiz_Tamamla.ps1` tarafından otomatik indirilir ve USB'ye kopyalandıktan sonra tekrar hash doğrulanır.

### 12.6 v5 Taşınabilir Araçlar ve Parametreler
- `AG_Eksiksiz_Tamamla.ps1` varsayılan olarak `v5_manifest.json` içindeki 24 paketi (WinUtil, LocalSend Win+Linux+Android APK, FanControl, OpenRGB Win+Linux AppImage, LibreHardwareMonitor, BleachBit, OOSU10, GPU-Z, PresentMon CLI, Sophia W10/W11 + KeePassXC Win/Linux, PeaZip Win/Linux, Ludusavi Linux, ProtonUp-Qt, RustDesk Win/Linux, Krokiet Win/Linux) SHA-256 + (varsa) Authenticode kontrolüyle USB'ye kurar; `-SkipV5Tasinabilirler` ile atlanabilir.
- Kullanıcının mevcut `G:` USB'sinde **asla `-ConfirmUsbWipe` çalıştırılmaz**; 67 INF ve mevcut ISO/yedekler korunur.


### 12.7 v5.1 Çift Tıkla & Komutsuz Katman
- USB kökü: `0_BASLA_USB_ANA_MENU_YONETICI.bat` -> `_Menu\Usb_Ana_Menu.ps1` (A/B/C/D gruplu Türkçe ana menü; `Sync-UsbTemplates` `_Menu`, `Programlar` ve kök menüyü **birleştirerek** kopyalar — indirilen ikililer silinmez).
- Tek tek seçim: `Kisisel_Programlar_Kurulum.ps1` `[U]` ekranı (numara/aralık `44-49` ile aç-kapat, `[AK]` yalnızca açık kaynak filtresi, her uygulamada `lisans` + `ne_ise_yarar`, sonunda başarısız adımları `[E]` ile otomatik yeniden deneme).
- Taşınabilir merkez: `Programlar\tasinabilir_araclar.json` + `Tasinabilir_Araci_Baslat.ps1` (ondemand indirme + SHA-256/Authenticode + yalnızca donanım araçlarında `-Verb RunAs`) + 18 Türkçe açıklamalı `.bat`.
- Linux: `Linux_Kurulum_Sonrasi\ortak_baslat.sh`, `linux_araclari.tsv` (bağımlılıksız TSV), `00_BASLA_LINUX_ANA_MENU.sh` (zenity/kdialog grafik liste + terminal yedeği), 8 araç `.sh`/`.desktop` çifti. Staging: `~/.cache/usb-tasinabilir/<id>_<sha12>`, AppImage `--appimage-extract` ile `libfuse2`/`noexec` bağımsız.
- Kurtarma/Çift Boot: `Suruculer\WinPE_Kurtarma_Sihirbazi_YONETICI.bat` (saf CMD, `[E/H]` onaylı) ve `Cift_Boot` `[6]` + etkileşimli `hiberfil.sys` çözümü.


---

## 13. SURUCU EKOSISTEMI v6.0 — eksiksiz surucu katalogu (05.12.2026)

**Neden:** "Windows abuk sabuk bir surucu istiyor" sorunu tek tek aramakla cozulmez.
v6.0 tum Windows/Linux surucu evrenini **kategori kategori** tek merkeze toplar ve
**kapsam matrisi** ile "hangi donanim -> hangi kategori" eslemesini kanitlar.

**Yapi**
- `Suruculer\suruculer.json` -> 24 kategori / 254 kayit / 30 donanim sinifi (sema: `surucu-ekosistemi/v1`)
- `Suruculer\scripts\SurucuEkosistemi.ps1` -> indirme + SHA-256 + Authenticode + pnputil + gercek dogrulama
- `Suruculer\scripts\Suruculer_Menu.ps1` -> tek tikla menu (A/E/H/M/L + kategoriler)
- `Suruculer\0_SURUCU_MERKEZI.bat` -> Windows giris noktasi (UAC)
- `S_SURUCU_EKOSISTEMI.bat` -> USB kokunden tek tik
- `SURUCU_KAPSAM_TESTI.bat` -> sema + kapsam + bu makinenin HWID'leri ile PASS/FAIL
- `AG_SURUCU_EKOSISTEMI_EKLE.bat` -> mevcut Ventoy USB'sine **silmeden** ekler

**Garantiler**
1. Hicbir sey silinmez (5 ISO, 67 INF, Yedekler korunur; rapor: `SURUCU_EKLENDI_RAPORU.txt`).
2. Dosya butunlugu: SHA-256 (varsa zorunlu) + Authenticode imzaci adi.
3. "Kuruldu" yalnizca `pnputil /enum-drivers` + `Get-PnpDevice` kaniti varsa yazilir.
4. Kaynaklar yalnizca ureticinin kendi sitesi / resmi GitHub deposu / resmi CDN.
5. Her kurulumdan once geri yukleme noktasi.

**Komutlar**
```powershell
.\scripts\Surucu_Ekosistemi_Topla.ps1 -UsbDrive G   # USB'ye ekle (silmez)
.\scripts\Surucu_Ekosistemi_Topla.ps1 -NoUsbWrite   # sadece pakette hazirla
.\scripts\Surucu_Kapsam_Dogrula.ps1                 # kapsam + HWID testi
```

**Sinirlar (durust):** kapali OEM suruculeri (dokunmatik/parmak izi/guc) yalnizca marka
sayfasindan gelir -> kategori 10 + 19 (HWID -> Update Catalog). Surucu dosyalari telif ve
boyut nedeniyle pakete gomulmez; katalog adres + dogrulama zinciridir.

**Bilerek yok:** KMS/crack, 3. parti driver-pack siteleri, kernel cheat, modifiyeli GPU BIOS.

# KURULUM MERKEZİ — tek pencere, tik at, kur

Windows kurulduktan sonra açtığın **program**. CMD penceresi değil: pencereli arayüz,
sol tarafta kategori, ortada tik atılacak liste, altta "SEÇİLENLERİ KUR".

```
USB kökü:  0_KURULUM_MERKEZI.bat        <- çift tıkla (tek yol)
Ana menü:  [K]  KURULUM MERKEZİ
```

---

## Ne var içinde (hepsi doğrulanmış, uydurma yok)

| Kaynak | Ne | Sayı | Nasıl doğrulandı |
|---|---|---|---|
| `kurulum_katalogu.json` | Kurulacak **programlar** | **89** | Her winget kimliği `microsoft/winget-pkgs` deposunda `manifests/...` yolu sorgulanarak VAR/YOK denendi |
| `suruculer.json` | **Sürücü** kataloğu | **254** kayıt / 24 kategori | v6'dan devralındı, 30 kapsam sınıfı |
| `cevrimdisi.json` | USB'de **hazır dosya** | 46 kayıt / 3.73 GB | 17 sabit URL + sha256, 9 API, 19 sayfa |
| `hazir_araclar.json` | **GitHub projeleri** | **38 proje** (31 Windows + 18 Linux) | GitHub Releases API canlı; sürüm + boyut + sha256 (API `digest`) |

Karşılık gelen hazır projeler — yani tekerleği yeniden icat etmiyoruz:

- **winutil** (67.158 ★) — Windows kurulum sonrası tek tık; program menüsünde "Winutil aç" düğmesi
- **UniGetUI** (27.500 ★) — winget/scoop/choco için GUI
- **Win11Debloat** (64.468 ★) — gereksiz Windows bileşenlerini temizler
- **Rufus / Ventoy / balenaEtcher** — ISO yazma
- **KeePassXC / ClamAV** — güvenlik
- **Duplicati / restic / Kopia / Syncthing** — yedek
- **LocalSend / Tailscale** — ağ
- **Playnite / Steam / Heroic / Lutris** — oyun
- **OBS / HandBrake / mpv / VLC** — medya
- **Everything / 7-Zip / Notepad++ / PowerToys / ShareX** — günlük araçlar

> Not: 38 projenin 5'i sürüm dosyası yayınlamıyor (Scoop, Tailscale, Files…). Onlar
> listede **"GitHub sayfası açılır"** olarak duruyor — sessizce yok sayılmıyor.

---

## Nasıl çalışır

**1. Sol taraftan kategori seç**

```
★ ÖNERİLEN (çekirdek)      <- 22 program: herkesin isine yarar
TUM PROGRAMLAR             <- 89'un tamamı
RUNTIME / ARAC / GUVENLIK / YEDEK / AG / OYUN / MEDYA / OFIS / GELISTIRICI
--- SURUCULER (254) ---    <- 24 kategori, 254 kayıt
--- CEVRIMDISI (USB'de var) ---
--- HAZIR ARACLAR (GitHub) ---
--- SISTEM ---             <- onarım: SFC, DISM, chkdsk, ağ sıfırlama, disk raporu
```

**2. Tik at** — kutucuğa bas. Satırdaki **"Aç"** düğmesi o öğeyi hemen çalıştırır
(seçmeden, tek başına).

**3. "SEÇİLENLERİ KUR"** — sırayla kurar, alttaki günlüğe yazar.

Kategoriler arası geçişte **seçimler korunur** — programları bir kategoriden, sürücüleri
başka kategoriden seçip tek seferde kurabilirsin.

---

## İnternet var / yok

Program üst sağda bunu **gösterir**, tahmin etmez:

| Durum | Davranış |
|---|---|
| **İnternet VAR** | `winget install --id <kimlik> --exact --silent` — Microsoft'un resmi deposu |
| **İnternet YOK** | USB'deki dosyaları açar (`Suruculer\_Cevrimdisi\`), eksikse söyler ve `CEVRIMDISI_INDIRICI.bat`'a yönlendirir |
| **winget YOK** | Uyarır + UniGetUI ile kurulum önerir (App Installer eksikse) |

"Sessiz kurulum" ve "kurulumdan sonra güncelle" kutuları varsayılan olarak işaretli.

---

## Sürücüler

`SURUCU: Kategoriler` → bir kategoriye bas → o kategorinin 254 kaydı listelenir.
Her kaydın `yöntem` alanı ne olacağını söyler:

- `github` / `direct` → doğrudan indirme adresi
- `page` → üreticinin sayfası açılır (çünkü üretici her sürümde bağlantıyı değiştiriyor —
  sabit adres yazmak yalan olurdu)
- `yerel` → cihazda çalışan bir eylem (pnputil, ms-settings, sürücü deposu temizliği…)

---

## "Onarım / Bilgi" kategorisi

Bozuk sistem için tek tık (yönetici ister):

| Düğme | Ne yapar |
|---|---|
| SFC | `sfc /scannow` — sistem dosyası onarımı |
| DISM | `DISM /Online /Cleanup-Image /RestoreHealth` — imaj onarımı |
| chkdsk | `chkdsk C: /scan` — yeniden başlatmadan disk taraması |
| Windows Update sıfırla | `SoftwareDistribution` + `catroot2` yeniden adlandırır |
| Ağ sıfırla | `netsh winsock reset` + `ipconfig /flushdns` |
| Donanım tara | `pnputil /scan-devices` |
| Disk temizliği | `cleanmgr` |
| Disk raporu | C:\ altındaki en büyük 20 klasör (salt okunur) |

---

## Güncelleme (sürümler kendiliğinden tazelenir)

```bash
python3 araclar/winget_dogrula.py     # 89 programın winget kimliğini yeniden doğrular
python3 araclar/gh_arac_cek.py        # 38 projenin son sürümünü GitHub'dan çeker
bash araclar/denetle.sh               # hepsini denetler (kapı 3c)
```

`gh_arac_cek.py` her çalıştığında sürüm numarası, dosya adı, boyut ve **sha256**
GitHub API'den yeniden gelir. Arayüzde sabit sürüm yazmıyoruz — JSON'u okuyor.

---

## Dürüst sınırlar

- **Sandbox'ta Windows yok** → WPF arayüzü burada çalıştırılıp ekran görüntüsü alınamadı.
  Sözdizimi `pslex` + `pslint` ile denetlendi (0 hata); XAML `XamlReader` ile yükleniyor.
  İlk çalıştırmada hata olursa `.bat` pencereyi açık tutar ve hata kodunu gösterir.
- **6 winget kimliği bulunamadı** (OpenAL, HWiNFO, AIDA64, Norton VPN, GeForce Experience,
  Butter) → listeye **girmedi**, `yoklar` alanında duruyor.
- **Linux tarafı** aynı pencerede değil: Linux'ta WPF yok. Linux için `hazir_araclar.json`
  içindeki `linux` asset'leri (18 proje) ve `linux-kurulum.sh` kullanılır.
- Program yönetici olarak açılır (sürücü/onarım için gerekli). Sadece program kurmak
  istiyorsan UAC'yi onaylaman yeterli, ek bir şey sormaz.

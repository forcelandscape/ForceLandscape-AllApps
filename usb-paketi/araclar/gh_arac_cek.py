#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""GitHub Releases API'den hazir arac listesini cek ve dogrula.

Tahmin yok: her satir GitHub API'nin canli cevabidir. Surum numarasi, asset adi,
boyut ve sha256 (API 'digest' alani) dogrudan gelir.

Kullanim:
    python3 araclar/gh_arac_cek.py            # hepsini yenile
    python3 araclar/gh_arac_cek.py --kuru      # yazmadan goster

Cikti: sablon/Suruculer/hazir_araclar.json  (schema: hazir-araclar/v2)
"""
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request

# ---------------------------------------------------------------- repo listesi
# (repo, kategori, platform, ne_ise_yarar)
# platform: "win" | "linux" | "ikisi"
REPOLAR = [
    # --- Windows kurulum/canlandirma sonrasi, tek tik -------------------------
    ("ChrisTitusTech/winutil", "ARAC", "win",
     "Windows kurulum sonrasi tek tik: debloat, program kurulumu, onarim, guncelleme"),
    ("Raphire/Win11Debloat", "ARAC", "win",
     "Windows 11/10 gereksiz uygulama, reklam ve telemetri temizligi"),

    # --- Paket yoneticileri ---------------------------------------------------
    ("marticliment/UniGetUI", "PAKET", "win",
     "winget/scoop/choco/pip/npm icin tek arayuz (GUI)"),
    ("ScoopInstaller/Scoop", "PAKET", "win",
     "Kurulum gerektirmeyen tasinabilir program yoneticisi"),
    ("chocolatey/choco", "PAKET", "win",
     "Windows paket yoneticisi (kurumsal ortamda yaygin)"),
    ("microsoft/winget-cli", "PAKET", "win",
     "winget komut satiri (Microsoft Store uzerinden kurulum)"),

    # --- Surucu araclari ------------------------------------------------------
    ("lostindark/DriverStoreExplorer", "SURUCU", "win",
     "Surucu deposu temizligi ve eski surucu silme (RAPR)"),
    ("OpenTabletDriver/OpenTabletDriver", "SURUCU", "ikisi",
     "Wacom/Huion/XP-Pen icin acik kaynak tablet surucusu"),
    ("Nefarius/ViGEmBus", "SURUCU", "win",
     "Sanal oyun kolu surucusu (DS4, x360 emulasyonu)"),
    ("nefarius/HidHide", "SURUCU", "win",
     "HID aygit gizleme (oyun/uygulama cakismasi icin)"),
    ("dorssel/usbipd-win", "SURUCU", "win",
     "USB cihazi ag uzerinden paylasma (WSL2 dahil)"),
    ("fwupd/fwupd", "SURUCU", "linux",
     "Linux firmware guncelleme (LVFS uzerinden BIOS/SSD/cevre birimi)"),

    # --- ISO yazma ------------------------------------------------------------
    ("pbatard/rufus", "ARAC", "win", "ISO'yu USB'ye yazma (Windows kurulum medyasi)"),
    ("ventoy/Ventoy", "ARAC", "ikisi", "Coklu ISO USB: format atmadan ISO kopyala ve ac"),
    ("balena-io/etcher", "ARAC", "ikisi", "ISO/SD karta yazma (Linux+Windows, dogrulamali)"),

    # --- Guvenlik -------------------------------------------------------------
    ("keepassxreboot/keepassxc", "GUVENLIK", "ikisi", "Sifre kasasi (tamamen yerel, bulut yok)"),
    ("Cisco-Talos/clamav", "GUVENLIK", "ikisi", "Acik kaynak antivirus (dosya tarama)"),

    # --- Yedek / senkron ------------------------------------------------------
    ("Duplicati/Duplicati", "YEDEK", "win", "Sifreli yedekleme (bulut + yerel, GUI)"),
    ("restic/restic", "YEDEK", "ikisi", "Hizli sifreli yedek (komut satiri, her platform)"),
    ("kopia/kopia", "YEDEK", "ikisi", "Artimli sifreli yedek (GUI + CLI)"),
    ("syncthing/syncthing", "YEDEK", "ikisi", "Cihazlar arasi surekli dosya senkronu (sunucusuz)"),
    ("mutagen-io/mutagen", "YEDEK", "ikisi", "Gelistirici dosya senkronu (iki yonlu)"),

    # --- Ag -------------------------------------------------------------------
    ("localsend/localsend", "AG", "ikisi", "Ayni agda cihazlar arasi dosya gonderme (AirDrop benzeri)"),
    ("tailscale/tailscale", "AG", "ikisi", "Sifir kurulumlu ozel ag (WireGuard tabanli)"),

    # --- Medya ----------------------------------------------------------------
    ("obsproject/obs-studio", "MEDYA", "ikisi", "Ekran kaydi ve canli yayin"),
    ("HandBrake/HandBrake", "MEDYA", "ikisi", "Video donusturme ve sikistirma"),
    ("mpv-player/mpv", "MEDYA", "ikisi", "Hafif, her formati acan oynatici"),

    # --- Oyun -----------------------------------------------------------------
    ("JosefNemec/Playnite", "OYUN", "win", "Tum oyun kutuphanelerini tek arayuzde toplar"),
    ("Heroic-Games-Launcher/HeroicGamesLauncher", "OYUN", "ikisi", "Epic/GOG/Amazon oyunlari (Linux + Windows)"),
    ("lutris/lutris", "OYUN", "linux", "Linux oyun yoneticisi (Wine/Proton)"),
    ("doitsujin/dxvk", "OYUN", "linux", "DirectX 9/10/11 -> Vulkan cevirici (Linux/Steam Deck)"),

    # --- Editor / gelistirici -------------------------------------------------
    ("notepad-plus-plus/notepad-plus-plus", "ARAC", "win", "Gelismis metin editoru"),
    ("microsoft/PowerToys", "ARAC", "win", "Microsoft'un resmi uretkenlik araclari toplulugu"),
    ("ShareX/ShareX", "ARAC", "win", "Ekran goruntusu/kayit + paylasim"),
    ("WerWolv/ImHex", "ARAC", "ikisi", "Hex editor (buyuk dosya destekli)"),
    ("files-community/Files", "ARAC", "win", "Modern dosya yoneticisi (sekmeli)"),
    ("DevToys-app/DevToys", "ARAC", "win", "Gelistirici kucuk araclari (JSON, hash, base64)"),

    # --- Disk / sistem bilgisi ------------------------------------------------
    ("dbrgn/tealdeer", "ARAC", "linux", "Komut ornekleri (tldr) hizli basvuru"),
]

HEDEF = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                     "..", "sablon", "Suruculer", "hazir_araclar.json")

# ---------------------------------------------------------------- secim kurallari
# Coklu platform paketleri ve sembol/checksum dosyalari asla secilmez.
COP = re.compile(
    r"(?i)(sha256|sha1|sha512|md5|checksum|\.sig$|\.asc$|\.pdb$|pdb\.zip|symbols|"
    r"debug|license|\.xml$|\.json$|\.txt$|\.yml$|\.yaml$|\.zsync$|policies|"
    r"dependencies|compat\.json|\.nupkg$|\.snupkg$|\.appx$|\.blockmap$|\.sha256$|"
    r"w64-mingw32|^mingw|completions_|LICENSE|CHANGELOG|README)"
)

LINUX_OS = re.compile(r"(?i)(linux|\.deb$|\.rpm$|\.appimage|\.flatpak|\.snap$|\.tar\.(gz|xz|zst)$)")
WIN_OS = re.compile(r"(?i)(windows|win(32|64|[-_])|\.exe$|\.msi$|\.msixbundle$|\.msix$)")
DIGER_OS = re.compile(
    r"(?i)(android|\.apk$|darwin|macos|\.dmg$|freebsd|illumos|netbsd|openbsd|"
    r"solaris|dragonfly|\.pkg$|ios|\.ipa$)"
)

WIN_TIP = [
    (r"(?i)(setup|installer|install|kurulum).*\.exe$", 45),
    (r"(?i)\.msixbundle$", 40),
    (r"(?i)\.exe$", 38),
    (r"(?i)\.msi$", 36),
    (r"(?i)\.zip$", 24),
    (r"(?i)\.7z$", 22),
    (r"(?i)\.ps1$", 34),
]
LINUX_TIP = [
    (r"(?i)\.bz2$", 26),
    (r"(?i)^(tealdeer|restic|kopia|syncthing)-linux", 30),
    (r"(?i)\.appimage$", 40),
    (r"(?i)\.deb$", 38),
    (r"(?i)\.flatpak$", 34),
    (r"(?i)\.rpm$", 30),
    (r"(?i)\.snap$", 28),
    (r"(?i)\.tar\.gz$", 26),
    (r"(?i)\.tar\.xz$", 24),
    (r"(?i)\.zip$", 20),
]


def mimari(ad):
    """x64 / x32 / arm ayrimi. 'windows-x86-64' ve 'amd64' x64 sayilir."""
    a = ad.lower()
    # hem x64 hem arm64 geciyorsa: x64 oncelikli (tek paket hepsini destekliyor)
    if re.search(r"(x86[-_]64|amd64|x64|win64)", a) and re.search(r"(arm64|aarch64|arm[-_]?64)", a):
        return "x64"
    if re.search(r"(arm64|aarch64|arm[-_]?64|armv8|armv7h?|arm32|arm[-_]?v7|\barm\b|aarch32)", a):
        return "arm"
    if re.search(r"(x86[-_]64|amd64|x64|win64|64[-_]?bit)", a):
        return "x64"
    if re.search(r"(386|i386|x86[-_]32|win32|\bx86\b|32[-_]?bit)", a):
        return "x32"
    return "belirsiz"


def _tip_puani(ad, tablo):
    for kalip, v in tablo:
        if re.search(kalip, ad):
            return v
    return 0


def sec(assets, platform):
    """platform 'win' veya 'linux'. En uygun asset'i (veya None) dondurur."""
    aday = []
    for a in assets:
        ad = a["ad"]
        if COP.search(ad):
            continue
        diger = DIGER_OS.search(ad)
        if diger:
            continue
        if platform == "win":
            if LINUX_OS.search(ad) or re.search(r"(?i)(mingw|libmpv)", ad):
                continue
            tip = _tip_puani(ad, WIN_TIP)
            if not WIN_OS.search(ad) and not re.search(r"(?i)\.(zip|7z|ps1)$", ad):
                continue
        else:
            if re.search(r"(?i)(\.exe$|\.msi$|\.msixbundle$|windows|mingw|pdb)", ad):
                continue
            tip = _tip_puani(ad, LINUX_TIP)
            if not tip:
                continue
        m = mimari(ad)
        if m == "arm":
            continue          # bu paket 64-bit x86 hedefli
        p = tip
        if m == "x64":
            p += 50
        elif m == "x32":
            p -= 15
        elif m == "belirsiz":
            p += 4
        if p >= 20:
            aday.append((p, a))
    if not aday:
        return None
    aday.sort(key=lambda x: (-x[0], -x[1]["indirme"]))
    return aday[0][1]


# ---------------------------------------------------------------- API
def token():
    for k in ("GH_TOKEN", "GITHUB_TOKEN"):
        if os.environ.get(k):
            return os.environ[k]
    try:
        return subprocess.check_output(["gh", "auth", "token"], text=True, stderr=subprocess.DEVNULL).strip()
    except Exception:
        return ""


def get(url, tok):
    req = urllib.request.Request(url, headers={
        "Authorization": "Bearer " + tok,
        "Accept": "application/vnd.github+json",
        "User-Agent": "surucu-ekosistemi/7.0",
    })
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def main():
    kuru = "--kuru" in sys.argv
    tok = token()
    if not tok:
        print("HATA: GitHub token yok (GH_TOKEN veya 'gh auth login')", file=sys.stderr)
        return 1

    kayitlar, hata = [], []
    for repo, kat, platform, aciklama in REPOLAR:
        try:
            d = get("https://api.github.com/repos/%s/releases/latest" % repo, tok)
        except urllib.error.HTTPError as e:
            if e.code == 404:
                hata.append("%s: release yok (404)" % repo)
            else:
                hata.append("%s: HTTP %d" % (repo, e.code))
            continue
        except Exception as e:
            hata.append("%s: %s" % (repo, e))
            continue

        assets = []
        for a in d.get("assets", []):
            assets.append({
                "ad": a["name"],
                "boyut_mb": round(a["size"] / 1048576.0, 2),
                "url": a["browser_download_url"],
                "sha256": (a.get("digest") or "").replace("sha256:", ""),
                "indirme": a.get("download_count", 0),
            })

        win = sec(assets, "win") if platform in ("win", "ikisi") else None
        lin = sec(assets, "linux") if platform in ("linux", "ikisi") else None
        if not win and not lin:
            # asset yayinlamayan projeler: sayfa kaydi olarak TUT (yalnizca sayfa acilir)
            kayitlar.append({
                "repo": repo,
                "proje": repo.split("/")[-1],
                "surum": d.get("tag_name", ""),
                "yayin": (d.get("published_at") or "")[:10],
                "platform": platform,
                "kategori": kat,
                "ne_ise_yarar": aciklama,
                "url_sayfa": d.get("html_url", ""),
                "asset_sayisi": len(assets),
                "windows": None,
                "linux": None,
                "sayfa": True,
                "assetler": assets[:10],
            })
            print("SAYFA %-42s %-13s (asset yok -> sayfa)" % (repo, d.get("tag_name", "")))
            continue

        kayitlar.append({
            "repo": repo,
            "proje": repo.split("/")[-1],
            "surum": d.get("tag_name", ""),
            "yayin": (d.get("published_at") or "")[:10],
            "platform": platform,
            "kategori": kat,
            "ne_ise_yarar": aciklama,
            "url_sayfa": d.get("html_url", ""),
            "asset_sayisi": len(assets),
            "windows": win,
            "linux": lin,
            "assetler": assets[:10],
        })

        def _ad(x):
            return "%s %s" % (x["ad"], "%5.1f MB" % x["boyut_mb"]) if x else "-"
        print("OK  %-46s %-13s win: %-44s linux: %s"
              % (repo, d.get("tag_name", ""), _ad(win), _ad(lin)))

    veri = {
        "schema": "hazir-araclar/v2",
        "surum": "7.0.0",
        "tarih": "2026-12-05",
        "kaynak": "GitHub Releases API (canli)",
        "kural": ("Her kayit gercek API cevabidir. sha256 alani GitHub'in 'digest' "
                  "alanindan gelir; bos ise indirme sirasinda yerelde hesaplanip "
                  "dogrulanmalidir. arm/32-bit ve sembol/checksum dosyalari secilmez."),
        "guncelleme": "python3 araclar/gh_arac_cek.py",
        "istatistik": {
            "repo": len(kayitlar),
            "windows_asset": sum(1 for k in kayitlar if k["windows"]),
            "linux_asset": sum(1 for k in kayitlar if k["linux"]),
            "hata": len(hata),
        },
        "hatalar": hata,
        "araclar": kayitlar,
    }

    if kuru:
        print("\n(kuru kosu, dosya yazilmadi)")
        return 0

    hedef = os.path.normpath(HEDEF)
    os.makedirs(os.path.dirname(hedef), exist_ok=True)
    with open(hedef, "w", encoding="utf-8") as f:
        json.dump(veri, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("\nyazildi: %s" % hedef)
    print("  %d arac | windows asset: %d | linux asset: %d | hata: %d"
          % (len(kayitlar), veri["istatistik"]["windows_asset"],
             veri["istatistik"]["linux_asset"], len(hata)))
    for h in hata:
        print("  ! " + h)
    return 0


if __name__ == "__main__":
    sys.exit(main())

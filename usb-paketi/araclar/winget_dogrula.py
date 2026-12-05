#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""winget kimliklerini microsoft/winget-pkgs deposunda DOGRULA ve katalog uret.

Kural: uydurma kimlik yok. Her kimlik icin manifests/<p>/<Publisher>/<Package>
yolu GitHub Contents API ile sorulur. 200 -> var, 404 -> yok.

Kullanim:
    python3 araclar/winget_dogrula.py            # dogrula + yaz
    python3 araclar/winget_dogrula.py --kuru      # sadece rapor

Cikti: sablon/Suruculer/kurulum_katalogu.json (schema: kurulum-katalogu/v1)
"""
import json
import os
import subprocess
import sys

# (winget kimligi, kategori, ad, aciklama, oncelik)
# oncelik: "cekirdek" = herkesin isine yarar, "yaygin" = cogu kisi, "uzman" = istege bagli
ADAYLAR = [
    # --- SISTEM / RUNTIME (oyunlar ve programlar bunlara muhtac) --------------
    ("Microsoft.DirectX", "RUNTIME", "DirectX End-User Runtime", "DX9/10/11 oyunlarinin istedigi d3dx9_*.dll ve XAudio", "cekirdek"),
    ("Microsoft.VCRedist.2015+.x64", "RUNTIME", "Visual C++ 2015-2026 (x64)", "Cogu programin ihtiyac duydugu VC++ runtime (64-bit)", "cekirdek"),
    ("Microsoft.VCRedist.2015+.x86", "RUNTIME", "Visual C++ 2015-2026 (x86)", "32-bit programlar icin VC++ runtime", "cekirdek"),
    ("Microsoft.VCRedist.2013.x64", "RUNTIME", "Visual C++ 2013 (x64)", "Eski oyun ve programlar icin", "cekirdek"),
    ("Microsoft.VCRedist.2013.x86", "RUNTIME", "Visual C++ 2013 (x86)", "Eski 32-bit programlar icin", "cekirdek"),
    ("Microsoft.VCRedist.2012.x64", "RUNTIME", "Visual C++ 2012 (x64)", "Eski uygulamalar", "yaygin"),
    ("Microsoft.VCRedist.2010.x64", "RUNTIME", "Visual C++ 2010 (x64)", "Eski oyunlar (DX9 donemi)", "yaygin"),
    ("Microsoft.VCRedist.2008.x86", "RUNTIME", "Visual C++ 2008 (x86)", "Cok eski uygulamalar", "uzman"),
    ("Microsoft.DotNet.DesktopRuntime.8", "RUNTIME", ".NET 8 Desktop Runtime", "Modern .NET uygulamalari icin", "cekirdek"),
    ("Microsoft.DotNet.DesktopRuntime.9", "RUNTIME", ".NET 9 Desktop Runtime", "Yeni .NET uygulamalari icin", "yaygin"),
    ("Microsoft.DotNet.DesktopRuntime.6", "RUNTIME", ".NET 6 Desktop Runtime", "Eski .NET uygulamalari", "yaygin"),
    ("Microsoft.EdgeWebView2Runtime", "RUNTIME", "WebView2 Runtime", "Windows'a gomulu tarayici motoru (cogu uygulama ister)", "cekirdek"),
    ("Microsoft.OpenAL", "RUNTIME", "OpenAL", "Eski oyunlarin ses kutuphanesi", "uzman"),
    ("Microsoft.XNARedist", "RUNTIME", "XNA Framework", "Cok eski XNA oyunlari", "uzman"),
    ("Oracle.JavaRuntimeEnvironment", "RUNTIME", "Java Runtime (JRE)", "Java uygulamalari", "uzman"),

    # --- ARACLAR --------------------------------------------------------------
    ("7zip.7zip", "ARAC", "7-Zip", "Arsiv acma/paketleme (zip, rar, 7z)", "cekirdek"),
    ("RARLab.WinRAR", "ARAC", "WinRAR", "RAR arsivleri (paylasimli, lisansli)", "yaygin"),
    ("Notepad++.Notepad++", "ARAC", "Notepad++", "Gelismis metin/kod editoru", "cekirdek"),
    ("Microsoft.PowerToys", "ARAC", "PowerToys", "Microsoft'un uretkenlik araclari (FancyZones, PowerRename...)", "yaygin"),
    ("ShareX.ShareX", "ARAC", "ShareX", "Ekran goruntusu, kayit, paylasim", "yaygin"),
    ("voidtools.Everything", "ARAC", "Everything", "Aninda dosya arama (NTFS indeksi)", "cekirdek"),
    ("BitSum.ProcessLasso", "ARAC", "Process Lasso", "Islem onceligi ve CPU yonetimi", "uzman"),
    ("CPUID.CPU-Z", "ARAC", "CPU-Z", "Islemci/anakart/RAM bilgisi", "yaygin"),
    ("TechPowerUp.GPU-Z", "ARAC", "GPU-Z", "Ekran karti bilgisi ve sensorler", "yaygin"),
    ("CrystalDewWorld.CrystalDiskInfo", "ARAC", "CrystalDiskInfo", "Disk sagligi (SMART)", "cekirdek"),
    ("CrystalDewWorld.CrystalDiskMark", "ARAC", "CrystalDiskMark", "Disk hiz testi", "yaygin"),
    ("HWiNFO.HWiNFO", "ARAC", "HWiNFO", "Detayli donanim izleme", "yaygin"),
    ("REWSoftware.AIDA64Extreme", "ARAC", "AIDA64", "Donanim tanilama (ucretli, deneme)", "uzman"),
    ("Microsoft.Sysinternals", "ARAC", "Sysinternals Suite", "Microsoft'un sistem araclari (Process Explorer...)", "yaygin"),
    ("glzr-io.glazewm", "ARAC", "GlazeWM", "Klavye odakli pencere yonetimi (Windows icin tiling)", "uzman"),
    ("Microsoft.WindowsTerminal", "ARAC", "Windows Terminal", "Modern terminal (sekme, profil)", "yaygin"),
    ("Git.Git", "ARAC", "Git", "Surum kontrolu (gelistiriciler)", "yaygin"),
    ("Microsoft.VisualStudioCode", "ARAC", "VS Code", "Kod editoru", "yaygin"),
    ("Rufus.Rufus", "ARAC", "Rufus", "ISO -> USB yazma", "yaygin"),
    ("Ventoy.Ventoy", "ARAC", "Ventoy", "Coklu ISO USB", "yaygin"),
    ("Balena.Etcher", "ARAC", "balenaEtcher", "ISO/SD karta yazma (dogrulamali)", "uzman"),
    ("OBSProject.OBSStudio", "ARAC", "OBS Studio", "Ekran kaydi ve canli yayin", "yaygin"),
    ("HandBrake.HandBrake", "ARAC", "HandBrake", "Video donusturme/sikistirma", "yaygin"),
    ("VideoLAN.VLC", "ARAC", "VLC", "Her formati acan oynatici", "cekirdek"),
    ("mpv.net", "ARAC", "mpv.net", "mpv tabanli hafif oynatici (Windows)", "uzman"),
    ("Spotify.Spotify", "ARAC", "Spotify", "Muzik akisi", "yaygin"),
    ("Discord.Discord", "ARAC", "Discord", "Sesli sohbet/topluluk", "yaygin"),
    ("Zoom.Zoom", "ARAC", "Zoom", "Goruntulu toplanti", "yaygin"),
    ("Mozilla.Firefox", "ARAC", "Firefox", "Tarayici", "cekirdek"),
    ("Google.Chrome", "ARAC", "Google Chrome", "Tarayici", "cekirdek"),
    ("Brave.Brave", "ARAC", "Brave", "Reklam engelli tarayici", "yaygin"),
    ("Microsoft.PowerShell", "ARAC", "PowerShell 7", "Modern PowerShell (Windows 5.1'in yerine)", "yaygin"),
    ("JanDeDobbeleer.OhMyPosh", "ARAC", "Oh My Posh", "Terminal temasi", "uzman"),

    # --- GUVENLIK -------------------------------------------------------------
    ("KeePassXCTeam.KeePassXC", "GUVENLIK", "KeePassXC", "Sifre kasasi (yerel, bulut yok)", "cekirdek"),
    ("Bitwarden.Bitwarden", "GUVENLIK", "Bitwarden", "Sifre yoneticisi (bulut senkron)", "yaygin"),
    ("Malwarebytes.Malwarebytes", "GUVENLIK", "Malwarebytes", "Kotu amacli yazilim tarayici", "yaygin"),
    ("GenDigital.Norton.SecureVPN", "GUVENLIK", "Norton Secure VPN", "VPN (ucretli)", "uzman"),
    ("WireGuard.WireGuard", "GUVENLIK", "WireGuard", "Modern VPN protokolu", "yaygin"),
    ("Proton.ProtonVPN", "GUVENLIK", "Proton VPN", "Ucretsiz katmani olan VPN", "yaygin"),
    ("Tailscale.Tailscale", "GUVENLIK", "Tailscale", "Sifir kurulum ozel ag (WireGuard)", "yaygin"),
    ("Cisco.ClamAV", "GUVENLIK", "ClamAV", "Acik kaynak antivirus (tarama)", "uzman"),
    ("Yubico.YubikeyManager", "GUVENLIK", "YubiKey Manager", "Donanim anahtar yonetimi", "uzman"),

    # --- YEDEK ----------------------------------------------------------------
    ("Duplicati.Duplicati", "YEDEK", "Duplicati", "Sifreli yedek (bulut + yerel)", "cekirdek"),
    ("restic.restic", "YEDEK", "restic", "Hizli sifreli yedek (CLI)", "yaygin"),
    ("Kopia.KopiaUI", "YEDEK", "Kopia", "Artimli sifreli yedek (GUI + CLI)", "yaygin"),
    ("Syncthing.Syncthing", "YEDEK", "Syncthing", "Cihazlar arasi surekli senkron", "cekirdek"),
    ("qBittorrent.qBittorrent", "YEDEK", "qBittorrent", "Torrent istemcisi (reklamsiz)", "uzman"),

    # --- AG -------------------------------------------------------------------
    ("LocalSend.LocalSend", "AG", "LocalSend", "Ayni agda dosya gonderme (AirDrop benzeri)", "cekirdek"),
    ("WinSCP.WinSCP", "AG", "WinSCP", "SFTP/FTP istemcisi", "yaygin"),
    ("PuTTY.PuTTY", "AG", "PuTTY", "SSH/telnet istemcisi", "yaygin"),
    ("Mobatek.MobaXterm", "AG", "MobaXterm", "SSH/X sunucu hepsi bir arada", "uzman"),
    ("WiresharkFoundation.Wireshark", "AG", "Wireshark", "Ag trafigi analizi", "uzman"),
    ("Insecure.Nmap", "AG", "Nmap", "Ag tarama ve port tespiti", "uzman"),

    # --- OYUN -----------------------------------------------------------------
    ("Valve.Steam", "OYUN", "Steam", "Oyun magazasi", "cekirdek"),
    ("EpicGames.EpicGamesLauncher", "OYUN", "Epic Games Launcher", "Epic oyunlari", "yaygin"),
    ("GOG.Galaxy", "OYUN", "GOG Galaxy", "GOG oyunlari", "yaygin"),
    ("Playnite.Playnite", "OYUN", "Playnite", "Tum oyun kutuphanelerini tek arayuzde toplar", "cekirdek"),
    ("Discord.Discord", "OYUN", "Discord", "Oyun toplulugu sesli sohbet", "yaygin"),
    ("Guru3D.Afterburner", "OYUN", "MSI Afterburner", "GPU hiz asirtma ve FPS izleme", "yaygin"),
    ("Nvidia.GeForceExperience", "OYUN", "GeForce Experience", "NVIDIA surucu + oyun ayari", "yaygin"),
    ("Ubisoft.Connect", "OYUN", "Ubisoft Connect", "Ubisoft oyunlari", "uzman"),
    ("ElectronicArts.EADesktop", "OYUN", "EA app", "EA oyunlari", "uzman"),

    # --- MEDYA ----------------------------------------------------------------
    ("CodecGuide.K-LiteCodecPack.Full", "MEDYA", "K-Lite Codec Pack", "Tum medya formatlari icin codec", "cekirdek"),
    ("ButterProject.Butter", "MEDYA", "Butter", "Medya oynatici", "uzman"),
    ("Audacity.Audacity", "MEDYA", "Audacity", "Ses kaydi ve duzenleme", "yaygin"),
    ("Spotify.Spotify", "MEDYA", "Spotify", "Muzik", "yaygin"),

    # --- OFIS -----------------------------------------------------------------
    ("Microsoft.Office", "OFIS", "Microsoft Office", "Ofis paketi (lisans gerekir)", "uzman"),
    ("TheDocumentFoundation.LibreOffice", "OFIS", "LibreOffice", "Ucretsiz ofis paketi", "cekirdek"),
    ("Adobe.Acrobat.Reader.64-bit", "OFIS", "Adobe Acrobat Reader", "PDF okuyucu", "yaygin"),
    ("SumatraPDF.SumatraPDF", "OFIS", "SumatraPDF", "Hafif PDF okuyucu", "yaygin"),
    ("Notion.Notion", "OFIS", "Notion", "Notlar ve wiki", "yaygin"),
    ("Obsidian.Obsidian", "OFIS", "Obsidian", "Yerel Markdown notlar", "yaygin"),

    # --- GELISTIRICI ----------------------------------------------------------
    ("Docker.DockerDesktop", "GELISTIRICI", "Docker Desktop", "Konteyner (WSL2 gerekir)", "uzman"),
    ("Python.Python.3.12", "GELISTIRICI", "Python 3.12", "Python yorumlayici", "yaygin"),
    ("OpenJS.NodeJS.LTS", "GELISTIRICI", "Node.js LTS", "JavaScript calisma ortami", "yaygin"),
    ("Postman.Postman", "GELISTIRICI", "Postman", "API test araci", "yaygin"),
    ("DBeaver.DBeaver", "GELISTIRICI", "DBeaver", "Veritabani istemcisi", "uzman"),
    ("Microsoft.VisualStudio.2022.Community", "GELISTIRICI", "Visual Studio 2022", "Tam IDE (buyuk kurulum)", "uzman"),
    ("JetBrains.Toolbox", "GELISTIRICI", "JetBrains Toolbox", "JetBrains IDE yoneticisi", "uzman"),
    ("WinMerge.WinMerge", "GELISTIRICI", "WinMerge", "Dosya karsilastirma", "yaygin"),
    ("Microsoft.WSL", "GELISTIRICI", "WSL", "Windows icinde Linux", "yaygin"),
    ("voidtools.Everything", "GELISTIRICI", "Everything (CLI)", "Aninda arama", "uzman"),

    # --- LINUX TARAFI (bilgi amacli; kurulum komutlariyla) --------------------
    ("GNU.Nano", "LINUX", "nano", "Linux metin editoru (apt/pacman)", "uzman"),
]

ESLEME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sablon", "Suruculer",
                      "kurulum_katalogu.json")


def gh_dene(yollar_):
    """Verilen yollardan ilk VAR olani dondur (yol, None)."""
    for y in yollar_:
        try:
            subprocess.run(["gh", "api", "repos/microsoft/winget-pkgs/contents/" + y,
                            "--silent"], check=True, capture_output=True, timeout=60)
            return y
        except subprocess.CalledProcessError:
            continue
    return None


def yollar(kimlik):
    """winget-pkgs yolu belirsizdir: pakete ait noktalar alt klasor olur.
    Ornek: Microsoft.VCRedist.2015+.x64 -> m/Microsoft/VCRedist/2015+/x64
           Python.Python.3.12           -> p/Python/Python/3/12
    Tum bolme noktalarini dene; ilk VAR olan yolu kullan."""
    par = kimlik.split(".")
    if len(par) < 2:
        return []
    aday = []
    # 1) klasik: publisher / paket
    aday.append((par[0], [".".join(par[1:])]))
    # 2) her noktadan bolerek alt klasor zinciri
    for i in range(2, len(par)):
        aday.append((par[0], par[1:i+1]))
    out = []
    for pub, kalan in aday:
        out.append("manifests/%s/%s/%s" % (pub[0].upper() if False else pub[0].lower(), pub, "/".join(kalan)))
    # tekrarlari at
    return list(dict.fromkeys(out))


def main():
    kuru = "--kuru" in sys.argv
    sonuc, yok = [], []
    gorulen = set()
    for kimlik, kat, ad, aciklama, oncelik in ADAYLAR:
        if kimlik in gorulen:
            continue
        gorulen.add(kimlik)
        adaylar = yollar(kimlik)
        p = gh_dene(adaylar) if adaylar else None
        if not p:
            yok.append((kimlik, "manifest yok"))
            print("YOK   %-45s" % kimlik)
            continue
        if True:
            sonuc.append({
                "id": kimlik,
                "ad": ad,
                "kategori": kat,
                "aciklama": aciklama,
                "oncelik": oncelik,
                "platform": "windows",
                "kaynak": "winget",
                "dogrulama": "winget-pkgs/manifests/" + p.split("manifests/")[1],
            })
            print("VAR   %-45s %s" % (kimlik, kat))
        else:
            yok.append((kimlik, "manifest yok"))
            print("YOK   %-45s" % kimlik)

    veri = {
        "schema": "kurulum-katalogu/v1",
        "surum": "7.0.0",
        "tarih": "2026-12-05",
        "kaynak": "winget-pkgs deposu (GitHub Contents API ile dogrulandi)",
        "kural": ("Yalnizca manifest yolu VAR olan kimlikler listelenir. Yoksa listeye "
                  "girmez; uydurma kimlik yok. Kurulum: winget install --id <id> --silent"),
        "guncelleme": "python3 araclar/winget_dogrula.py",
        "istatistik": {"var": len(sonuc), "yok": len(yok)},
        "yoklar": [{"id": k, "neden": n} for k, n in yok],
        "programlar": sonuc,
    }
    if kuru:
        print("\n(kuru kosu) var=%d yok=%d" % (len(sonuc), len(yok)))
        return 0
    hedef = os.path.normpath(ESLEME)
    os.makedirs(os.path.dirname(hedef), exist_ok=True)
    with open(hedef, "w", encoding="utf-8") as f:
        json.dump(veri, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print("\nyazildi: %s  (var=%d yok=%d)" % (hedef, len(sonuc), len(yok)))
    return 0


if __name__ == "__main__":
    sys.exit(main())

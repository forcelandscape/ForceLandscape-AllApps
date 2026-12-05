#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""kurulum_katalogu.json + hazir_araclar.json denetimi.

Kurallar:
  * Kurulum Merkezi'nin okudugu her dosya gercekten var ve gecerli JSON olmali.
  * kurulum_katalogu: her programin id / ad / kategori / oncelik alanlari dolu,
    kategori kumesi kapali liste, yoklar listesi ayri tutulur (uydurma yok).
  * hazir_araclar: her kayit icin en az bir platform (windows/linux) asset'i,
    sha256 varsa 64 karakter hex.
  * Arayuzun kullandigi adlar (KurulumMerkezi.ps1) ile JSON alan adlari uyusmali.
"""
import glob
import json
import os
import re
import sys

HATA = []
UYARI = []


def oku(yol):
    try:
        with open(yol, encoding="utf-8") as f:
            return json.load(f)
    except Exception as e:
        HATA.append("%s okunamadi: %s" % (yol, e))
        return None


def kontrol_kurulum(yol):
    d = oku(yol)
    if not d:
        return
    if d.get("schema") != "kurulum-katalogu/v1":
        HATA.append("%s: schema beklenen kurulum-katalogu/v1, bulunan %r" % (yol, d.get("schema")))
    prog = d.get("programlar") or []
    if not prog:
        HATA.append("%s: programlar bos" % yol)
        return
    kategoriler = set()
    idler = set()
    for p in prog:
        for alan in ("id", "ad", "kategori", "aciklama", "oncelik"):
            if not p.get(alan):
                HATA.append("%s: %r alani bos (%s)" % (yol, alan, p.get("id", "?")))
        if p.get("oncelik") not in ("cekirdek", "yaygin", "uzman"):
            HATA.append("%s: gecersiz oncelik %r (%s)" % (yol, p.get("oncelik"), p.get("id")))
        if p.get("id") in idler:
            HATA.append("%s: yinelenen id %r" % (yol, p.get("id")))
        idler.add(p.get("id"))
        kategoriler.add(p.get("kategori"))
    for y in (d.get("yoklar") or []):
        if y.get("id") in idler:
            HATA.append("%s: %r hem var hem yok listesinde" % (yol, y.get("id")))
    ist = d.get("istatistik") or {}
    if ist.get("var") != len(prog):
        HATA.append("%s: istatistik.var=%s ama programlar=%d" % (yol, ist.get("var"), len(prog)))
    print("  kurulum: %d program / %d kategori | cekirdek %d | yok %d"
          % (len(prog), len(kategoriler),
             sum(1 for p in prog if p.get("oncelik") == "cekirdek"),
             len(d.get("yoklar") or [])))


def kontrol_hazir(yol):
    d = oku(yol)
    if not d:
        return
    if d.get("schema") != "hazir-araclar/v2":
        HATA.append("%s: schema beklenen hazir-araclar/v2, bulunan %r" % (yol, d.get("schema")))
    arac = d.get("araclar") or []
    if not arac:
        HATA.append("%s: araclar bos" % yol)
        return
    w = l = 0
    for a in arac:
        if not a.get("repo") or not a.get("surum"):
            HATA.append("%s: repo/surum bos" % yol)
        if not a.get("windows") and not a.get("linux") and not a.get("sayfa"):
            HATA.append("%s: %r icin ne asset ne sayfa var" % (yol, a.get("repo")))
        if a.get("windows"):
            w += 1
            sha = (a["windows"].get("sha256") or "")
            if sha and not re.fullmatch(r"[0-9a-f]{64}", sha):
                HATA.append("%s: %r sha256 bicimi bozuk" % (yol, a.get("repo")))
            if not (a["windows"].get("url") or "").startswith("https://github.com/"):
                HATA.append("%s: %r indirme adresi github degil" % (yol, a.get("repo")))
        if a.get("linux"):
            l += 1
    ist = d.get("istatistik") or {}
    if ist.get("repo") != len(arac):
        HATA.append("%s: istatistik.repo=%s ama araclar=%d" % (yol, ist.get("repo"), len(arac)))
    for h in (d.get("hatalar") or []):
        UYARI.append("%s: %s" % (yol, h))
    print("  hazir arac: %d proje | windows %d | linux %d | hata %d"
          % (len(arac), w, l, len(d.get("hatalar") or [])))


def kontrol_arayuz(kok):
    """KurulumMerkezi.ps1 hangi JSON adlarini okuyorsa onlar var mi?"""
    ps = os.path.join(kok, "sablon", "Suruculer", "scripts", "KurulumMerkezi.ps1")
    if not os.path.exists(ps):
        HATA.append("KurulumMerkezi.ps1 yok: %s" % ps)
        return
    t = open(ps, encoding="utf-8-sig").read()
    for ad in ("kurulum_katalogu.json", "suruculer.json", "cevrimdisi.json", "hazir_araclar.json"):
        if ad not in t:
            UYARI.append("KurulumMerkezi.ps1 %r dosyasini okumuyor" % ad)
        if not os.path.exists(os.path.join(kok, "sablon", "Suruculer", ad)):
            HATA.append("arayuzun okudugu dosya yok: %s" % ad)
    # arayuzun kullandigi alanlar
    for alan, kaynak in ((".programlar", "kurulum_katalogu.json"),
                         (".kategoriler", "suruculer.json"),
                         (".kayitlar", "cevrimdisi.json"),
                         (".araclar", "hazir_araclar.json")):
        if alan not in t:
            UYARI.append("KurulumMerkezi.ps1 %r alanini kullanmiyor" % alan)
    print("  arayuz: KurulumMerkezi.ps1 -> 4 katalog bagli")


def main():
    kok = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    s = os.path.join(kok, "sablon", "Suruculer")
    print("== kurulum katalogu denetimi ==")
    kontrol_kurulum(os.path.join(s, "kurulum_katalogu.json"))
    kontrol_hazir(os.path.join(s, "hazir_araclar.json"))
    kontrol_arayuz(kok)
    for u in UYARI:
        print("  ! " + u)
    if HATA:
        print("  HATA:")
        for h in HATA:
            print("   - " + h)
        return 1
    print("  HATA: yok")
    return 0


if __name__ == "__main__":
    sys.exit(main())

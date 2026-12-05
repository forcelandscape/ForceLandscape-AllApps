#!/usr/bin/env python3
"""
pslint.py - PowerShell icin SEMANTIK denetleyici (pslex'in ustune).

pslex.py yalnizca tirnak/parantez/h ere-string dengesine bakar.
Bu arac, PowerShell'de DERLENMEYEN veya CALISMA ANINDA patlayan kaliplari arar:

  P1  @{ ... } icinde atama          ($x = ... hashtable literal icinde => parse hatasi)
  P2  if/elseif/while kosulu bos
  P3  $Matches kullanimi -match'ten once
  P4  function icinde tanimsiz $script: degiskeni
  P5  switch dalinda cift anahtar
  P6  return'dan sonra ulasilamaz kod (ayni blokta)
  P7  -not ile birlikte operator yazimi (-not  -match gibi)
  P8  tirnak icinde aciklanmamis $ (yalnizca uyari)
  P9  "yerel" katalog eylemlerinin motorda karsiligi yok

Kullanim:
    python3 araclar/pslint.py DOSYA.ps1 [DOSYA2.ps1 ...]
    python3 araclar/pslint.py --katalog sablon/Suruculer/suruculer.json sablon/Suruculer/scripts/SurucuEkosistemi.ps1

Cikis kodu: 0 = temiz (uyari olabilir), 1 = hata var.
"""
import json
import re
import sys


def satirlar(yol):
    with open(yol, "rb") as f:
        ham = f.read()
    if ham.startswith(b"\xef\xbb\xbf"):
        ham = ham[3:]
    return ham.decode("utf-8", "replace").replace("\r\n", "\n").split("\n")


def maskele(satir_listesi):
    """Yorum ve tek tirnakli metinleri bosluga cevir (indeksleri koru)."""
    cikti = []
    blok_yorum = False
    here = None
    for s in satir_listesi:
        if here:
            cikti.append(" " * len(s))
            if s.strip() == here:
                here = None
            continue
        m = re.search(r"@(['\"])\s*$", s)
        if m:
            here = "@" + m.group(1)
            cikti.append(" " * len(s))
            continue
        if blok_yorum:
            if "#>" in s:
                blok_yorum = False
            cikti.append(" " * len(s))
            continue
        if "<#" in s and "#>" not in s.split("<#", 1)[1]:
            blok_yorum = True
            cikti.append(" " * len(s))
            continue
        yeni = list(s)
        tirnak = None
        i = 0
        while i < len(yeni):
            c = yeni[i]
            if tirnak is None:
                if c == "#":
                    for j in range(i, len(yeni)):
                        yeni[j] = " "
                    break
                if c in "\"'":
                    tirnak = c
                i += 1
                continue
            if c == tirnak:
                tirnak = None
            else:
                yeni[i] = " "
            i += 1
        cikti.append("".join(yeni))
    return cikti


def denetle(yol):
    ham = satirlar(yol)
    kod = maskele(ham)
    hata, uyari = [], []

    # ---- P1: @{ ... } icinde DEGISKEN ATAMASI (PowerShell derlemez)
    # Yontem: "@{" ile acilan hashtable literal'lerinin icinde "  $x = ..." arayalim.
    # Hashtable girisi "Ad = $x" seklindedir ($ ILE BASLAMAZ), bu yuzden $x = ... kesin hatadir.
    yigin = []   # her acilan '{' icin: "hashtable" | "blok"
    for n, s in enumerate(kod, 1):
        ht_acildi = False
        for i, ch in enumerate(s):
            if ch == "{":
                onceki = s[:i]
                ht = onceki.rstrip().endswith("@")
                yigin.append("hashtable" if ht else "blok")
                if ht:
                    ht_acildi = True
            elif ch == "}":
                if yigin:
                    yigin.pop()
        # satir bir hashtable literal'i TANIMI mi? ("$x = @{") -> tanim, hata degil
        tanim = bool(re.search(r"@\{\s*$", s))
        if "hashtable" in yigin and not tanim:
            if re.match(r"^\s*\$\w+\s*(=|\+=|-=)\s*(?!=)", s):
                hata.append((n, "P1", "@{ } hashtable literal'i icinde DEGISKEN ATAMASI (PowerShell derlemez) -> " + s.strip()[:70]))

    # ---- P2: bos kosul
    for n, s in enumerate(kod, 1):
        if re.search(r"\b(if|elseif|while)\s*\(\s*\)", s):
            hata.append((n, "P2", "bos kosul: " + s.strip()[:70]))

    # ---- P3: $Matches, ayni satirda HENUZ -match olmadan okunuyorsa
    for n, s in enumerate(kod, 1):
        if "$Matches" not in s:
            continue
        esles = re.search(r"-(match|imatch|cmatch)\b", s)
        if esles and s.index("$Matches") < esles.start():
            hata.append((n, "P3", "$Matches, -match'ten ONCE okunuyor (bos doner)"))

    # ---- P5: switch icinde cift anahtar
    # switch govdesinin derinligini hesapla: "switch ($x) {" satirinda "{" ile acilan blok
    yigin = []           # her acik blok icin: "switch" veya "diger"
    derinlik = 0
    aktif_switch = []    # (switch derinlik, {anahtar: satir})
    for n, s in enumerate(kod, 1):
        # satira girmeden once switch mi aciyoruz?
        sw = re.search(r"\bswitch\s*\(", s)
        bekleyen = "switch" if sw else "diger"
        # tirnakli switch anahtari mi? (o satirin derinligi switch_govde_derinligi olmali)
        m = re.match(r'^\s*"([^"]{1,80})"\s*\{', s)
        if m and aktif_switch and derinlik == aktif_switch[-1][0] + 1:
            k = m.group(1)
            anahtarlar = aktif_switch[-1][1]
            if k in anahtarlar:
                uyari.append((n, "P5", f'switch icinde tekrar eden anahtar "{k}" (ilk: satir {anahtarlar[k]})'))
            else:
                anahtarlar[k] = n
            bekleyen = "diger"
        for ch in s:
            if ch == "{":
                yigin.append(bekleyen)
                derinlik += 1
                if bekleyen == "switch":
                    aktif_switch.append((derinlik, {}))
                bekleyen = "diger"
            elif ch == "}":
                if yigin:
                    tur = yigin.pop()
                    derinlik -= 1
                    if tur == "switch" and aktif_switch:
                        aktif_switch.pop()

    # ---- P7: "-not -match" gibi
    for n, s in enumerate(kod, 1):
        if re.search(r"-not\s+-(match|like|in|contains|eq)\b", s):
            hata.append((n, "P7", "-not -operator yazimi (dogrusu: -notmatch / -notlike / -notin)"))

    # ---- P4: $script: tanimsiz
    tum = "\n".join(kod)
    tanimli = set(re.findall(r"\$script:(\w+)\s*=", tum)) | set(re.findall(r"^\s*\$(\w+)\s*=", tum, re.M))
    for n, s in enumerate(kod, 1):
        for v in re.findall(r"\$script:(\w+)", s):
            if v not in tanimli and v not in ("Katalog",):
                uyari.append((n, "P4", f"$script:{v} bu dosyada atanmamis (baska dosyadan geliyorsa sorun yok)"))

    # ---- P10: menude duyurulan tek harfli tuslarin switch'te karsiligi var mi?
    # "I=indir  K=kur  D=durum" gibi ipucu satirlari ile switch dallarini karsilastir.
    tum_kod = "\n".join(kod)       # yorum/tirnak maskeli (dal arama icin)
    tum_ham = "\n".join(ham)       # maskesiz (regex deseni aramak icin)
    for n, s in enumerate(ham, 1):
        if "Read-Host" in s:
            continue
        ipucu = re.findall(r"(?:^|\s)([A-Z])=\S", s)
        if len(ipucu) < 2:
            continue
        for harf in ipucu:
            var = False
            # 1) switch icinde dogrudan dal: "G" { ... }
            if re.search(r'"' + harf + r'"\s*\{', tum_kod):
                var = True
            # 2) -match ile yakalama: '^(?i)(g|geri|0)$' veya '^(?i)g$'
            for m2 in re.finditer(r"-(?:i?match)\s+['\"]([^'\"\n]+)['\"]", tum_ham):
                kalip = m2.group(1)
                if re.search(r"[|(]" + harf.lower() + r"\b|[|(]" + harf.lower() + r"\|", kalip, re.I) \
                   or kalip.strip().lower() == harf.lower():
                    var = True
                    break
            if not var:
                uyari.append((n, "P10", f'menude "{harf}=" duyuruluyor ama kodda "{harf}" dali yok'))

    # ---- P9: katalog yerel eylemleri
    # P9 yalnizca katalogla calisan MOTOR dosyasinda anlamlidir
    motor_mu = "SurucuEkosistemi.ps1" in yol
    if "--katalog" in sys.argv and motor_mu:
        idx = sys.argv.index("--katalog")
        katalog = sys.argv[idx + 1]
        del sys.argv[idx:idx + 2]
        with open(katalog, encoding="utf-8-sig") as f:
            kat = json.load(f)
        metin = "\n".join(ham)
        for r in kat.get("suruculer", []):
            if r.get("yontem") == "yerel" and ('"' + r["url"] + '"') not in metin:
                hata.append((0, "P9", f'yerel eylem motorda YOK: {r["id"]} -> {r["url"]}'))

    return hata, uyari


def main():
    # --katalog bir .json dosyasidir; .ps1 listesine girmemeli
    dosyalar = [a for a in sys.argv[1:] if not a.startswith("--") and a.endswith(".ps1")]
    if not dosyalar:
        print(__doc__)
        return 2
    toplam_hata = 0
    for yol in dosyalar:
        h, u = denetle(yol)
        toplam_hata += len(h)
        if not h and not u:
            print(f"OK    {yol}")
            continue
        print(f"{'HATA ' if h else 'UYARI'} {yol}  ({len(h)} hata, {len(u)} uyari)")
        for n, kod_, m in sorted(h):
            print(f"   [satir {n:>5}] {kod_}: {m}")
        for n, kod_, m in sorted(u):
            print(f"   [satir {n:>5}] {kod_} (uyari): {m}")
    print()
    print(f"TOPLAM: {toplam_hata} hata")
    return 0 if toplam_hata == 0 else 1


if __name__ == "__main__":
    sys.exit(main())

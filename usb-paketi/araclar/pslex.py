#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Basit ama hassas PowerShell yapisal denetleyici (lexer tabanli).

Neden: tree-sitter-powershell bilinen kalıplarda yanlis pozitif uretiyor.
Bu denetleyici yalnizca KESIN hatalari yakalar:
  - kapanmamis tirnak (tek/cift), here-string
  - dengesiz ( ) { } [ ] (string/comment icindekiler sayilmaz)
  - here-string baslatici/kapatici uyumsuzlugu

Kullanim: python3 pslex.py DOSYA.ps1 [...]
"""
import sys


def denetle(yol: str):
    src = open(yol, encoding="utf-8-sig").read()
    n = len(src)
    i = 0
    yigin = []          # (char, satir, kolon)
    satir = 1
    hatalar = []
    kapanis = {")": "(", "}": "{", "]": "["}
    acilis = {"(", "{", "["}

    def ilerle(kac=1):
        nonlocal i, satir
        for _ in range(kac):
            if i < n and src[i] == "\n":
                satir += 1
            i += 1

    while i < n:
        c = src[i]
        # --- yorumlar
        if c == "#" and (i == 0 or src[i - 1] in " \t\r\n;({"):
            while i < n and src[i] not in "\r\n":
                ilerle()
            continue
        if src.startswith("<#", i):
            j = src.find("#>", i + 2)
            if j < 0:
                hatalar.append((satir, 0, "kapanmamis blok yorum <# ... #>"))
                break
            satir += src.count("\n", i, j)
            i = j + 2
            continue
        # --- here-string
        if src.startswith('@"', i) or src.startswith("@'", i):
            tirnak = src[i + 1]
            bit = '"@' if tirnak == '"' else "'@"
            # bitis satir basinda olmali
            j = src.find(bit, i + 2)
            if j < 0:
                hatalar.append((satir, 0, "kapanmamis here-string " + src[i:i + 2]))
                break
            satir += src.count("\n", i, j)
            i = j + 2
            continue
        # --- tek tirnak
        if c == "'":
            j = i + 1
            while j < n:
                if src[j] == "'":
                    if j + 1 < n and src[j + 1] == "'":   # '' = kacis
                        j += 2
                        continue
                    break
                j += 1
            if j >= n:
                hatalar.append((satir, 0, "kapanmamis tek tirnak"))
                break
            satir += src.count("\n", i, j)
            i = j + 1
            continue
        # --- cift tirnak (backtick kacisli)
        if c == '"':
            j = i + 1
            while j < n:
                if src[j] == "`":
                    j += 2
                    continue
                if src[j] == '"':
                    if j + 1 < n and src[j + 1] == '"':
                        j += 2
                        continue
                    break
                j += 1
            if j >= n:
                hatalar.append((satir, 0, "kapanmamis cift tirnak"))
                break
            satir += src.count("\n", i, j)
            i = j + 1
            continue
        # --- parantezler
        if c in acilis:
            yigin.append((c, satir))
            ilerle()
            continue
        if c in kapanis:
            if not yigin:
                hatalar.append((satir, 0, "fazla kapanis: " + c))
            else:
                a, s = yigin.pop()
                if a != kapanis[c]:
                    hatalar.append((satir, 0, f"uyumsuz: {a} ({s}. satir) -> {c}"))
            ilerle()
            continue
        ilerle()

    for a, s in yigin:
        hatalar.append((s, 0, "kapanmamis: " + a))
    return hatalar


if __name__ == "__main__":
    kotu = 0
    for p in sys.argv[1:]:
        h = denetle(p)
        durum = "OK " if not h else "HATA"
        print(f"{durum} {p}  ({len(h)} hata)")
        for x in h[:20]:
            print(f"   satir {x[0]}: {x[2]}")
        if h:
            kotu += 1
    sys.exit(1 if kotu else 0)

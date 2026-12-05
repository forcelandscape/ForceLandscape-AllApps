#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""kontrol_katalog.py - suruculer.json butunluk denetimi (24 kategori / 254 kayit / 30 sinif)."""
import collections
import json
import sys


def main():
    d = json.load(open('sablon/Suruculer/suruculer.json', encoding='utf-8'))
    h = []
    ids = [c['id'] for c in d['kategoriler']]
    if d.get('schema') != 'surucu-ekosistemi/v1':
        h.append('schema')
    if len(ids) != 24:
        h.append('kategori sayisi %d (24 bekleniyor)' % len(ids))
    if len(d.get('kapsam_matrisi', [])) < 30:
        h.append('kapsam_matrisi < 30')
    for m in d.get('kapsam_matrisi', []):
        for kc in m['kategoriler']:
            if kc not in ids:
                h.append('matris ref ' + kc)
    seen = set()
    for r in d['suruculer']:
        if r['id'] in seen:
            h.append('tekrar id ' + r['id'])
        seen.add(r['id'])
        if r['yontem'] in ('page', 'direct', 'github') and not r['url'].startswith('https://'):
            h.append('https degil ' + r['id'])
        if r['kategori'] not in ids:
            h.append('bilinmeyen kategori ' + r['id'])
        if not r.get('ne_ise_yarar'):
            h.append('ne_ise_yarar bos ' + r['id'])
        if not r.get('lisans'):
            h.append('lisans bos ' + r['id'])
    cc = collections.Counter(r['kategori'] for r in d['suruculer'])
    for c in d['kategoriler']:
        if c['id'] != '00_Bu_PC_Yedek' and cc[c['id']] == 0:
            h.append('kayit yok ' + c['id'])
        if not (c.get('kesif') or '').strip():
            h.append('kesif bos ' + c['id'])
        if not (c.get('kapsam_notu') or '').strip():
            h.append('kapsam_notu bos ' + c['id'])
    y = collections.Counter(r['yontem'] for r in d['suruculer'])
    print('  %d kategori / %d kayit / %d kapsam sinifi' % (len(ids), len(d['suruculer']), len(d['kapsam_matrisi'])))
    print('  yontem:', dict(y))
    print('  HATA:', h if h else 'yok')
    return 1 if h else 0


if __name__ == '__main__':
    sys.exit(main())

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""kontrol_cevrimdisi.py - cevrimdisi.json (indirici katalogu) denetimi."""
import collections
import json
import sys

MOTOR = 'sablon/Suruculer/scripts/CevrimdisiIndirici.ps1'


def main():
    d = json.load(open('sablon/Suruculer/cevrimdisi.json', encoding='utf-8'))
    h = []
    if d.get('schema') != 'surucu-cevrimdisi/v1':
        h.append('schema')
    tur = collections.Counter(r['tur'] for r in d['kayitlar'])
    for r in d['kayitlar']:
        t = r['tur']
        if t not in ('sabit', 'api', 'sayfa', 'yerel'):
            h.append('bilinmeyen tur ' + r['id'])
        if t == 'sabit':
            if not r['url'].startswith('https://'):
                h.append('https degil ' + r['id'])
            if not r['dosya']:
                h.append('dosya adi yok ' + r['id'])
            if 'imza' not in r:
                h.append('imza alani yok ' + r['id'])
        if t == 'api':
            if not r.get('api_servis'):
                h.append('api_servis yok ' + r['id'])
            if not r['url'].startswith('https://'):
                h.append('api sayfa url yok ' + r['id'])
        if t == 'sayfa' and 'kayit_sayisi' not in r:
            h.append('kayit_sayisi yok ' + r['id'])
        if not r.get('kategori'):
            h.append('kategori yok ' + r['id'])

    motor = open(MOTOR, encoding='utf-8-sig').read()
    for s in {r.get('api_servis') for r in d['kayitlar'] if r['tur'] == 'api'}:
        if s and ('"' + s + '"') not in motor:
            h.append('api_servis motorda yok: ' + s)
    # sabit kayitlarin dosya adi motorda "dosya" alanindan geliyor; en az 1 ornek dogrula
    if 'dosya' not in motor:
        h.append('motor dosya alanini kullanmiyor')

    ist = d.get('istatistik', {})
    print('  tur:', dict(tur))
    print('  indirilebilir: %s GB  | cekirdek: %s GB' % (
        ist.get('indirilebilir_toplam_gb'), ist.get('cekirdek_zorunlu_gb')))
    print('  HATA:', h if h else 'yok')
    return 1 if h else 0


if __name__ == '__main__':
    sys.exit(main())

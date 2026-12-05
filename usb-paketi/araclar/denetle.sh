#!/usr/bin/env bash
# Tum paket denetimi: sozdizimi + semantik + katalog + tutarlilik
set -u
cd "$(dirname "$0")/.."
echo "== 1) pslex (tirnak/parantez/here-string) =="
python3 araclar/pslex.py $(find . -name "*.ps1" | sort) | grep -v "^OK" || echo "  hepsi OK"
echo
echo "== 2) pslint (semantik: P1 hashtable, P2 bos kosul, P3 Matches, P7 -not -op, P9 yerel eylem) =="
python3 araclar/pslint.py $(find . -name "*.ps1" | sort) --katalog sablon/Suruculer/suruculer.json | grep -vE "^OK" || echo "  hepsi OK"
echo
echo "== 3) katalog butunlugu =="
python3 - <<'PY'
import json, collections, sys
d = json.load(open('sablon/Suruculer/suruculer.json', encoding='utf-8'))
h = []
ids = [c['id'] for c in d['kategoriler']]
if d['schema'] != 'surucu-ekosistemi/v1': h.append('schema')
if len(ids) != 24: h.append(f'kategori sayisi {len(ids)} (24 bekleniyor)')
if len(d['kapsam_matrisi']) < 30: h.append('kapsam_matrisi < 30')
for m in d['kapsam_matrisi']:
    for kc in m['kategoriler']:
        if kc not in ids: h.append('matris ref ' + kc)
seen = set()
for r in d['suruculer']:
    if r['id'] in seen: h.append('tekrar id ' + r['id'])
    seen.add(r['id'])
    if r['yontem'] in ('page', 'direct', 'github') and not r['url'].startswith('https://'):
        h.append('https degil ' + r['id'])
    if r['kategori'] not in ids: h.append('bilinmeyen kategori ' + r['id'])
for c in d['kategoriler']:
    if not (c.get('kesif') or '').strip(): h.append('kesif bos ' + c['id'])
    if not (c.get('kapsam_notu') or '').strip(): h.append('kapsam_notu bos ' + c['id'])
y = collections.Counter(r['yontem'] for r in d['suruculer'])
print(f"  {len(ids)} kategori / {len(d['suruculer'])} kayit / {len(d['kapsam_matrisi'])} kapsam sinifi")
print("  yontem:", dict(y))
print("  HATA:", h if h else "yok")
sys.exit(1 if h else 0)
PY
echo
echo "== 4) kodlama/satir sonu =="
python3 - <<'PY'
import glob, os
bad = []
for f in glob.glob('**/*.ps1', recursive=True) + glob.glob('**/*.json', recursive=True):
    b = open(f, 'rb').read(3)
    if f.endswith('.ps1') and b != b'\xef\xbb\xbf':
        bad.append('BOM yok: ' + f)
for f in glob.glob('**/*.bat', recursive=True):
    d = open(f, 'rb').read()
    if b'\r\n' not in d: bad.append('CRLF yok: ' + f)
for f in glob.glob('**/*.sh', recursive=True):
    d = open(f, 'rb').read()
    if b'\r\n' in d: bad.append('CRLF var (olmamali): ' + f)
    if not os.access(f, os.X_OK): bad.append('0755 degil: ' + f)
print("  HATA:", bad if bad else "yok")
PY

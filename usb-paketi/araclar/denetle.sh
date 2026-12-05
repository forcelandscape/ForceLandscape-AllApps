#!/usr/bin/env bash
# Tum paket denetimi: sozdizimi + semantik + katalog + cevrimdisi + tutarlilik
set -u
cd "$(dirname "$0")/.."
echo "== 1) pslex (tirnak/parantez/here-string) =="
python3 araclar/pslex.py $(find . -name "*.ps1" | sort) | grep -v "^OK" || echo "  hepsi OK"
echo
echo "== 2) pslint (semantik: P1 hashtable, P2 bos kosul, P3 Matches, P7 -not -op, P9 yerel eylem, P10 menu tusu) =="
python3 araclar/pslint.py $(find . -name "*.ps1" | sort) --katalog sablon/Suruculer/suruculer.json | grep -vE "^OK" || echo "  hepsi OK"
echo
echo "== 3) suruculer.json (24 kategori katalogu) =="
python3 araclar/kontrol_katalog.py
echo
echo "== 3b) cevrimdisi.json (indirici katalogu) =="
python3 araclar/kontrol_cevrimdisi.py
echo
echo "== 3c) kurulum_katalogu.json + hazir_araclar.json (GUI verisi) =="
python3 araclar/kontrol_kurulum.py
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

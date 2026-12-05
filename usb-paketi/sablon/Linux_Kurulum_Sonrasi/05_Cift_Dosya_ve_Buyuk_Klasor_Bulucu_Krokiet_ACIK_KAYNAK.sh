#!/usr/bin/env bash
# Krokiet (Czkawka) — Çift Dosya & Büyük Klasör Bulucu [ACIK KAYNAK] — cift tikla calistir (komut yazmaya gerek yok)
BURASI="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=ortak_baslat.sh
. "$BURASI/ortak_baslat.sh"
usb_run_tool "krokiet_linux" "$0" "$@"

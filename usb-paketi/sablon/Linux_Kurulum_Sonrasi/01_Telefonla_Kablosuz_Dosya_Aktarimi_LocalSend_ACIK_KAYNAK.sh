#!/usr/bin/env bash
# LocalSend — Telefon ↔ Bilgisayar Dosya Aktarımı [ACIK KAYNAK] — cift tikla calistir (komut yazmaya gerek yok)
BURASI="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=ortak_baslat.sh
. "$BURASI/ortak_baslat.sh"
usb_run_tool "localsend_linux" "$0" "$@"

#!/usr/bin/env bash
# RustDesk — Uzaktan Masaüstü Yardım [ACIK KAYNAK] — cift tikla calistir (komut yazmaya gerek yok)
BURASI="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=ortak_baslat.sh
. "$BURASI/ortak_baslat.sh"
usb_run_tool "rustdesk_linux" "$0" "$@"

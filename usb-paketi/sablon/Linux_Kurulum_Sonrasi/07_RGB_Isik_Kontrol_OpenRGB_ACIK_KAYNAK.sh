#!/usr/bin/env bash
# OpenRGB — Anakart / RAM / GPU RGB Kontrolü [ACIK KAYNAK] — cift tikla calistir (komut yazmaya gerek yok)
BURASI="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=ortak_baslat.sh
. "$BURASI/ortak_baslat.sh"
usb_run_tool "openrgb_linux" "$0" "$@"

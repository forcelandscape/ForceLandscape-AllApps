#!/usr/bin/env bash
# =============================================================================
# GHOST RESCUE v5 — VENTOY KALICI BELLEK (PERSISTENCE) OLUSTURUCU
# Linux Mint / Ubuntu canli oturumda (Try without installing) calistirilir.
# Canli oturumda yaptigin ayarlari/kurduklarini USB'de /ventoy/persistence/mint_casper_rw.dat
# icine kaydeder; sonraki acilista ayni ortamla devam edersin.
# Guvenlik: autosel=0 (ilk secenek her zaman kalici bellek OLMADAN temiz canli acilis), timeout=0.
# =============================================================================
set -euo pipefail
PERSIST_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$PERSIST_DIR/ortak_baslat.sh" ]; then
    # shellcheck source=ortak_baslat.sh
    . "$PERSIST_DIR/ortak_baslat.sh"
    usb_ensure_terminal "$0" "$@"
fi
c_cyan=$'\033[1;36m'; c_green=$'\033[1;32m'; c_yellow=$'\033[1;33m'; c_red=$'\033[1;31m'; c_reset=$'\033[0m'

echo -e "${c_cyan}=== Ventoy Kalici Bellek (casper-rw) Olusturucu — Linux Mint / Ubuntu ===${c_reset}"

USB_MNT=""
if [ -d "$PERSIST_DIR/../ISO" ]; then USB_MNT="$(cd "$PERSIST_DIR/.." && pwd)"; fi
for base in "/media/$USER" "/run/media/$USER" "/mnt"; do
    if [ -d "$base/Ventoy" ] && [ -d "$base/Ventoy/ISO" ]; then USB_MNT="$base/Ventoy"; break; fi
done
if [ -z "$USB_MNT" ]; then
    while IFS= read -r line; do
        mp="$(echo "$line" | awk '{print $2}')"
        if [ -n "$mp" ] && [ -d "$mp/ISO" ]; then USB_MNT="$mp"; break; fi
    done < <(lsblk -rn -o LABEL,MOUNTPOINT | awk '$1=="Ventoy" && $2!=""')
fi
if [ -z "$USB_MNT" ]; then
    read -r -p "Ventoy USB bolumunun bagli oldugu yolu gir (ornek: /media/mint/Ventoy): " USB_MNT
fi
if [ ! -d "$USB_MNT/ISO" ]; then echo -e "${c_red}Gecersiz Ventoy yolu: $USB_MNT${c_reset}"; exit 1; fi

FS_TYPE="$(stat -f -c %T "$USB_MNT")"
SIZE_MB=4096
case "$FS_TYPE" in
    vfat|msdos|fat)
        echo -e "${c_yellow}USB dosya sistemi FAT32 ($FS_TYPE): tek dosya siniri 4 GiB oldugu icin 3584 MB kullanilacak.${c_reset}"
        SIZE_MB=3584
        ;;
esac
read -r -p "Kalici bellek boyutu MB (varsayilan $SIZE_MB): " IN_SZ
if [[ "${IN_SZ:-}" =~ ^[0-9]+$ ]] && [ "$IN_SZ" -ge 512 ]; then SIZE_MB="$IN_SZ"; fi
if { [ "$FS_TYPE" = "vfat" ] || [ "$FS_TYPE" = "msdos" ]; } && [ "$SIZE_MB" -gt 4000 ]; then
    echo -e "${c_red}FAT32'de 4000 MB ustu dosya olusmaz! Boyutu 3584 MB ve altinda sec.${c_reset}"; exit 1
fi

AVAIL_MB="$(df -Pm "$USB_MNT" | awk 'NR==2{print $4}')"
if [ "$AVAIL_MB" -lt $((SIZE_MB + 256)) ]; then
    echo -e "${c_red}USB'de yeterli bos alan yok! Bos: ${AVAIL_MB} MB, Gereken: $((SIZE_MB + 256)) MB${c_reset}"; exit 1
fi

PERS_DIR="$USB_MNT/ventoy/persistence"
DAT_FILE="$PERS_DIR/mint_casper_rw.dat"
sudo mkdir -p "$PERS_DIR"
if [ -f "$DAT_FILE" ]; then
    echo -e "${c_yellow}Zaten mevcut: $DAT_FILE — uzerine yazilmadi! (ventoy.json kontrol ediliyor)${c_reset}"
else
    # Once yerelde olustur (USB uzerinde parcalanmayi onler), sonra tek seferde kopyala
    TMP_DAT="$(mktemp -u /tmp/mint_casper_rw.XXXXXX.dat)"
    TMP_AVAIL="$(df -Pm /tmp | awk 'NR==2{print $4}')"
    if [ "$TMP_AVAIL" -lt $((SIZE_MB + 128)) ]; then TMP_DAT="${DAT_FILE}.olusturuluyor"; fi
    echo "Yerel imaj olusturuluyor: ${SIZE_MB} MB (ext4, etiket: casper-rw)..."
    dd if=/dev/zero of="$TMP_DAT" bs=1M count="$SIZE_MB" status=progress
    sudo mkfs.ext4 -F -L casper-rw "$TMP_DAT"
    if [ "$TMP_DAT" != "${DAT_FILE}.olusturuluyor" ]; then
        echo "USB'ye kopyalaniyor: $DAT_FILE"
        sudo cp "$TMP_DAT" "$DAT_FILE"
        rm -f "$TMP_DAT"
    else
        sudo mv "${DAT_FILE}.olusturuluyor" "$DAT_FILE"
    fi
    sync
    echo -e "${c_green}[OK] Kalici bellek dosyasi hazir: $DAT_FILE${c_reset}"
fi

VJSON="$USB_MNT/ventoy/ventoy.json"
if [ ! -f "$VJSON" ]; then echo "{}" | sudo tee "$VJSON" >/dev/null; fi
sudo cp -n "$VJSON" "${VJSON}.yedek_persistence_$(date +%Y%m%d%H%M%S)" || true

python3 - "$VJSON" <<'PYEOF'
import json, sys, os
p = sys.argv[1]
raw = open(p, "r", encoding="utf-8-sig").read().strip() or "{}"
d = json.loads(raw)
pers = d.get("persistence") or []
if not isinstance(pers, list): pers = [pers]
target_img = "/ISO/LinuxMint_22.3.iso"
usb_root = os.path.dirname(os.path.dirname(p))
if not os.path.isfile(os.path.join(usb_root, "ISO", "LinuxMint_22.3.iso")):
    isos = sorted(f for f in os.listdir(os.path.join(usb_root, "ISO")) if "mint" in f.lower() and f.lower().endswith(".iso"))
    if isos: target_img = "/ISO/" + isos[0]
entry = {"image": target_img, "backend": "/ventoy/persistence/mint_casper_rw.dat", "autosel": 0, "timeout": 0}
pers = [e for e in pers if not (isinstance(e, dict) and e.get("backend") == entry["backend"])]
pers.append(entry)
for e in pers:
    if isinstance(e, dict):
        e["autosel"] = 0
        e["timeout"] = 0
d["persistence"] = pers
with open(p, "w", encoding="utf-8") as f:
    json.dump(d, f, ensure_ascii=False, indent=2)
    f.write("\n")
print("[OK] ventoy.json persistence guncellendi ->", target_img, "(autosel=0, timeout=0)")
PYEOF

sync
echo -e "${c_green}TAMAM! Yeniden baslatinca '${c_yellow}Linux Mint${c_green}' ISO'yu sec ->${c_reset}"
echo -e "  1. secenek: 'Boot without persistence' (temiz canli — varsayilan)"
echo -e "  2. secenek: 'Boot with /ventoy/persistence/mint_casper_rw.dat' (degisikliklerin kaydedilir)"
if type usb_pause_if_spawned >/dev/null 2>&1; then usb_pause_if_spawned; fi

#!/usr/bin/env bash
# ============================================================================
#  KURULUM MERKEZI - Linux (Debian/Ubuntu/Fedora/Arch)
#  Windows tarafindaki arayuzun Linux karsiligi: numarayla sec, kur.
#  Kaynak: sablon/Suruculer/hazir_araclar.json (GitHub Releases API, canli)
#  Kural: paket yoneticisi varsa ondan kur (apt/dnf/pacman), yoksa asset.
# ============================================================================
set -u

KOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
JSON=""
for A in "$KOK/../Suruculer/hazir_araclar.json" "$KOK/Suruculer/hazir_araclar.json" \
         "$KOK/../../Suruculer/hazir_araclar.json"; do
    [ -f "$A" ] && JSON="$A" && break
done

if [ -t 1 ]; then
    B=$'\e[1m'; CY=$'\e[36m'; GR=$'\e[32m'; YL=$'\e[33m'; RD=$'\e[31m'; DM=$'\e[2m'; S=$'\e[0m'
else
    B=; CY=; GR=; YL=; RD=; DM=; S=
fi

PM=""
for p in apt-get dnf pacman zypper; do
    command -v "$p" >/dev/null 2>&1 && PM="$p" && break
done

bas() { printf '\n%s%s%s\n' "$CY$B" "$*" "$S"; }
ok()  { printf '  %s[OK]%s %s\n' "$GR" "$S" "$*"; }
uy()  { printf '  %s[!]%s %s\n' "$YL" "$S" "$*"; }
ht()  { printf '  %s[HATA]%s %s\n' "$RD" "$S" "$*"; }

kur() {
    local ad="$1" id="$2"
    case "$PM" in
        apt-get) sudo apt-get install -y "$id" ;;
        dnf)     sudo dnf install -y "$id" ;;
        pacman)  sudo pacman -S --noconfirm "$id" ;;
        zypper)  sudo zypper install -y "$id" ;;
        *)       return 1 ;;
    esac
}

# ---------------------------------------------------------------- sistem
sistem_kur() {
    bas "SISTEM: onarim ve bilgi"
    echo "  [1] Paket listesini guncelle (update)"
    echo "  [2] Sistem guncellemesi (upgrade)"
    echo "  [3] Bozuk paketleri onar (dpkg --configure -a / rpm -Va)"
    echo "  [4] Disk doluluk raporu"
    echo "  [5] Donanim listesi (lspci + lsusb)"
    echo "  [6] Surucu/firmware durumu (fwupd varsa)"
    echo "  [0] Geri"
    read -rp "  Secim: " s
    case "$s" in
        1) case "$PM" in
               apt-get) sudo apt-get update ;;
               dnf) sudo dnf makecache ;;
               pacman) sudo pacman -Sy ;;
               *) uy "paket yoneticisi bulunamadi" ;;
           esac ;;
        2) case "$PM" in
               apt-get) sudo apt-get upgrade -y ;;
               dnf) sudo dnf upgrade -y ;;
               pacman) sudo pacman -Su --noconfirm ;;
               *) uy "paket yoneticisi bulunamadi" ;;
           esac ;;
        3) case "$PM" in
               apt-get) sudo dpkg --configure -a; sudo apt-get -f install -y ;;
               dnf) sudo rpm -Va --nofiles --nodigest | head -30 ;;
               pacman) sudo pacman -Dk ;;
               *) uy "desteklenmiyor" ;;
           esac ;;
        4) df -hT -x tmpfs -x devtmpfs | sort -k3 -h ;;
        5) { lspci 2>/dev/null; echo; lsusb 2>/dev/null; } | head -40 ;;
        6) if command -v fwupdmgr >/dev/null 2>&1; then
               fwupdmgr get-devices 2>/dev/null | head -30
           else uy "fwupd yok: sudo apt install fwupd"; fi ;;
    esac
}

# ---------------------------------------------------------------- json oku
# python3 varsa JSON'dan Linux asset'lerini cikar; yoksa sabit kisa liste
liste_uret() {
    if [ -n "$JSON" ] && command -v python3 >/dev/null 2>&1; then
        python3 - "$JSON" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8'))
for a in d.get('araclar', []):
    l = a.get('linux')
    if not l:
        continue
    print('%s\t%s\t%s\t%.1f\t%s' % (a['proje'], a['kategori'], l['ad'], l['boyut_mb'],
                                    a.get('ne_ise_yarar', '')[:70]))
PY
    fi
}

menu() {
    bas "LINUX KURULUM MERKEZI  (paket yoneticisi: ${PM:-yok})"
    [ -n "$JSON" ] && printf '  %skaynak: %s%s\n' "$DM" "$JSON" "$S" \
                   || uy "hazir_araclar.json bulunamadi (once Windows'ta gh_arac_cek.py calistir)"

    local SATIRLAR=()
    while IFS= read -r satir; do
        [ -n "$satir" ] && SATIRLAR+=("$satir")
    done < <(liste_uret)

    local i=1
    for satir in "${SATIRLAR[@]:-}"; do
        IFS=$'\t' read -r P K A B N <<< "$satir"
        printf '  %s%2d)%s %-22s %s%-10s%s %5s MB %s%s%s\n' \
            "$B" "$i" "$S" "$P" "$DM" "$K" "$S" "$B" "$DM" "$N" "$S"
        i=$((i + 1))
    done
    echo
    echo "  [99] SISTEM: onarim / bilgi"
    echo "  [ 0] Cikis"
    read -rp "  Secim: " s

    if [ "$s" = "0" ] || [ -z "$s" ]; then
        return 1
    elif [ "$s" = "99" ]; then
        sistem_kur
    elif [ "$s" -ge 1 ] 2>/dev/null && [ "$s" -le "${#SATIRLAR[@]}" ]; then
        local satir="${SATIRLAR[$((s - 1))]}"
        IFS=$'\t' read -r P K A B N <<< "$satir"
        bas "$P ($A, $B MB)"
        # 1) paket yoneticisinde var mi?
        local paket=""
        case "$P" in
            KeePassXC) paket="keepassxc" ;;
            VLC) paket="vlc" ;;
            OBS-Studio) paket="obs-studio" ;;
            HandBrake) paket="handbrake" ;;
            mpv) paket="mpv" ;;
            Syncthing) paket="syncthing" ;;
            LocalSend) paket="localsend" ;;
            Lutris) paket="lutris" ;;
            Heroic) paket="heroic-games-launcher" ;;
            OpenTabletDriver) paket="opentabletdriver" ;;
            ventoy) paket="ventoy" ;;
            Kopia) paket="kopia" ;;
            ImHex) paket="imhex" ;;
            fwupd) paket="fwupd" ;;
            tealdeer) paket="tealdeer" ;;
        esac
        if [ -n "$paket" ] && command -v "$PM" >/dev/null 2>&1; then
            if kur "$P" "$paket"; then
                ok "$P paket yoneticisinden kuruldu"
                return 0
            fi
            uy "paket deposunda yok / basarisiz -> GitHub asset deneniyor"
        fi
        # 2) GitHub asset: dogrudan indir (resmi kaynak)
        python3 - "$JSON" "$P" <<'PY' > /tmp/.km_url.$$
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8'))
for a in d['araclar']:
    if a['proje'] == sys.argv[2] and a.get('linux'):
        print(a['linux']['url'])
        print(a['linux'].get('sha256', ''))
        break
PY
        local URL SHA
        { read -r URL; read -r SHA; } < /tmp/.km_url.$$
        rm -f /tmp/.km_url.$$
        if [ -z "${URL:-}" ]; then
            ht "indirme adresi bulunamadi: $P"
            return 0
        fi
        local DOSYA="${URL##*/}"
        local HEDEF="$HOME/Indirilenler/$DOSYA"
        mkdir -p "$HOME/Indirilenler"
        echo "  indiriliyor: $URL"
        if command -v curl >/dev/null 2>&1; then
            curl -fL --progress-bar -o "$HEDEF" "$URL" || { ht "indirme basarisiz"; return 0; }
        else
            wget -O "$HEDEF" "$URL" || { ht "indirme basarisiz"; return 0; }
        fi
        if [ -n "${SHA:-}" ]; then
            local GERCEK
            GERCEK="$(sha256sum "$HEDEF" | cut -d' ' -f1)"
            if [ "$GERCEK" = "$SHA" ]; then
                ok "sha256 dogru"
            else
                ht "sha256 UYUSMADI - dosya silindi"
                rm -f "$HEDEF"
                return 0
            fi
        else
            uy "sha256 yok (API bos dondu) - dogrulama yapilamadi"
        fi
        ok "indirildi: $HEDEF"
        case "$DOSYA" in
            *.deb) uy "kur: sudo apt install '$HEDEF'" ;;
            *.rpm) uy "kur: sudo dnf install '$HEDEF'" ;;
            *.AppImage) chmod +x "$HEDEF"; ok "calistirilabilir yapildi: $HEDEF" ;;
            *.tar.gz|*.tar.xz) uy "ac: tar -xf '$HEDEF' -C ~/Indirilenler" ;;
            *) uy "elle kur: $HEDEF" ;;
        esac
    fi
    return 0
}

# ------------------------------------------------------------------- calis
while menu; do :; done
printf '%sBitti.%s\n' "$DM" "$S"

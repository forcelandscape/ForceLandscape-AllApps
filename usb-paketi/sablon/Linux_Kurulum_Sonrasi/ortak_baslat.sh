#!/usr/bin/env bash
# =============================================================================
# GHOST RESCUE v5.1 — LINUX ORTAK CIFT-TIKLA MOTORU
# Amaç: Komut satirina TEK harf yazmadan USB'deki acik kaynak araclari calistirmak.
# - Grafik ortam varsa zenity/kdialog ile sorar; terminal penceresi acmaz.
# - Grafik diyalog yoksa ve terminale cift tiklanmadiysa kendine terminal acar.
# - Her paketin SHA-256'si linux_araclari.tsv'deki sabitle dogrulanir.
# - exFAT 'noexec' ve 'libfuse2 yok' sorunlarina takilmamak icin AppImage/tar.gz/zip
#   ~/.cache/usb-tasinabilir altina acilir ve oradan calistirilir.
# =============================================================================
set -uo pipefail

USB_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
USB_TSV="$USB_LIB_DIR/linux_araclari.tsv"
USB_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/usb-tasinabilir"

usb_has_gui() {
    [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]
}
usb_has_zenity() {
    usb_has_gui && command -v zenity >/dev/null 2>&1
}
usb_has_kdialog() {
    usb_has_gui && command -v kdialog >/dev/null 2>&1
}

usb_info() {
    local msg="$1" title="${2:-USB Kurtarma Seti}"
    if [ ! -t 0 ] && usb_has_zenity; then
        zenity --info --title="$title" --width=520 --text="$msg" 2>/dev/null || true
    elif [ ! -t 0 ] && usb_has_kdialog; then
        kdialog --title "$title" --msgbox "$msg" 2>/dev/null || true
    elif [ -t 0 ]; then
        printf "\n%s\n" "$msg"
    fi
}

usb_error() {
    local msg="$1" title="${2:-Hata}"
    if [ ! -t 0 ] && usb_has_zenity; then
        zenity --error --title="$title" --width=520 --text="$msg" 2>/dev/null || true
    elif [ ! -t 0 ] && usb_has_kdialog; then
        kdialog --title "$title" --error "$msg" 2>/dev/null || true
    elif [ -t 0 ]; then
        printf "\n[HATA] %s\n" "$msg" >&2
    fi
}

usb_ask() {
    # 0 = Evet, 1 = Hayir
    local msg="$1" title="${2:-Onay}"
    if [ ! -t 0 ] && usb_has_zenity; then
        zenity --question --title="$title" --width=560 --ok-label="Evet, indir ve aç" --cancel-label="Vazgeç" --text="$msg" 2>/dev/null
        return $?
    elif [ ! -t 0 ] && usb_has_kdialog; then
        kdialog --title "$title" --yes-label "Evet, indir ve aç" --no-label "Vazgeç" --yesno "$msg" 2>/dev/null
        return $?
    elif [ -t 0 ]; then
        local c
        read -r -p "$msg [E/H]: " c
        case "$c" in [EeYy]*) return 0 ;; *) return 1 ;; esac
    fi
    return 1
}

usb_ensure_terminal() {
    # Sihirbaz/menuler icin: cift tiklandiginda gorunur bir terminal penceresi ac.
    if [ -t 0 ] && [ -t 1 ]; then return 0; fi
    if [ "${USB_TR_TERM:-0}" = "1" ]; then return 0; fi
    local self="$1"; shift || true
    export USB_TR_TERM=1
    local t=""
    if command -v x-terminal-emulator >/dev/null 2>&1; then
        nohup x-terminal-emulator -e bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v ptyxis >/dev/null 2>&1; then
        nohup ptyxis -- bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v kgx >/dev/null 2>&1; then
        nohup kgx -e bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v gnome-terminal >/dev/null 2>&1; then
        nohup gnome-terminal -- bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v konsole >/dev/null 2>&1; then
        nohup konsole -e bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v xfce4-terminal >/dev/null 2>&1; then
        nohup xfce4-terminal -x bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v mate-terminal >/dev/null 2>&1; then
        nohup mate-terminal -x bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v qterminal >/dev/null 2>&1; then
        nohup qterminal -e bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v lxterminal >/dev/null 2>&1; then
        nohup lxterminal -e bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v kitty >/dev/null 2>&1; then
        nohup kitty bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v alacritty >/dev/null 2>&1; then
        nohup alacritty -e bash "$self" "$@" >/dev/null 2>&1 &
    elif command -v xterm >/dev/null 2>&1; then
        nohup xterm -T "Ghost Rescue USB" -e bash "$self" "$@" >/dev/null 2>&1 &
    else
        usb_error "Sistemde kullanılabilir bir terminal emülatörü bulunamadı."
        exit 1
    fi
    disown 2>/dev/null || true
    exit 0
}

usb_pause_if_spawned() {
    if [ "${USB_TR_TERM:-0}" = "1" ] && [ -t 0 ]; then
        printf "\n"
        read -r -p "Pencereyi kapatmak için Enter'a bas..." _ || true
    fi
}

usb_tsv_get() {
    local want="$1" line
    [ -f "$USB_TSV" ] || return 1
    while IFS= read -r line || [ -n "$line" ]; do
        case "$line" in \#*|"") continue ;; esac
        if [ "${line%%	*}" = "$want" ]; then
            printf "%s\n" "$line"
            return 0
        fi
    done < "$USB_TSV"
    return 1
}

usb_verify_sha() {
    local file="$1" want="$2" got
    got="$(sha256sum -- "$file" 2>/dev/null | awk '{print $1}')"
    [ -n "$got" ] && [ "$got" = "$want" ]
}

usb_download_with_progress() {
    # usb_download_with_progress <url> <outfile> <sha256> <baslik>
    local url="$1" out="$2" sha="$3" title="$4"
    local tmp="${out}.part.$$" rclog="${out}.rc.$$" errlog="${out}.err.$$"
    mkdir -p "$(dirname -- "$out")" 2>/dev/null || return 1
    rm -f "$rclog" "$errlog"
    local downloader
    if command -v curl >/dev/null 2>&1; then
        downloader=(curl -fL --retry 2 --connect-timeout 20 -sS -o "$tmp" "$url")
    elif command -v wget >/dev/null 2>&1; then
        downloader=(wget -q -O "$tmp" "$url")
    else
        usb_error "İndirme için 'curl' veya 'wget' gerekli (ikisi de bulunamadı)."
        return 1
    fi

    if [ ! -t 0 ] && usb_has_zenity; then
        (
            "${downloader[@]}" 2>"$errlog"
            echo $? > "$rclog"
        ) &
        local pid=$!
        (
            while kill -0 "$pid" 2>/dev/null; do
                echo "# $title indiriliyor... Lütfen bekleyin (iptal etmek için ağ kesilebilir)."
                sleep 1
            done
        ) | zenity --progress --title="USB Aracı İndiriliyor" --text="$title hazırlanıyor..." --pulsate --auto-close --no-cancel --width=460 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
        local rc=1
        [ -f "$rclog" ] && rc="$(cat "$rclog")"
        rm -f "$rclog"
        if [ "$rc" != "0" ]; then
            local e; e="$(tail -n 3 "$errlog" 2>/dev/null)"
            rm -f "$tmp" "$errlog"
            usb_error "İndirme başarısız oldu. İnternet bağlantını kontrol et.\n\n$e"
            return 1
        fi
        rm -f "$errlog"
    else
        if [ -t 0 ]; then printf "İndiriliyor: %s\n" "$url"; fi
        if ! "${downloader[@]}"; then
            rm -f "$tmp" "$rclog" "$errlog"
            usb_error "İndirme başarısız oldu: $url"
            return 1
        fi
        rm -f "$rclog" "$errlog"
    fi

    if ! usb_verify_sha "$tmp" "$sha"; then
        rm -f "$tmp"
        usb_error "GÜVENLİK DURDURMASI: İndirilen dosyanın SHA-256 özeti eşleşmedi!\nDosya silindi ve ÇALIŞTIRILMADI."
        return 1
    fi
    mv -f -- "$tmp" "$out"
    return 0
}

usb_find_exec() {
    local root="$1" glob="$2" hit
    hit="$(find "$root" -type f -name "$glob" 2>/dev/null | awk '{ print length($0) "\t" $0 }' | sort -n | cut -f2- | head -n 1)"
    if [ -z "$hit" ]; then
        hit="$(find "$root" -type f -name "${glob}*" ! -name "*.so*" ! -name "*.dll" 2>/dev/null | awk '{ print length($0) "\t" $0 }' | sort -n | cut -f2- | head -n 1)"
    fi
    printf "%s\n" "$hit"
}

usb_run_tool() {
    local want="$1" self="${2:-}" 
    shift 2 2>/dev/null || true
    local row
    if ! row="$(usb_tsv_get "$want")"; then
        usb_error "Araç kaydı bulunamadı: $want ($USB_TSV)"
        return 1
    fi
    local id dosya sha url tip glob tr_ad desc
    IFS=$'\t' read -r id dosya sha url tip glob tr_ad desc <<< "$row"

    local stage="$USB_CACHE/${id}_${sha:0:12}"
    local marker="$stage/.ready_${sha:0:12}"
    local payload="$USB_LIB_DIR/Uygulamalar/$dosya"
    local cached_payload="$USB_CACHE/indirilen/$dosya"

    # Eksik paket indirme gerekiyorsa ve ne TTY ne GUI diyalog varsa once terminal ac
    if [ ! -f "$marker" ] && [ ! -t 0 ] && ! usb_has_zenity && ! usb_has_kdialog && [ -n "$self" ]; then
        usb_ensure_terminal "$self" "$@"
    fi

    # 1) Paketin yerini bul / yoksa onayla indir
    if [ ! -f "$payload" ] && [ -f "$cached_payload" ] && usb_verify_sha "$cached_payload" "$sha"; then
        payload="$cached_payload"
    fi
    if [ ! -f "$payload" ]; then
        if ! usb_ask "$tr_ad [AÇIK KAYNAK]\n\nNe işe yarar: $desc\n\nBu araç henüz USB'de yok. Şimdi resmî GitHub kaynağından indirip SHA-256 doğrulayıp açayım mı?\n\nKaynak: $url" "USB Aracı İndirme Onayı"; then
            return 2
        fi
        if ! usb_download_with_progress "$url" "$payload" "$sha" "$tr_ad"; then
            # USB salt okunur / dolu olabilir -> kullanici onbellegine dus
            if ! usb_download_with_progress "$url" "$cached_payload" "$sha" "$tr_ad"; then
                return 1
            fi
            payload="$cached_payload"
        fi
    fi

    # 2) Hazirlama (yalnizca ilk calistirmada acilir)
    if [ ! -f "$marker" ]; then
        if [ ! -t 0 ] && usb_has_zenity; then
            zenity --info --title="İlk Açılış Hazırlığı" --width=440 --text="$tr_ad ilk kez açılıyor.\n\n' Tamam 'a bastıktan sonra SHA-256 doğrulanıp güvenli önbelleğe açılacak (birkaç saniye sürebilir). Sonraki açılışlar anında olacak!" 2>/dev/null || true
        elif [ -t 0 ]; then
            printf "\n== %s ==\nNe işe yarar: %s\n\nSHA-256 doğrulanıyor ve ilk açılış için hazırlanıyor...\n" "$tr_ad" "$desc"
        fi
        if ! usb_verify_sha "$payload" "$sha"; then
            usb_error "GÜVENLİK DURDURMASI:\n$dosya dosyasının SHA-256 özeti beklenen değerle uyuşmuyor!\n\nBozuk veya değiştirilmiş olabilir; çalıştırılmadı."
            return 1
        fi
        rm -rf -- "$stage.tmp.$$"
        mkdir -p -- "$stage.tmp.$$" || { usb_error "Önbellek klasörü oluşturulamadı: $HOME/.cache"; return 1; }
        local work="$stage.tmp.$$"
        case "$tip" in
            targz)
                if ! tar -xzf "$payload" -C "$work" 2>"$work/.extract_err"; then
                    usb_error "Arşiv açılamadı (tar): $(tail -n 2 "$work/.extract_err")"
                    rm -rf -- "$work"; return 1
                fi
                ;;
            zip)
                if command -v unzip >/dev/null 2>&1; then
                    if ! unzip -q -o "$payload" -d "$work" 2>"$work/.extract_err"; then
                        usb_error "ZIP açılamadı: $(tail -n 2 "$work/.extract_err")"
                        rm -rf -- "$work"; return 1
                    fi
                elif command -v python3 >/dev/null 2>&1; then
                    if ! python3 -c 'import zipfile,sys; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$payload" "$work" 2>"$work/.extract_err"; then
                        usb_error "ZIP açılamadı (python3): $(tail -n 2 "$work/.extract_err")"
                        rm -rf -- "$work"; return 1
                    fi
                else
                    usb_error "ZIP açmak için 'unzip' veya 'python3' gerekli."
                    rm -rf -- "$work"; return 1
                fi
                ;;
            appimage)
                cp -- "$payload" "$work/app.AppImage"
                chmod +x "$work/app.AppImage"
                # libfuse2 OLMADAN da calisir: Type-2 AppImage --appimage-extract
                if (cd "$work" && ./app.AppImage --appimage-extract >/dev/null 2>&1) && [ -f "$work/squashfs-root/AppRun" ]; then
                    :
                else
                    # Type-1 veya ozel AppImage: dogrudan calistirma yoluna dus
                    rm -rf -- "$work/squashfs-root"
                fi
                ;;
            *)
                usb_error "Bilinmeyen paket türü: $tip"
                rm -rf -- "$work"; return 1
                ;;
        esac
        rm -rf -- "$stage"
        mv -- "$work" "$stage"
        touch -- "$marker"
    fi

    # 3) Calistirilacak ikiliyi coz
    local bin="" rundir=""
    if [ "$tip" = "appimage" ]; then
        if [ -f "$stage/squashfs-root/AppRun" ]; then
            bin="$stage/squashfs-root/AppRun"
            rundir="$stage/squashfs-root"
        else
            bin="$stage/app.AppImage"
            rundir="$stage"
        fi
    else
        bin="$(usb_find_exec "$stage" "$glob")"
        [ -n "$bin" ] && rundir="$(dirname -- "$bin")"
    fi
    if [ -z "$bin" ] || [ ! -f "$bin" ]; then
        rm -f -- "$marker"
        usb_error "$tr_ad içinde çalıştırılabilir dosya ($glob) bulunamadı. Bir dahaki açılışta yeniden hazırlanacak."
        return 1
    fi
    chmod +x -- "$bin" 2>/dev/null || true

    # Ilk calistirmada kisa ipuclari
    if [ ! -f "$stage/.hint_shown" ]; then
        touch -- "$stage/.hint_shown" 2>/dev/null || true
        case "$id" in
            openrgb_linux)
                usb_info "OpenRGB açılıyor.\n\nAnakart/RAM RGB denetimi ilk seferde 'erişim reddedildi' derse, Linux Ana Menü > [9] Sistem Kurulum Sonrası Sihirbazı > [4] adımından udev kurallarını tek tıkla kurabilirsin.\n\nDiğer RGB yazılımları aynı anda açık olmasın!" "OpenRGB İpucu"
                ;;
            protonupqt_linux)
                usb_info "ProtonUp-Qt açılıyor.\n\n1) 'Add version' (Sürüm ekle) > GE-Proton seç > Install.\n2) Steam/Heroic'i KAPATIP YENİDEN AÇ.\n3) Oyunda Özellikler > Uyumluluk > GE-Proton'u seç." "GE-Proton İpucu"
                ;;
            ludusavi_linux)
                usb_info "Ludusavi açılıyor.\n\nWindows ile ORTAK yedek kullanmak için yedek klasörünü USB üzerinde şu klasör seç:\n$USB_LIB_DIR/../Yedekler/Oyun_Kayitlari_Ludusavi\n\nGeri yüklemeden önce oyunların kapalı olduğundan emin ol!" "Ludusavi İpucu"
                ;;
        esac
    fi

    if [ -t 0 ]; then printf "[OK] Açılıyor: %s\n" "$tr_ad"; fi
    if [ -n "$rundir" ]; then
        (cd "$rundir" && nohup setsid "$bin" >/dev/null 2>&1 </dev/null &)
    else
        nohup setsid "$bin" >/dev/null 2>&1 </dev/null &
    fi
    return 0
}

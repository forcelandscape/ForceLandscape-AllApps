#!/usr/bin/env bash
# GHOST RESCUE USB — LINUX TURKCE ANA MENU (komut yazmadan cift tikla!)
BURASI="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=ortak_baslat.sh
. "$BURASI/ortak_baslat.sh"

usb_linux_open_guide() {
    local g="$BURASI/0_ONCE_OKU_LINUX.txt"
    if usb_has_gui && command -v xdg-open >/dev/null 2>&1; then
        nohup xdg-open "$g" >/dev/null 2>&1 &
    else
        usb_ensure_terminal bash -c "less \"$g\""
    fi
}

usb_linux_wizard() {
    # Sistem degisikligi yapan sihirbaz gorunur terminalde calisir (sudo sifresi icin)
    local target="$1"
    if [ -t 0 ] && [ -t 1 ]; then
        bash "$BURASI/$target"
    else
        export USB_TR_TERM=1
        local full="$BURASI/$target"
        if command -v x-terminal-emulator >/dev/null 2>&1; then
            nohup x-terminal-emulator -e bash -c "bash \"$full\"; read -r -p 'Kapatmak için Enter...' _" >/dev/null 2>&1 &
        elif command -v ptyxis >/dev/null 2>&1; then
            nohup ptyxis -- bash -c "bash \"$full\"; read -r -p 'Kapatmak için Enter...' _" >/dev/null 2>&1 &
        elif command -v kgx >/dev/null 2>&1; then
            nohup kgx -e bash -c "bash \"$full\"; read -r -p 'Kapatmak için Enter...' _" >/dev/null 2>&1 &
        elif command -v gnome-terminal >/dev/null 2>&1; then
            nohup gnome-terminal -- bash -c "bash \"$full\"; read -r -p 'Kapatmak için Enter...' _" >/dev/null 2>&1 &
        elif command -v konsole >/dev/null 2>&1; then
            nohup konsole -e bash -c "bash \"$full\"; read -r -p 'Kapatmak için Enter...' _" >/dev/null 2>&1 &
        elif command -v xfce4-terminal >/dev/null 2>&1; then
            nohup xfce4-terminal -x bash -c "bash \"$full\"; read -r -p 'Kapatmak için Enter...' _" >/dev/null 2>&1 &
        elif command -v mate-terminal >/dev/null 2>&1; then
            nohup mate-terminal -x bash -c "bash \"$full\"; read -r -p 'Kapatmak için Enter...' _" >/dev/null 2>&1 &
        else
            usb_ensure_terminal "$BURASI/00_BASLA_LINUX_ANA_MENU.sh"
            return
        fi
        disown 2>/dev/null || true
    fi
}

while true; do
    choice=""
    if usb_has_zenity; then
        args=(--list --radiolist --width=1060 --height=680
              --title="Ghost Rescue USB — Linux Ana Menü (Çift Tıkla & Komutsuz)"
              --text="İstediğin aracı veya işlemi seç ve <b>Seç / Tamam</b> düğmesine bas.\nTüm taşınabilir araçlar <b>AÇIK KAYNAK</b> ve SHA-256 doğrulamalıdır; kurulum gerekmez."
              --column="" --column="No" --column="Araç / İşlem" --column="Ne İşe Yarar?")
        i=0
        while IFS= read -r line || [ -n "$line" ]; do
            case "$line" in \#*|"") continue ;; esac
            i=$((i+1))
            IFS=$'\t' read -r id dosya sha url tip glob tr_ad desc <<< "$line"
            first="FALSE"; [ "$i" -eq 1 ] && first="TRUE"
            args+=("$first" "$i" "$tr_ad [AÇIK KAYNAK]" "$desc")
        done < "$USB_TSV"
        args+=("FALSE" "9" "Sistem Kurulum Sonrası Sihirbazı" "Güncelleme, Timeshift yedeği, NVIDIA + MOK, CoolerControl fan, Steam/MangoHud, GRUB saat")
        args+=("FALSE" "10" "Ventoy Kalıcı Bellek (Persistence) Oluştur" "Canlı Linux oturumundaki değişikliklerin USB'de kayıtlı kalması için casper-rw.dat üretir")
        args+=("FALSE" "11" "Linux Altın Rehberi Oku" "Kurulum öncesi/sırası/sonrası adımlar, çift boot ve akla gelmeyen tuzaklar")
        choice="$(zenity "${args[@]}" 2>/dev/null)" || break
    elif usb_has_kdialog; then
        kargs=()
        i=0
        while IFS= read -r line || [ -n "$line" ]; do
            case "$line" in \#*|"") continue ;; esac
            i=$((i+1))
            IFS=$'\t' read -r id dosya sha url tip glob tr_ad desc <<< "$line"
            kargs+=("$i" "$tr_ad — $desc")
        done < "$USB_TSV"
        kargs+=("9" "Sistem Kurulum Sonrası Sihirbazı (NVIDIA / Fan / Oyun / GRUB)")
        kargs+=("10" "Ventoy Kalıcı Bellek (Persistence) Oluştur")
        kargs+=("11" "Linux Altın Rehberi Oku")
        choice="$(kdialog --title "Ghost Rescue USB — Linux Ana Menü" --menu "Bir araç veya işlem seç:" "${kargs[@]}" 2>/dev/null)" || break
    else
        usb_ensure_terminal "$0" "$@"
        clear
        printf "======================================================================\n"
        printf " GHOST RESCUE USB — LINUX ANA MENU (sadece numara yaz + Enter)\n"
        printf "======================================================================\n"
        i=0
        while IFS= read -r line || [ -n "$line" ]; do
            case "$line" in \#*|"") continue ;; esac
            i=$((i+1))
            IFS=$'\t' read -r id dosya sha url tip glob tr_ad desc <<< "$line"
            printf " [%2d] %s [AÇIK KAYNAK]\n      -> %s\n" "$i" "$tr_ad" "$desc"
        done < "$USB_TSV"
        printf " [ 9] Sistem Kurulum Sonrası Sihirbazı (NVIDIA / Timeshift / Fan / Oyun / GRUB)\n"
        printf " [10] Ventoy Kalıcı Bellek (Persistence) Oluştur\n"
        printf " [11] Linux Altın Rehberi Oku\n"
        printf " [ 0] Çıkış\n"
        read -r -p "Seçimin: " choice
        if [ "$choice" = "0" ] || [ -z "$choice" ]; then break; fi
    fi

    case "$choice" in
        [1-8])
            sel_row="$(sed -n "$((choice + 1))p" "$USB_TSV")"
            sel_id="${sel_row%%	*}"
            [ -n "$sel_id" ] && usb_run_tool "$sel_id" "$0"
            ;;
        9)  usb_linux_wizard "Linux_Kurulum_Sonrasi.sh" ;;
        10) usb_linux_wizard "Ventoy_Kalici_Bellek_Olustur.sh" ;;
        11) usb_linux_open_guide ;;
        *)  [ -t 0 ] || break ;;
    esac
done
exit 0

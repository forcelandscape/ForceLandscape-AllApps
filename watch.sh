#!/system/bin/sh
# ============================================================
#  Force Landscape v2.24.0 — canli yon & tam ekran izleyicisi
#  1) Uygulama bazli ozel yonleri (dikey / yatay kilit / birak)
#     on plana geldigi anda GERCEK ekran/pencere yonune uygular,
#     uygulamadan cikilinca kullanicinin onceki yon ayarini aynen
#     geri yukler.
#  2) "yatay zorla" / "ekrana yay" listesindeki uygulamalarin
#     gorevini tam ekran olcusune getirir (MIUI orta-pencereyi ezer).
#  3) MIUI'nin zamanla kapattigi ignore-orientation ayarini korur
#     (ozel dikey/birak aktif degilken).
# ============================================================
MODDIR=${0%/*}
[ -f "$MODDIR/landscape.sh" ] || MODDIR=/data/adb/modules/force_landscape_all
. "$MODDIR/landscape.sh"

WATCH_BASE="$FL_DIR/watch_base.state"
WATCH_DARK_BASE="$FL_DIR/watch_dark.state"
say() { echo "[$(date '+%H:%M:%S')] izleyici: $*" >> "$FL_LOG" 2>/dev/null; }

w_save_dark() {
    [ -f "$WATCH_DARK_BASE" ] && return 0
    _di=$(settings get secure accessibility_display_inversion_enabled 2>/dev/null | tr -d '\r')
    case "$_di" in 0|1) : ;; *) _di=0 ;; esac
    _dd=$(settings get secure reduce_bright_colors_activated 2>/dev/null | tr -d '\r')
    case "$_dd" in 0|1) : ;; *) _dd=0 ;; esac
    _dl=$(settings get secure reduce_bright_colors_level 2>/dev/null | tr -d '\r')
    case "$_dl" in ''|*[!0-9]*) _dl=50 ;; esac
    {
        echo "BASE_INV=$_di"
        echo "BASE_DIM=$_dd"
        echo "BASE_DIM_LVL=$_dl"
    } > "$WATCH_DARK_BASE" 2>/dev/null
    chmod 0644 "$WATCH_DARK_BASE" 2>/dev/null
}

w_restore_dark() {
    [ -f "$WATCH_DARK_BASE" ] || return 0
    BASE_INV=0; BASE_DIM=0; BASE_DIM_LVL=50
    . "$WATCH_DARK_BASE" 2>/dev/null
    rm -f "$WATCH_DARK_BASE" 2>/dev/null
    settings put secure accessibility_display_inversion_enabled "${BASE_INV:-0}" >/dev/null 2>&1
    settings put secure reduce_bright_colors_level "${BASE_DIM_LVL:-50}" >/dev/null 2>&1
    settings put secure reduce_bright_colors_activated "${BASE_DIM:-0}" >/dev/null 2>&1
    setprop debug.hwui.force_dark false >/dev/null 2>&1
}

w_save_base() {
    [ -f "$WATCH_BASE" ] && return 0
    _ba=$(settings get system accelerometer_rotation 2>/dev/null | tr -d '\r')
    case "$_ba" in 0|1) : ;; *) _ba=1 ;; esac
    _bu=$(wm user-rotation -d 0 2>/dev/null | tr -d '\r' | head -n 1)
    [ -n "$_bu" ] || _bu=$(wm user-rotation 2>/dev/null | tr -d '\r' | head -n 1)
    case "$_bu" in
        lock*) : ;;
        *)     _bu="free" ;;
    esac
    _bi=$(wm get-ignore-orientation-request -d 0 2>/dev/null | tr -d '\r')
    case "$_bi" in *false*) _bi=false ;; *) _bi=true ;; esac
    {
        echo "BASE_ACC=$_ba"
        echo "BASE_UROT=$_bu"
        echo "BASE_IGN=$_bi"
    } > "$WATCH_BASE" 2>/dev/null
    chmod 0644 "$WATCH_BASE" 2>/dev/null
}

w_restore_base() {
    [ -f "$WATCH_BASE" ] || return 0
    BASE_ACC=1; BASE_UROT="free"; BASE_IGN="true"
    . "$WATCH_BASE" 2>/dev/null
    rm -f "$WATCH_BASE" 2>/dev/null
    wm set-ignore-orientation-request -d 0 "${BASE_IGN:-true}" >/dev/null 2>&1 || \
    wm set-ignore-orientation-request "${BASE_IGN:-true}" >/dev/null 2>&1
    case "${BASE_UROT:-free}" in
        lock\ [0-3])
            _la=${BASE_UROT#lock }
            wm user-rotation -d 0 lock "$_la" >/dev/null 2>&1 || wm user-rotation lock "$_la" >/dev/null 2>&1 ;;
        *)
            wm user-rotation -d 0 free >/dev/null 2>&1 || wm user-rotation free >/dev/null 2>&1 ;;
    esac
    settings put system accelerometer_rotation "${BASE_ACC:-1}" >/dev/null 2>&1
}

# landscape.sh TERM tuzagini ez: kapanirken onceki yonu ve karanlik ayarini geri yukle
trap 'w_restore_base; w_restore_dark; rm -f "$FL_DIR/watch.pid" 2>/dev/null; exit 0' TERM INT

fl_prepare
# Eski / cift watch.sh orneklerini temizle (asla duplicate surec calismasin)
for _pp in $(ps -ef 2>/dev/null | awk -v me="$$" -v par="$PPID" '/force_landscape_all\/watch\.sh/ && !/awk/ && !/webui\.sh/ && !/ -c / { if ($2 != me && $2 != par) print $2 }'); do
    kill -9 "$_pp" 2>/dev/null
done
# Onceki oturumdan yarim kalmis per-app yon veya karanlik kilidi varsa temizle
w_restore_base
w_restore_dark

echo $$ > "$FL_DIR/watch.pid" 2>/dev/null

_r_cut() { printf '%s' "$1" | cut -d'|' -f2-; }
_want=$(sed -n 's/^WATCH_FULLSCREEN=//p' "$FL_CFG" 2>/dev/null | head -n 1)
[ -n "$_want" ] || _want=true
if [ "$_want" != "true" ]; then
    say "kapali (WATCH_FULLSCREEN=false)"
    rm -f "$FL_DIR/watch.pid" 2>/dev/null
    exit 0
fi
say "basladi (pid $$)"

_last=""
_last_t=0
_n=0
_ign_t=0
_ov_mode="none"
_ov_pkg=""
_dk_mode="none"
_dk_pkg=""

while :; do
    # modul devre disi birakildiysa temizle ve cik
    [ -f "$MODDIR/disable" ] && { w_restore_base; w_restore_dark; say "modul devre disi -> cikiliyor"; break; }

    # v2.24.0: MIUI belirli araliklarla ignoreOrientationRequest'i false'a ceker.
    # Yalnizca aktif bir dikey/birak gecersiz kilmasi YOKKEN (none) 30 sn'de bir koru.
    _now_ign=$(date +%s)
    if [ "$_ov_mode" = "none" ] && [ $((_now_ign - _ign_t)) -ge 30 ] && [ ! -f "$FL_PAUSE" ]; then
        _ign_t=$_now_ign
        _rmode=$(sed -n 's/^ROTATION_MODE=//p' "$FL_CFG" 2>/dev/null | head -n 1)
        _iwant=$(sed -n 's/^IGNORE_ORIENTATION=//p' "$FL_CFG" 2>/dev/null | head -n 1)
        [ -n "$_rmode" ] || _rmode=auto
        [ -n "$_iwant" ] || _iwant=true
        if [ "$_rmode" != "off" ] && [ "$_iwant" = "true" ]; then
            _ic=$(wm get-ignore-orientation-request -d 0 2>/dev/null)
            case "$_ic" in
                *false*)
                    wm set-ignore-orientation-request -d 0 true >/dev/null 2>&1
                    case "$(wm get-ignore-orientation-request -d 0 2>/dev/null)" in
                        *true*) say "ignore-orientation MIUI tarafindan kapanmisti -> tekrar acildi" ;;
                    esac ;;
            esac
        fi
    fi

    # On plandaki gercek uygulamayi oku (klavye / bildirim perdesi degil, topResumedActivity)
    _fg=$(dumpsys activity activities 2>/dev/null | tr -d '\r' | \
          grep -m1 -E 'topResumedActivity|mResumedActivity' | \
          grep -oE '[a-zA-Z][a-zA-Z0-9_.]*/[a-zA-Z0-9_.$]+' | head -n 1 | cut -d/ -f1)

    case "$_fg" in
        ""|android|com.android.systemui|com.android.permissioncontroller)
            sleep 1
            continue ;;
    esac

    # ---- 1) Uygulama bazli CANLI yon uygulamasi (dikey | yatay | never/birak) ----
    # NOT: Dosyalari dogrudan oku (FL_MAPS_LOADED onbellegi WebUI degisikliklerini kacirir!)
    _want_ov="none"
    if [ ! -f "$FL_PAUSE" ]; then
        _yo=$(fl_yon_get "$_fg")
        case "$_yo" in
            dikey)  _want_ov="dikey" ;;
            ortada) _want_ov="ortada" ;;
            yatay)  _want_ov="yatay" ;;
            *)
                if [ -s "$FL_NEVER" ] && grep -qx "$_fg" "$FL_NEVER" 2>/dev/null; then
                    _want_ov="never"
                fi ;;
        esac
    fi

    if [ "$_want_ov" != "$_ov_mode" ] || { [ "$_want_ov" != "none" ] && [ "$_fg" != "$_ov_pkg" ]; }; then
        if [ "$_want_ov" = "none" ] || [ "$_want_ov" = "ortada" ]; then
            w_restore_base
            [ "$_ov_mode" != "none" ] && [ "$_ov_mode" != "ortada" ] && say "$_ov_pkg cikildi -> genel yon geri yuklendi"
            _ov_mode="$_want_ov"
            _ov_pkg=""
            [ "$_want_ov" = "ortada" ] && _ov_pkg="$_fg"
        else
            w_save_base
            case "$_want_ov" in
                dikey)
                    wm set-ignore-orientation-request -d 0 false >/dev/null 2>&1 || \
                    wm set-ignore-orientation-request false >/dev/null 2>&1
                    settings put system accelerometer_rotation 0 >/dev/null 2>&1
                    wm user-rotation -d 0 lock 0 >/dev/null 2>&1 || wm user-rotation lock 0 >/dev/null 2>&1
                    say "$_fg -> DIKEY kilit uygulandi (ROTATION_0)" ;;
                yatay)
                    _la=$(sed -n 's/^ROTATION=//p' "$FL_CFG" 2>/dev/null | head -n 1)
                    case "$_la" in 1|3) : ;; *) _la=1 ;; esac
                    wm set-ignore-orientation-request -d 0 true >/dev/null 2>&1 || \
                    wm set-ignore-orientation-request true >/dev/null 2>&1
                    settings put system accelerometer_rotation 0 >/dev/null 2>&1
                    wm user-rotation -d 0 lock "$_la" >/dev/null 2>&1 || wm user-rotation lock "$_la" >/dev/null 2>&1
                    say "$_fg -> YATAY kilit uygulandi (aci=$_la)" ;;
                never)
                    wm set-ignore-orientation-request -d 0 false >/dev/null 2>&1 || \
                    wm set-ignore-orientation-request false >/dev/null 2>&1
                    wm user-rotation -d 0 free >/dev/null 2>&1 || wm user-rotation free >/dev/null 2>&1
                    settings put system accelerometer_rotation 1 >/dev/null 2>&1
                    say "$_fg -> DOKUNMA (dogal yon acildi)" ;;
            esac
            _ov_mode="$_want_ov"
            _ov_pkg="$_fg"
        fi
    fi

    # ---- 1b) Uygulama bazli CANLI karanlik mod (siyah | karart | miui) ----
    _want_dk="none"
    if [ ! -f "$FL_PAUSE" ] && [ -s "$FL_DARK_LIST" ]; then
        _dko=$(fl_dark_get "$_fg")
        case "$_dko" in
            siyah|karart|miui) _want_dk="$_dko" ;;
        esac
    fi
    if [ "$_want_dk" != "$_dk_mode" ] || { [ "$_want_dk" != "none" ] && [ "$_fg" != "$_dk_pkg" ]; }; then
        if [ "$_want_dk" = "none" ]; then
            w_restore_dark
            say "$_dk_pkg cikildi -> karanlik mod geri yuklendi"
            _dk_mode="none"
            _dk_pkg=""
        else
            w_save_dark
            case "$_want_dk" in
                siyah)
                    settings put secure reduce_bright_colors_activated 0 >/dev/null 2>&1
                    settings put secure accessibility_display_inversion_enabled 1 >/dev/null 2>&1
                    say "$_fg -> ZORLA SIYAH (GPU ters cevirme acildi)" ;;
                karart)
                    settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
                    settings put secure reduce_bright_colors_level 75 >/dev/null 2>&1
                    settings put secure reduce_bright_colors_activated 1 >/dev/null 2>&1
                    say "$_fg -> GOZ KARARTMA (%75 Extra Dim acildi)" ;;
                miui)
                    settings put secure accessibility_display_inversion_enabled 0 >/dev/null 2>&1
                    settings put secure reduce_bright_colors_activated 0 >/dev/null 2>&1
                    setprop debug.hwui.force_dark true >/dev/null 2>&1
                    say "$_fg -> MIUI/HWUI zorla karanlik acildi" ;;
            esac
            _dk_mode="$_want_dk"
            _dk_pkg="$_fg"
        fi
    fi

    # ---- 2) Tam ekran (MIUI orta-pencere ezici) ----
    if [ "$_want_ov" != "dikey" ] && [ "$_want_ov" != "ortada" ] && [ "$_want_ov" != "never" ]; then
        _need=no
        if [ -s "$FL_FORCE" ] && grep -qx "$_fg" "$FL_FORCE" 2>/dev/null; then _need=yes; fi
        if [ "$_need" = "no" ] && [ -s "$FL_APPMODE" ] && grep -qx "$_fg" "$FL_APPMODE" 2>/dev/null; then _need=yes; fi
        if [ "$_need" = "yes" ]; then
            _now=$(date +%s)
            if [ "$_fg" != "$_last" ] || [ $((_now - _last_t)) -ge 15 ]; then
                _last="$_fg"; _last_t=$_now
                _r=$(fl_task_fullscreen "$_fg")
                case "$_r" in
                    OK*)   _n=$((_n + 1))
                           say "$_fg -> $(_r_cut "$_r")" ;;
                    HATA*) say "$_fg -> $(_r_cut "$_r")" ;;
                    *)     say "$_fg -> olculemedi: $(_r_cut "$_r")" ;;
                esac
            fi
        fi
    fi
    sleep 1
done
w_restore_base
w_restore_dark
rm -f "$FL_DIR/watch.pid" 2>/dev/null
say "bitti (toplam $_n tam ekran)"
exit 0

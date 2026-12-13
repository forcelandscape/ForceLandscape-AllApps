#!/system/bin/sh
# ============================================================
#  Force Landscape v2.10 — tam ekran izleyicisi
#  One plana gelen uygulama "yatay zorla" listesindeyse gorevini
#  tam ekran olcusune getirir (MIUI orta-pencereyi calisma aninda
#  ezer). Dusuk maliyet: 3 sn'de bir tek dumpsys, islem yoksa cikis.
#  Kapatmak icin: /data/adb/force_landscape/config.conf icinde
#  WATCH_FULLSCREEN=false yap veya WebUI > Ayarlar > izleyiciyi kapat.
# ============================================================
MODDIR=${0%/*}
[ -f "$MODDIR/landscape.sh" ] || MODDIR=/data/adb/modules/force_landscape_all
. "$MODDIR/landscape.sh"
# landscape.sh TERM tuzagini ez: watch.sh kapatilirken temiz ciksin, sahte crash yazmasin
trap 'rm -f "$FL_DIR/watch.pid" 2>/dev/null; exit 0' TERM INT

fl_prepare
# Eski / cift watch.sh orneklerini temizle (asla duplicate surec calismasin)
for _pp in $(ps -ef 2>/dev/null | awk -v me="$$" -v par="$PPID" '/force_landscape_all\/watch\.sh/ && !/awk/ && !/webui\.sh/ && !/ -c / { if ($2 != me && $2 != par) print $2 }'); do
    kill -9 "$_pp" 2>/dev/null
done
echo $$ > "$FL_DIR/watch.pid" 2>/dev/null
LOG="$FL_LOG"
say() { echo "[$(date '+%H:%M:%S')] izleyici: $*" >> "$LOG" 2>/dev/null; }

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
while :; do
    # modul devre disi birakildiysa cik
    [ -f "$MODDIR/disable" ] && { say "modul devre disi -> cikiliyor"; break; }

    # v2.24.0: MIUI belirli araliklarla ignoreOrientationRequest'i false'a ceker.
    # 30 sn'de bir denetle; yalnizca ekran acikken ve gercekten true'ya donerse logla.
    _now_ign=$(date +%s)
    if [ $((_now_ign - _ign_t)) -ge 30 ] && [ ! -f "$FL_PAUSE" ]; then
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

    # v2.10: ActivityRecord{1a2b u0 com.pkg/.Act} -> com.pkg
    _dd=$(dumpsys activity activities 2>/dev/null | tr -d '\r')
    _fg=$(printf '%s\n' "$_dd" | grep -m1 -E 'topResumedActivity|mResumedActivity' | \
          grep -oE '[a-zA-Z][a-zA-Z0-9_.]*/[a-zA-Z0-9_.$]+' | head -n 1 | cut -d/ -f1)
    [ -n "$_fg" ] || _fg=$(printf '%s\n' "$_dd" | \
          grep -oE '[a-zA-Z][a-zA-Z0-9_.]*/[a-zA-Z0-9_.$]+' | head -n 1 | cut -d/ -f1)

    if [ -n "$_fg" ]; then
        fl_maps_load 2>/dev/null
        _need=no
        case "$FL_FORCE_MAP" in *" $_fg "*) _need=yes ;; esac
        if [ "$_need" = "no" ] && fl_appmode_has "$_fg" 2>/dev/null; then _need=yes; fi
        if [ "$_need" = "yes" ]; then
            _now=$(date +%s)
            if [ "$_fg" != "$_last" ] || [ $((_now - _last_t)) -ge 15 ]; then
                _last="$_fg"; _last_t=$_now
                _r=$(fl_task_fullscreen "$_fg")
                case "$_r" in
                    OK*)   _n=$((_n + 1))
                           say "$_fg -> $(_r_cut "$_r")" ;;
                    HATA*) say "$_fg -> $(_r_cut "$_r")" ;;
                    *)     say "$_fg -> olculemedi: $(_r_cut "$_r")" ;;   # v2.21: bu sonuc da loga dussun
                esac
            fi
        fi
    fi
    sleep 3
done
rm -f "$FL_DIR/watch.pid" 2>/dev/null
say "bitti (toplam $_n tam ekran)"
exit 0

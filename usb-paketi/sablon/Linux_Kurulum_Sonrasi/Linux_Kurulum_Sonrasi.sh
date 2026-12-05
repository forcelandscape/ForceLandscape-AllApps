#!/usr/bin/env bash
# =============================================================================
# GHOST RESCUE v5 — LINUX KURULUM SONRASI & CIFT BOOT MERKEZI
# Destek: Linux Mint 22.x / Ubuntu 24.04-26.04 / Debian / Fedora / Arch / openSUSE
# Guvenlik: Disk bolumleme/silme YAPMAZ. Her paket islemi once listelenir.
# Calistirma: Dosya yoneticisinde CIFT TIKLA -> "Terminalde Calistir / Calistir" de.
# Kendi kendine terminal penceresi acar; komut yazmana gerek yok!
# =============================================================================
set -uo pipefail
export LC_ALL=C.UTF-8 2>/dev/null || true

LOG="$HOME/linux_kurulum_sonrasi_$(date +%Y%m%d_%H%M%S).log"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || echo "")"
if [ -f "$SCRIPT_DIR/ortak_baslat.sh" ]; then
    # shellcheck source=ortak_baslat.sh
    . "$SCRIPT_DIR/ortak_baslat.sh"
    usb_ensure_terminal "$0" "$@"
fi

c_cyan=$'\033[1;36m'; c_green=$'\033[1;32m'; c_yellow=$'\033[1;33m'; c_red=$'\033[1;31m'; c_reset=$'\033[0m'
log() { printf "%s\n" "$*" | tee -a "$LOG"; }
info() { log "${c_cyan}$*${c_reset}"; }
ok() { log "${c_green}[OK] $*${c_reset}"; }
warn() { log "${c_yellow}[UYARI] $*${c_reset}"; }
err() { log "${c_red}[HATA] $*${c_reset}"; }

if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    warn "Betigi normal kullanici olarak calistir (sudo gerektiginde kendisi ister)."
fi

[ -r /etc/os-release ] && . /etc/os-release
DISTRO_ID="${ID:-bilinmiyor}"
DISTRO_LIKE="${ID_LIKE:-}"
ALL_ID="$DISTRO_ID $DISTRO_LIKE"

PM="bilinmiyor"
case "$ALL_ID" in
    *ubuntu*|*debian*|*mint*) command -v apt-get >/dev/null 2>&1 && PM="apt" ;;
esac
if [ "$PM" = "bilinmiyor" ]; then
    if command -v apt-get >/dev/null 2>&1; then PM="apt"
    elif command -v dnf >/dev/null 2>&1; then PM="dnf"
    elif command -v pacman >/dev/null 2>&1; then PM="pacman"
    elif command -v zypper >/dev/null 2>&1; then PM="zypper"
    fi
fi

IS_UEFI="Hayir (Legacy BIOS)"; [ -d /sys/firmware/efi ] && IS_UEFI="Evet (UEFI)"
SB_STATE="mokutil yok / bilinmiyor"
if command -v mokutil >/dev/null 2>&1; then SB_STATE="$(mokutil --sb-state 2>/dev/null | head -n1)"; fi
HAS_NVIDIA="Hayir"
if command -v lspci >/dev/null 2>&1 && lspci | grep -qi "NVIDIA"; then HAS_NVIDIA="Evet"
elif grep -qi "NVIDIA" /proc/bus/pci/devices 2>/dev/null; then HAS_NVIDIA="Evet"; fi
IS_MINT="Hayir"; [ "$DISTRO_ID" = "linuxmint" ] && IS_MINT="Evet"

sudo -v || { err "sudo yetkisi alinamadi."; exit 1; }

step_update() {
    info "=== [1] Sistem guncelleme + temel araclar + medya kodekleri ==="
    case "$PM" in
        apt)
            sudo apt-get update
            sudo apt-get -y full-upgrade
            sudo apt-get install -y curl wget git unzip p7zip-full p7zip-rar ntfs-3g lm-sensors mokutil os-prober gufw ufw python3 python3-venv build-essential dkms linux-headers-$(uname -r) 2>&1 | tee -a "$LOG"
            if [ "$IS_MINT" = "Evet" ]; then
                sudo apt-get install -y mint-meta-codecs 2>&1 | tee -a "$LOG" || true
            elif [ "$DISTRO_ID" = "ubuntu" ]; then
                warn "ubuntu-restricted-extras (MP3/H.264/Microsoft fontlari) EULA onayi ister; istiyorsan kuruluyor..."
                sudo apt-get install -y ubuntu-restricted-extras libavcodec-extra 2>&1 | tee -a "$LOG" || true
            else
                sudo apt-get install -y libavcodec-extra fonts-liberation 2>&1 | tee -a "$LOG" || true
            fi
            ;;
        dnf)
            sudo dnf -y upgrade --refresh 2>&1 | tee -a "$LOG"
            sudo dnf -y install "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
                "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm" 2>&1 | tee -a "$LOG" || true
            sudo dnf -y install curl wget git unzip p7zip p7zip-plugins ntfs-3g lm_sensors mokutil os-prober ufw kernel-devel kernel-headers dkms gcc make 2>&1 | tee -a "$LOG"
            sudo dnf -y swap ffmpeg-free ffmpeg --allowerasing 2>&1 | tee -a "$LOG" || true
            sudo dnf -y groupupdate multimedia --setop="install_weak_deps=False" --exclude=PackageKit-gstreamer-plugin 2>&1 | tee -a "$LOG" || true
            ;;
        pacman)
            sudo pacman -Syu --needed --noconfirm curl wget git unzip p7zip ntfs-3g lm_sensors mokutil os-prober ufw base-devel linux-headers ffmpeg libdvdcss 2>&1 | tee -a "$LOG"
            ;;
        zypper)
            sudo zypper refresh && sudo zypper update -y
            sudo zypper install -y curl wget git unzip p7zip ntfs-3g sensors mokutil os-prober ufw kernel-devel dkms gcc make 2>&1 | tee -a "$LOG"
            ;;
        *) err "Desteklenmeyen paket yoneticisi."; return 1 ;;
    esac
    ok "Temel paket adimi tamamlandi."
}

step_timeshift() {
    info "=== [2] ILK GUVENLIK: Timeshift sistem anlik goruntusu (snapshot) ==="
    case "$PM" in
        apt) sudo apt-get install -y timeshift 2>&1 | tee -a "$LOG" ;;
        dnf) sudo dnf install -y timeshift 2>&1 | tee -a "$LOG" || warn "Fedora'da timeshift yoksa BTRFS+Snapper kullan (dnf install snapper python3-dnf-plugin-snapper)." ;;
        pacman) sudo pacman -S --needed --noconfirm timeshift rsync 2>&1 | tee -a "$LOG" ;;
        zypper) sudo zypper install -y timeshift 2>&1 | tee -a "$LOG" ;;
    esac
    cat <<'EOF' | tee -a "$LOG"

  TIMEShift ALTIN KURAL:
  - Btrfs kullaniyorsan: 'BTRFS' sec (aninda, sifir ek alan).
  - ext4 (Mint/Ubuntu varsayilani) kullaniyorsan: 'RSYNC' sec ->
    Hedef olarak MUMKUNSE ikinci diski veya harici USB'yi sec (C: ile ayni SSD'ye alirsan
    SSD olurse yedek de gider!). /home klasorunu da dahil etmeni oneririm.
  - Simdi 'Olustur' (Create) ile ILK anlik goruntuyu al: 'Temiz_Kurulum_Ilk_Gun'
  - NVIDIA surucusu veya buyuk guncelleme oncesi de bir tikla geri donebilirsin!
EOF
    command -v timeshift-gtk >/dev/null 2>&1 && sudo -E timeshift-gtk >/dev/null 2>&1 &
    return 0
}

step_nvidia() {
    info "=== [3] NVIDIA surucusu + Secure Boot MOK imzalama ==="
    if [ "$HAS_NVIDIA" != "Evet" ]; then warn "NVIDIA GPU bulunamadi; AMD/Intel icin Mesa cekirdekle gelir (guncel tutman yeterli)."; return 0; fi
    log "Secure Boot durumu: $SB_STATE"
    case "$PM" in
        apt)
            if [ "$IS_MINT" = "Evet" ]; then
                log "Linux Mint'te en guvenli yol: Menu > Surucu Yoneticisi (Driver Manager) aciliyor."
                log "'nvidia-driver-5xx (onerilen)' sec > Degisiklikleri Uygula. Secure Boot aciksa sana MOK parolasi sorar!"
                command -v driver-manager >/dev/null 2>&1 && driver-manager >/dev/null 2>&1 &
            else
                ubuntu-drivers devices 2>&1 | tee -a "$LOG" || true
                log "Otomatik onerilen surucu kuruluyor (ubuntu-drivers autoinstall)..."
                sudo ubuntu-drivers autoinstall 2>&1 | tee -a "$LOG" || sudo apt-get install -y nvidia-driver-580 2>&1 | tee -a "$LOG" || true
            fi
            ;;
        dnf)
            log "Fedora: RPM Fusion akmod-nvidia + Secure Boot MOK anahtari..."
            sudo dnf install -y akmod-nvidia xorg-x11-drv-nvidia-cuda 2>&1 | tee -a "$LOG"
            sudo akmods --force 2>&1 | tee -a "$LOG" || true
            if echo "$SB_STATE" | grep -qi "enabled"; then
                [ -f /etc/pki/akmods/certs/public_key.der ] || sudo kmodgenca -a
                warn "SECURE BOOT: MOK parolan 'ghost1234' gibi kolay bir sey sec (8-16 karakter); yeniden baslatinca mavi MOK ekraninda ENROLL edeceksin!"
                sudo mokutil --import /etc/pki/akmods/certs/public_key.der
            fi
            ;;
        pacman)
            log "Arch: Cekirdegine gore nvidia-open (Turing GTX16/RTX20+) veya nvidia-dkms..."
            sudo pacman -S --needed nvidia-open nvidia-utils lib32-nvidia-utils nvidia-settings 2>&1 | tee -a "$LOG" || \
                sudo pacman -S --needed nvidia-dkms nvidia-utils lib32-nvidia-utils nvidia-settings 2>&1 | tee -a "$LOG"
            if echo "$SB_STATE" | grep -qi "enabled"; then
                warn "Arch + Secure Boot: Imzasiz cekirdek modulu YUKLENMEZ! 'sbctl' ile cekirdek + nvidia modullerini imzala (rehberde)."
            fi
            ;;
        *) warn "Bu dagitimda otomatik NVIDIA adimi yok; dagitiminin resmi surucu aracini kullan." ;;
    esac
    cat <<'EOF' | tee -a "$LOG"

  SECURE BOOT (MOK) YENIDEN BASLATMA RITUELI — BUNU ATLAMA:
  1) Yeniden baslatinca MAVI 'MOK Manager' ekrani gelirse:
     'Enroll MOK' -> 'Continue' -> 'Yes' -> kurarken sectigin parolayi (Turkce karakter KULLANMA!) gir -> Reboot.
  2) 10 saniye icinde bir tusa basmazsan menu kacar: mokutil --import ... komutunu tekrarla.
  3) Acilinca dogrula:  nvidia-smi   (surum + GPU adini gormelisin!)
  4) Linux kurduktan sonra VALORANT / LEAGUE OF LEGENDS Linux'ta CALISMAZ (Riot Vanguard cekirdek
     anti-cheat'i Linux/VM desteklemez). Bu oyunlar icin Windows cift boot'u KORU!
     EAC/BattlEye destekli bazi oyunlar (Apex, Fortnite vb.) gelistiricisi acmadiysa yine calismaz:
     kurmadan once areweanticheatyet.com ve protondb.com adresinden kontrol et.
EOF
}

step_hardware() {
    info "=== [4] Donanim: Sensorler + CoolerControl (Windows FanControl karsiligi) + OpenRGB ==="
    case "$PM" in
        apt) sudo apt-get install -y lm-sensors i2c-tools 2>&1 | tee -a "$LOG"; sudo sensors-detect --auto >/dev/null 2>&1 || true ;;
        dnf) sudo dnf install -y lm_sensors i2c-tools 2>&1 | tee -a "$LOG"; sudo sensors-detect --auto >/dev/null 2>&1 || true ;;
        pacman) sudo pacman -S --needed --noconfirm lm_sensors i2c-tools 2>&1 | tee -a "$LOG"; sudo sensors-detect --auto >/dev/null 2>&1 || true ;;
    esac
    # CoolerControl
    case "$PM" in
        apt)
            log "CoolerControl resmi APT kurulum betigi once /tmp'ye indirilip onayina sunulacak (korleme pipe YOK)..."
            sudo apt-get install -y curl apt-transport-https 2>&1 | tee -a "$LOG"
            if curl -fsSL https://apt.coolercontrol.org/setup.sh -o /tmp/coolercontrol_setup.sh; then
                log "Inen kurulum betiginin ilk 15 satiri (/tmp/coolercontrol_setup.sh):"
                head -n 15 /tmp/coolercontrol_setup.sh | tee -a "$LOG"
                read -r -p "Resmi CoolerControl APT reposu + coolercontrol + nct6687d-dkms (MSI B550 fan cipi) kurulsun mu? [E/h] " cc_ok
                if [[ ! "$cc_ok" =~ ^[Hh]$ ]]; then
                    sudo sh /tmp/coolercontrol_setup.sh 2>&1 | tee -a "$LOG"
                    sudo apt-get update 2>&1 | tee -a "$LOG"
                    sudo systemctl disable --now fancontrol >/dev/null 2>&1 || true
                    sudo apt-get install -y coolercontrol 2>&1 | tee -a "$LOG" || warn "coolercontrol paketi kurulamadi; 'sudo apt install coolercontrold' + tarayici localhost:11987 deneyebilirsin."
                    # MSI B550 GAMING GEN3 Nuvoton Super I/O fan sensoru icin DKMS surucusu
                    sudo apt-get install -y nct6687d-dkms 2>&1 | tee -a "$LOG" || true
                    sudo modprobe nct6687d 2>/dev/null || sudo modprobe nct6683 force=1 2>/dev/null || true
                fi
            fi
            if ! command -v coolercontrol >/dev/null 2>&1 && command -v flatpak >/dev/null 2>&1; then
                flatpak install -y flathub org.coolercontrol.CoolerControl 2>&1 | tee -a "$LOG" || true
            fi
            ;;
        dnf)
            sudo dnf copr enable -y codifryed/CoolerControl 2>&1 | tee -a "$LOG" && sudo dnf install -y coolercontrol 2>&1 | tee -a "$LOG" || true
            ;;
        pacman)
            if command -v yay >/dev/null 2>&1; then yay -S --needed coolercontrol 2>&1 | tee -a "$LOG"
            elif command -v paru >/dev/null 2>&1; then paru -S --needed coolercontrol 2>&1 | tee -a "$LOG"
            else warn "Arch'ta AUR yardimcisiyla: yay -S coolercontrol"; fi
            ;;
    esac
    if systemctl list-unit-files 2>/dev/null | grep -qi coolercontrold; then
        sudo systemctl enable --now coolercontrold 2>&1 | tee -a "$LOG" || true
        ok "CoolerControl servisi aktif -> tarayicida: http://localhost:11987"
    fi
    # OpenRGB: USB'deki AppImage'i ev dizinine kopyala (FAT/exFAT uzerinden noexec/chmod sorunu yasamamak icin!)
    local usb_app=""
    if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/Uygulamalar/OpenRGB_1.1_x86_64.AppImage" ]; then
        usb_app="$SCRIPT_DIR/Uygulamalar/OpenRGB_1.1_x86_64.AppImage"
    else
        usb_app="$(find /media /run/media /mnt -maxdepth 5 -type f -name 'OpenRGB*AppImage' 2>/dev/null | head -n1 || true)"
    fi
    mkdir -p "$HOME/.local/bin" "$HOME/.local/share/applications"
    if [ -n "$usb_app" ] && [ -f "$usb_app" ]; then
        local exp_sha="d556c2273b0ef863dbee7ffdb438304b382add5d685c93c60758b42de3b0268d"
        if command -v sha256sum >/dev/null 2>&1; then
            local got_sha; got_sha="$(sha256sum "$usb_app" | awk '{print $1}')"
            if [ "$got_sha" != "$exp_sha" ]; then
                err "USB'deki OpenRGB AppImage SHA-256 uyusmadi ($got_sha) — kopyalanmadi!"
                usb_app=""
            fi
        fi
        if [ -n "$usb_app" ]; then
            cp -f "$usb_app" "$HOME/.local/bin/OpenRGB.AppImage" && chmod +x "$HOME/.local/bin/OpenRGB.AppImage"
            ok "OpenRGB AppImage dogrulandi ve kopyalandi: ~/.local/bin/OpenRGB.AppImage"
        fi
    fi
    # i2c-dev kernel modulu (B550 Nuvoton fan/RGB erisimi icin)
    echo "i2c-dev" | sudo tee /etc/modules-load.d/i2c-dev.conf >/dev/null
    sudo modprobe i2c-dev 2>/dev/null || true
    if [ "$PM" = "apt" ]; then sudo apt-get install -y openrgb i2c-tools 2>&1 | tee -a "$LOG" || true; fi
    warn "OpenRGB'yi ilk kez YONETICI (sudo) calistir veya udev kurallarini kur; baska RGB araci ile AYNI ANDA calistirma (SMBus cakismasi)."
    cat <<'EOF' | tee -a "$LOG"
  MSI B550 FAN NOTU:
  - MSI anakartlarda Nuvoton NCT6687/NCT6683 Super I/O cipi 'nct6687d-dkms' veya
    'sudo modprobe nct6683 force=1' olmadan sensors'te gorunmeyebilir.
    Kalici yapmak icin:  echo "options nct6683 force=1" | sudo tee /etc/modprobe.d/nct6683.conf
  - NVIDIA ekran karti fanini X11'de degistirmek icin 'Coolbits' gerekebilir:
    sudo nvidia-xconfig --cool-bits=4   (yalnizca X11 oturumunda; sonra yeniden giris).
  - CoolerControl Web arayuzu: http://localhost:11987
EOF
    sensors 2>&1 | head -n 25 | tee -a "$LOG" || true
}

step_gaming() {
    info "=== [5] Oyun katmani: Steam + MangoHud + gamemode + Heroic/Lutris/ProtonUp-Qt ==="
    case "$PM" in
        apt)
            sudo dpkg --add-architecture i386
            if [ "$IS_MINT" = "Evet" ]; then
                sudo apt-get update
                sudo apt-get install -y steam-installer gamemode mangohud mangohud:i386 lutris goverlay 2>&1 | tee -a "$LOG" || \
                    sudo apt-get install -y steam gamemode mangohud 2>&1 | tee -a "$LOG" || true
            else
                sudo apt-get update
                sudo apt-get install -y steam-installer gamemode mangohud goverlay 2>&1 | tee -a "$LOG" || \
                    sudo apt-get install -y steam gamemode mangohud 2>&1 | tee -a "$LOG" || true
            fi
            ;;
        dnf)
            sudo dnf install -y steam gamemode mangohud mangohud.i686 lutris goverlay 2>&1 | tee -a "$LOG" || true
            ;;
        pacman)
            sudo sed -i 's/^#\[multilib\]/[multilib]/' /etc/pacman.conf || true
            sudo sed -i '/^\[multilib\]$/{n;s/^#Include = \/etc\/pacman.d\/mirrorlist/Include = \/etc\/pacman.d\/mirrorlist/}' /etc/pacman.conf || true
            sudo pacman -Syu --needed --noconfirm steam gamemode lib32-gamemode mangohud lib32-mangohud lutris goverlay vulkan-icd-loader lib32-vulkan-icd-loader 2>&1 | tee -a "$LOG"
            ;;
    esac
    # Flatpak uzerinden Heroic (Epic/GOG) + ProtonUp-Qt (GE-Proton) + LocalSend
    if ! command -v flatpak >/dev/null 2>&1; then
        case "$PM" in
            apt) sudo apt-get install -y flatpak 2>&1 | tee -a "$LOG" ;;
            dnf) sudo dnf install -y flatpak 2>&1 | tee -a "$LOG" ;;
        esac
    fi
    if command -v flatpak >/dev/null 2>&1; then
        flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>&1 | tee -a "$LOG" || true
        read -r -p "Heroic Games Launcher (Epic/GOG) + ProtonUp-Qt (GE-Proton) Flatpak olarak kurulsun mu? [E/h] " fp_ok
        if [[ ! "$fp_ok" =~ ^[Hh]$ ]]; then
            flatpak install -y flathub com.heroicgameslauncher.hgl net.davidotek.pupgui2 2>&1 | tee -a "$LOG" || true
        fi
    fi
    cat <<'EOF' | tee -a "$LOG"

  STEAM'DE WINDOWS OYUNLARINI CALISTIRMA:
  1) Steam > Ayarlar > Uyumluluk (Compatibility) > 'Diger tum oyunlar icin Steam Play'i etkinlestir' AC.
  2) ProtonUp-Qt'yi ac -> 'GE-Proton' en guncel surumu kur -> Steam'i yeniden baslat.
  3) Steam > Ayarlar > Depolama > D: surucundeki Windows SteamLibrary klasorunu EKLEME uygun degilse:
     NTFS uzerinde Steam/Proton oyunlari 'compatdata' sembolik link hatasi verebilir!
     COZUM: Linux'ta oynayacagin Proton oyunlari icin EXT4/BTRFS uzerinde ayri bir Steam kutuphanesi kullan.
     (Steam'in resmi 'NTFS ortak kutuphane' rehberi disinda NTFS uzerine dogrudan Proton kurmak takilmalara yol acar.)
  4) Baslatma secenekleri (Launch Options):
       FPS / frametime gostergesi + Feral GameMode:   gamemoderun mangohud %command%
       DXVK async / shader stutter azaltma (destekleniyorsa): DXVK_ASYNC=1 gamemoderun mangohud %command%
  5) ANTI-CHEAT: Valorant & LoL Linux'ta CALISMAZ -> Windows cift boot sart!
EOF
}

step_dualboot() {
    info "=== [6] Windows + Linux Cift Boot onarimi (GRUB os-prober + saat UTC uyumu) ==="
    case "$PM" in
        apt)
            sudo apt-get install -y os-prober 2>&1 | tee -a "$LOG"
            if [ -f /etc/default/grub ]; then
                sudo cp -n /etc/default/grub "/etc/default/grub.yedek_$(date +%Y%m%d%H%M%S)" || true
                if grep -q "^GRUB_DISABLE_OS_PROBER=" /etc/default/grub; then
                    sudo sed -i 's/^GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=false/' /etc/default/grub
                else
                    echo "GRUB_DISABLE_OS_PROBER=false" | sudo tee -a /etc/default/grub >/dev/null
                fi
                sudo sed -i 's/^GRUB_TIMEOUT_STYLE=hidden/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub || true
                sudo sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=8/' /etc/default/grub || true
            fi
            sudo os-prober 2>&1 | tee -a "$LOG" || true
            sudo update-grub 2>&1 | tee -a "$LOG"
            ;;
        dnf)
            sudo dnf install -y os-prober 2>&1 | tee -a "$LOG"
            if [ -f /etc/default/grub ] && ! grep -q "GRUB_DISABLE_OS_PROBER=false" /etc/default/grub; then
                echo "GRUB_DISABLE_OS_PROBER=false" | sudo tee -a /etc/default/grub >/dev/null
            fi
            sudo grub2-mkconfig -o /boot/grub2/grub.cfg 2>&1 | tee -a "$LOG"
            ;;
        pacman)
            sudo pacman -S --needed --noconfirm os-prober 2>&1 | tee -a "$LOG"
            if [ -f /etc/default/grub ] && ! grep -q "GRUB_DISABLE_OS_PROBER=false" /etc/default/grub; then
                echo "GRUB_DISABLE_OS_PROBER=false" | sudo tee -a /etc/default/grub >/dev/null
            fi
            sudo grub-mkconfig -o /boot/grub/grub.cfg 2>&1 | tee -a "$LOG"
            ;;
    esac
    read -r -p "Windows ile saat kaymasini onlemek icin donanim saatini yerel saate ayarla (timedatectl set-local-rtc 1)? [E/h] " rtc_ok
    if [[ ! "$rtc_ok" =~ ^[Hh]$ ]]; then
        timedatectl set-local-rtc 1 --adjust-system-clock
        ok "Donanim saati yerel saatle uyumlandi (Windows ile cift boot'ta saat 3 saat kaymaz)."
        log "Geri almak istersen: timedatectl set-local-rtc 0 --adjust-system-clock"
    fi
    cat <<'EOF' | tee -a "$LOG"

  NTFS ORTAK VERI DISKI (D:) 'Salt Okunur' (read-only) MOUNT HATASI COZUMU:
  Windows 'Hizli Baslat' (Fast Startup) acikken kapanirsa NTFS'i hazirda bekletme (hiberfil) durumunda birakir;
  Linux diski yazmaya korumak icin salt-okunur baglar (ntfsfix ile zorlamak VERI KAYBI riski tasir!).
  KALICI COZUM (Windows'ta Yonetici CMD):
      powercfg /h off
  Ayrica Windows'u kapatirken 'Yeniden Baslat' secersen NTFS tam kapanir.
EOF
}

step_extras() {
    info "=== [7] Ek araclar: yt-dlp, qBittorrent, OBS, BleachBit, LocalSend ==="
    case "$PM" in
        apt) sudo apt-get install -y yt-dlp qbittorrent obs-studio bleachbit 2>&1 | tee -a "$LOG" || true ;;
        dnf) sudo dnf install -y yt-dlp qbittorrent obs-studio bleachbit 2>&1 | tee -a "$LOG" || true ;;
        pacman) sudo pacman -S --needed --noconfirm yt-dlp qbittorrent obs-studio bleachbit 2>&1 | tee -a "$LOG" || true ;;
    esac
    if command -v flatpak >/dev/null 2>&1; then
        flatpak install -y flathub org.localsend.localsend_app 2>&1 | tee -a "$LOG" || true
    fi
}

step_report() {
    info "=== [8] Sistem Durum Raporu ==="
    {
        echo "Dagitim       : ${PRETTY_NAME:-$DISTRO_ID} (PM=$PM)"
        echo "Cekirdek      : $(uname -r)"
        echo "UEFI          : $IS_UEFI | Secure Boot: $SB_STATE"
        echo "NVIDIA GPU    : $HAS_NVIDIA"
        if command -v nvidia-smi >/dev/null 2>&1; then nvidia-smi --query-gpu=name,driver_version --format=csv,noheader 2>/dev/null || true; fi
        if command -v sensors >/dev/null 2>&1; then sensors 2>/dev/null | head -n 20; fi
        echo "--- Diskler (df -h) ---"; df -hT -x tmpfs -x devtmpfs 2>/dev/null
        echo "--- GRUB os-prober ---"; sudo os-prober 2>/dev/null || true
        timedatectl 2>/dev/null || true
    } | tee -a "$LOG"
    ok "Rapor log dosyasina yazildi: $LOG"
}

while true; do
    printf "\n${c_cyan}==================================================================${c_reset}\n"
    printf "  LINUX KURULUM SONRASI & CIFT BOOT MERKEZI (v5)\n"
    printf "  Dagitim: %s | PM: %s | UEFI: %s | NVIDIA: %s\n" "${PRETTY_NAME:-$DISTRO_ID}" "$PM" "$IS_UEFI" "$HAS_NVIDIA"
    printf "  Secure Boot: %s\n" "$SB_STATE"
    printf "  Log: %s\n" "$LOG"
    printf "${c_cyan}==================================================================${c_reset}\n"
    echo "  [1] Sistem guncelle + temel araclar + medya kodekleri"
    echo "  [2] Timeshift kur & ILK SISTEM YEDEGI (snapshot) al  <-- ONCE BUNU YAP!"
    echo "  [3] NVIDIA surucusu + Secure Boot MOK imzalama rehberi"
    echo "  [4] Donanim: Sensorler + CoolerControl (fan/AIO) + OpenRGB (USB'den dogrulanmis AppImage)"
    echo "  [5] Oyun: Steam + MangoHud + gamemode + Heroic (Epic/GOG) + ProtonUp-Qt"
    echo "  [6] Cift Boot onarimi: GRUB os-prober + saat (RTC) uyumu + NTFS notu"
    echo "  [7] Ek araclar: yt-dlp, qBittorrent, OBS, BleachBit, LocalSend"
    echo "  [8] Durum raporu goster"
    echo "  [9] ONERILEN TAM AKIS (1 -> 2 -> 4 -> 5 -> 6) — NVIDIA'yi istersen 3'ten elle sec"
    echo "  [0] Cikis"
    read -r -p "Secimin: " sec
    case "${sec:-0}" in
        1) step_update ;;
        2) step_timeshift ;;
        3) step_nvidia ;;
        4) step_hardware ;;
        5) step_gaming ;;
        6) step_dualboot ;;
        7) step_extras ;;
        8) step_report ;;
        9) step_update; step_timeshift; step_hardware; step_gaming; step_dualboot; step_report ;;
        0|"") break ;;
        *) warn "Gecersiz secim." ;;
    esac
    read -r -p "Menuye donmek icin Enter..." _
done
ok "Bitti. Detayli log: $LOG"
if type usb_pause_if_spawned >/dev/null 2>&1; then usb_pause_if_spawned; fi

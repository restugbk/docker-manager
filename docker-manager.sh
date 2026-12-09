#!/usr/bin/env bash
#
# ╔══════════════════════════════════════════════════════════════╗
# ║            DOCKER MANAGER - Auto Install & Manage            ║
# ║              Multi-distro | Powered by restugbk              ║
# ╚══════════════════════════════════════════════════════════════╝
#
# Support: Debian, Ubuntu (+derivatif: Mint, Pop!_OS, Kali, Zorin, dll),
#          RHEL, CentOS, Rocky, AlmaLinux, Fedora, openSUSE, Arch, Alpine.
# Distro lain yang gak dikenal -> auto fallback ke get.docker.com
#
# Jalankan:  sudo bash docker-manager.sh
# atau one-liner (ganti URL sesuai repo lu):
#   bash <(curl -fsSL https://raw.githubusercontent.com/restugbk/docker-manager/main/docker-manager.sh)
#

# NOTE: sengaja TIDAK pakai "set -e" global supaya menu gak langsung exit
#       kalau ada 1 command gagal. Error ditangani per-fungsi.

# ─────────────────────────────────────────────────────────────────
if [ -t 1 ]; then
    C_RESET='\033[0m'; C_BOLD='\033[1m'
    C_RED='\033[0;31m'; C_GREEN='\033[0;32m'; C_YELLOW='\033[0;33m'
    C_BLUE='\033[0;34m'; C_CYAN='\033[0;36m'; C_GRAY='\033[0;90m'
    C_MAGENTA='\033[0;35m'; C_BCYAN='\033[1;36m'; C_BBLUE='\033[1;34m'
    C_BGREEN='\033[1;32m'; C_BYELLOW='\033[1;33m'; C_BMAGENTA='\033[1;35m'
else
    C_RESET=''; C_BOLD=''; C_RED=''; C_GREEN=''; C_YELLOW=''
    C_BLUE=''; C_CYAN=''; C_GRAY=''; C_MAGENTA=''; C_BCYAN=''
    C_BBLUE=''; C_BGREEN=''; C_BYELLOW=''; C_BMAGENTA=''
fi

msg()   { echo -e "$1"; }
info()  { echo -e "${C_CYAN}  ›${C_RESET} $1"; }
ok()    { echo -e "${C_GREEN}  ✓${C_RESET} $1"; }
warn()  { echo -e "${C_YELLOW}  ⚠${C_RESET} $1"; }
err()   { echo -e "${C_RED}  ✗${C_RESET} $1"; }
title() { echo -e "\n${C_BOLD}${C_BLUE}▌ $1${C_RESET}\n"; }

OS_ID=""; OS_LIKE=""; OS_NAME=""; OS_CODENAME=""
PKG=""           # apt | dnf | yum | zypper | pacman | apk
REPO_BASE=""     # ubuntu | debian | fedora | centos | rhel (utk repo docker)
INIT=""          # systemd | openrc

detect_os() {
    if [ -r /etc/os-release ]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        OS_ID="${ID,,}"
        OS_LIKE="${ID_LIKE,,}"
        OS_NAME="${PRETTY_NAME:-$NAME}"
        OS_CODENAME="${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}"
    else
        OS_NAME="$(uname -s)"
    fi

    # Package manager
    if   command -v apt-get >/dev/null 2>&1; then PKG="apt"
    elif command -v dnf     >/dev/null 2>&1; then PKG="dnf"
    elif command -v yum     >/dev/null 2>&1; then PKG="yum"
    elif command -v zypper  >/dev/null 2>&1; then PKG="zypper"
    elif command -v pacman  >/dev/null 2>&1; then PKG="pacman"
    elif command -v apk     >/dev/null 2>&1; then PKG="apk"
    else PKG="unknown"
    fi

    # Init system (buat enable/start service)
    if   command -v systemctl >/dev/null 2>&1; then INIT="systemd"
    elif command -v rc-update >/dev/null 2>&1; then INIT="openrc"
    else INIT="unknown"
    fi

    # Base repo Docker (utk apt/dnf/yum)
    case "$OS_ID" in
        ubuntu)                 REPO_BASE="ubuntu" ;;
        debian|raspbian)        REPO_BASE="debian" ;;
        fedora)                 REPO_BASE="fedora" ;;
        centos)                 REPO_BASE="centos" ;;
        rhel)                   REPO_BASE="rhel" ;;
        rocky|almalinux|ol|oracle) REPO_BASE="centos" ;;  # kompatibel biner
        *)
            if   echo "$OS_LIKE" | grep -qw ubuntu; then REPO_BASE="ubuntu"
            elif echo "$OS_LIKE" | grep -qw debian; then REPO_BASE="debian"
            elif echo "$OS_LIKE" | grep -qw fedora; then REPO_BASE="fedora"
            elif echo "$OS_LIKE" | grep -qwE 'rhel|centos'; then REPO_BASE="centos"
            fi
            ;;
    esac
}

# Cari user non-root buat ditambahkan ke group docker
target_user() {
    if [ -n "$SUDO_USER" ] && [ "$SUDO_USER" != "root" ]; then
        echo "$SUDO_USER"
    else
        logname 2>/dev/null || echo "${USER:-root}"
    fi
}

docker_installed() { command -v docker >/dev/null 2>&1; }

require_root() {
    if [ "$(id -u)" -ne 0 ]; then
        err "Script harus dijalankan sebagai root / sudo."
        echo -e "     Pakai: ${C_BOLD}sudo bash $0${C_RESET}"
        exit 1
    fi
}

pause() { echo ""; read -rp "$(echo -e "${C_GRAY}  Tekan ENTER buat balik ke menu...${C_RESET}")" _; }

confirm() {
    local prompt="${1:-Lanjut?}"
    read -rp "$(echo -e "${C_YELLOW}  ? ${prompt} (y/n): ${C_RESET}")" ans
    [[ "$ans" =~ ^[yY]([eE][sS])?$ ]]
}

enable_start_docker() {
    if [ "$INIT" = "systemd" ]; then
        systemctl enable docker >/dev/null 2>&1
        systemctl enable containerd >/dev/null 2>&1
        systemctl start docker 2>/dev/null
    elif [ "$INIT" = "openrc" ]; then
        rc-update add docker default >/dev/null 2>&1
        rc-service docker start >/dev/null 2>&1
    else
        warn "Init system gak dikenal, service docker mungkin perlu diaktifkan manual."
    fi
}

setup_apt_repo() {
    if [ -z "$REPO_BASE" ]; then REPO_BASE="debian"; fi
    info "Update index & install dependencies..."
    apt-get update -y || return 1
    apt-get install -y ca-certificates curl gnupg || return 1

    info "Setup Docker GPG key & repository ($REPO_BASE / ${OS_CODENAME:-auto})..."
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL "https://download.docker.com/linux/${REPO_BASE}/gpg" \
        -o /etc/apt/keyrings/docker.asc || return 1
    chmod a+r /etc/apt/keyrings/docker.asc

    local arch; arch="$(dpkg --print-architecture)"
    local codename="${OS_CODENAME}"
    if [ -z "$codename" ]; then
        codename="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"
    fi
    echo "deb [arch=${arch} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/${REPO_BASE} ${codename} stable" \
        > /etc/apt/sources.list.d/docker.list
    apt-get update -y || return 1
}

install_apt() {
    setup_apt_repo || return 1
    info "Install Docker Engine + Compose plugin..."
    apt-get install -y docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin || return 1
}

setup_yum_repo() {
    local mgr="$1"   # dnf atau yum
    if [ -z "$REPO_BASE" ]; then REPO_BASE="centos"; fi
    if [ "$mgr" = "dnf" ]; then
        dnf -y install dnf-plugins-core curl >/dev/null 2>&1
    else
        yum -y install yum-utils curl >/dev/null 2>&1
    fi
    info "Tambah Docker repository ($REPO_BASE)..."
    curl -fsSL "https://download.docker.com/linux/${REPO_BASE}/docker-ce.repo" \
        -o /etc/yum.repos.d/docker-ce.repo || return 1
}

install_dnf_yum() {
    local mgr="$1"   # dnf atau yum
    setup_yum_repo "$mgr" || return 1
    info "Install Docker Engine + Compose plugin..."
    $mgr -y install docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin || return 1
}

# Tambah user ke group docker (dipakai ulang beberapa aksi)
add_current_user_to_group() {
    local u; u="$(target_user)"
    if [ -n "$u" ] && [ "$u" != "root" ]; then
        getent group docker >/dev/null 2>&1 || groupadd docker 2>/dev/null
        usermod -aG docker "$u" 2>/dev/null && \
            ok "User '$u' ditambahkan ke group docker (logout/login biar aktif)."
    fi
}

install_zypper() {
    info "Install Docker dari repo openSUSE..."
    zypper --non-interactive refresh || return 1
    zypper --non-interactive install docker docker-compose docker-buildx || \
        zypper --non-interactive install docker docker-compose || return 1
}

install_pacman() {
    info "Install Docker dari repo Arch..."
    pacman -Sy --noconfirm docker docker-compose docker-buildx || \
        pacman -Sy --noconfirm docker docker-compose || return 1
}

install_apk() {
    info "Install Docker dari repo Alpine (community)..."
    apk update || return 1
    apk add --no-cache docker docker-cli-compose || \
        apk add --no-cache docker docker-compose || return 1
}

install_official() {
    warn "Distro '$OS_NAME' gak dikenal native. Pakai official script get.docker.com..."
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL https://get.docker.com -o /tmp/get-docker.sh || return 1
    elif command -v wget >/dev/null 2>&1; then
        wget -qO /tmp/get-docker.sh https://get.docker.com || return 1
    else
        err "curl/wget gak ada, gak bisa download official script."
        return 1
    fi
    sh /tmp/get-docker.sh || return 1
    rm -f /tmp/get-docker.sh
}

do_install() {
    title "INSTALL DOCKER"
    if docker_installed; then
        warn "Docker udah keinstall: $(docker --version 2>/dev/null)"
        confirm "Tetap lanjut install ulang / update?" || { pause; return; }
    fi

    info "Terdeteksi: ${C_BOLD}${OS_NAME}${C_RESET} | pkg: ${C_BOLD}${PKG}${C_RESET} | init: ${C_BOLD}${INIT}${C_RESET}"
    echo ""

    local rc=1
    case "$PKG" in
        apt)    install_apt; rc=$? ;;
        dnf)    install_dnf_yum dnf; rc=$? ;;
        yum)    install_dnf_yum yum; rc=$? ;;
        zypper) install_zypper; rc=$? ;;
        pacman) install_pacman; rc=$? ;;
        apk)    install_apk; rc=$? ;;
        *)      install_official; rc=$? ;;
    esac

    # Kalau native gagal, coba official sebagai fallback terakhir
    if [ "$rc" -ne 0 ] && [ "$PKG" != "unknown" ]; then
        echo ""
        warn "Install native gagal. Coba fallback official script..."
        install_official; rc=$?
    fi

    if [ "$rc" -ne 0 ]; then
        err "Instalasi Docker GAGAL. Cek koneksi / pesan error di atas."
        pause; return
    fi

    info "Aktifkan service docker saat startup..."
    enable_start_docker
    add_current_user_to_group

    echo ""
    ok "INSTALASI SELESAI!"
    docker --version 2>/dev/null && docker compose version 2>/dev/null
    pause
}

pick_from_list() {
    # args: nama variabel hasil, lalu daftar versi
    local __out="$1"; shift
    local arr=("$@") i=1 v
    for v in "${arr[@]:0:15}"; do echo -e "   ${C_BOLD}[$i]${C_RESET} $v"; i=$((i+1)); done
    echo ""
    local pick
    read -rp "$(echo -e "  ${C_CYAN}Pilih nomor (atau ketik versi lengkap): ${C_RESET}")" pick
    local result=""
    if [[ "$pick" =~ ^[0-9]+$ ]] && [ "$pick" -ge 1 ] && [ "$pick" -le "${#arr[@]}" ]; then
        result="${arr[$((pick-1))]}"
    else
        result="$pick"
    fi
    printf -v "$__out" '%s' "$result"
}

do_install_version() {
    title "INSTALL DOCKER VERSI TERTENTU"
    info "Terdeteksi: ${C_BOLD}${OS_NAME}${C_RESET} | pkg: ${C_BOLD}${PKG}${C_RESET}"
    echo ""
    local VER=""
    case "$PKG" in
        apt)
            setup_apt_repo || { err "Gagal setup repo."; pause; return; }
            info "Daftar versi docker-ce tersedia (15 teratas):"
            mapfile -t VERS < <(apt-cache madison docker-ce 2>/dev/null | awk '{print $3}')
            [ "${#VERS[@]}" -eq 0 ] && { err "Gak ada versi kebaca."; pause; return; }
            pick_from_list VER "${VERS[@]}"
            [ -z "$VER" ] && { err "Versi kosong."; pause; return; }
            info "Install docker-ce versi $VER ..."
            apt-get install -y \
                docker-ce="$VER" docker-ce-cli="$VER" \
                containerd.io docker-buildx-plugin docker-compose-plugin \
                || { err "Gagal install versi $VER"; pause; return; }
            ;;
        dnf|yum)
            setup_yum_repo "$PKG" || { err "Gagal setup repo."; pause; return; }
            info "Daftar versi docker-ce tersedia (15 teratas):"
            mapfile -t VERS < <($PKG list docker-ce --showduplicates 2>/dev/null | awk '/docker-ce/{print $2}' | sort -rV)
            [ "${#VERS[@]}" -eq 0 ] && { err "Gak ada versi kebaca."; pause; return; }
            pick_from_list VER "${VERS[@]}"
            [ -z "$VER" ] && { err "Versi kosong."; pause; return; }
            info "Install docker-ce-$VER ..."
            $PKG -y install "docker-ce-$VER" "docker-ce-cli-$VER" \
                containerd.io docker-buildx-plugin docker-compose-plugin \
                || { err "Gagal install versi $VER"; pause; return; }
            ;;
        *)
            warn "Pinning versi belum didukung di pkg '$PKG'. Pakai menu [1] Install (latest)."
            pause; return
            ;;
    esac
    enable_start_docker
    add_current_user_to_group
    echo ""
    ok "Install versi selesai: $(docker --version 2>/dev/null)"
    pause
}

do_rootless() {
    title "SETUP DOCKER ROOTLESS MODE"
    if ! docker_installed; then err "Install Docker dulu sebelum setup rootless."; pause; return; fi
    if [ "$INIT" != "systemd" ]; then
        warn "Rootless mode paling mulus di systemd. Init '$INIT' mungkin perlu setup manual."
    fi
    local u; u="$(target_user)"
    read -rp "$(echo -e "  ${C_CYAN}User buat rootless (kosong = '$u'): ${C_RESET}")" inp
    [ -n "$inp" ] && u="$inp"
    if [ "$u" = "root" ] || ! id "$u" >/dev/null 2>&1; then
        err "Butuh user non-root yang valid."; pause; return
    fi

    info "Install prerequisites..."
    case "$PKG" in
        apt)    apt-get install -y uidmap dbus-user-session slirp4netns fuse-overlayfs >/dev/null 2>&1 ;;
        dnf)    dnf -y install shadow-utils iptables fuse-overlayfs slirp4netns >/dev/null 2>&1 ;;
        yum)    yum -y install shadow-utils iptables fuse-overlayfs slirp4netns >/dev/null 2>&1 ;;
        zypper) zypper --non-interactive install shadow slirp4netns fuse-overlayfs >/dev/null 2>&1 ;;
        pacman) pacman -Sy --noconfirm fuse-overlayfs slirp4netns >/dev/null 2>&1 ;;
        apk)    apk add --no-cache docker-rootless-extras fuse-overlayfs >/dev/null 2>&1 ;;
    esac

    # Lingering biar service user jalan tanpa perlu login aktif
    loginctl enable-linger "$u" >/dev/null 2>&1

    local uid; uid="$(id -u "$u")"
    info "Jalanin dockerd-rootless-setuptool.sh sebagai '$u'..."
    sudo -u "$u" \
        XDG_RUNTIME_DIR="/run/user/${uid}" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/${uid}/bus" \
        PATH="/usr/bin:/sbin:/usr/sbin:$PATH" \
        dockerd-rootless-setuptool.sh install
    local rc=$?
    if [ "$rc" -ne 0 ]; then
        err "Setup rootless gagal (rc=$rc). Pastikan systemd user session '$u' aktif."
        warn "Alternatif: login sbg '$u' lalu jalanin sendiri: dockerd-rootless-setuptool.sh install"
        pause; return
    fi
    echo ""
    ok "Rootless mode terpasang buat user '$u'."
    warn "Tambahin baris ini ke ~/.bashrc user '$u':"
    echo -e "       ${C_GRAY}export PATH=/usr/bin:\$PATH${C_RESET}"
    echo -e "       ${C_GRAY}export DOCKER_HOST=unix:///run/user/${uid}/docker.sock${C_RESET}"
    pause
}

arch_tag() {
    case "$(uname -m)" in
        x86_64|amd64)  echo "amd64" ;;
        aarch64|arm64) echo "arm64" ;;
        armv7l|armhf)  echo "arm" ;;
        *)             echo "amd64" ;;
    esac
}

install_lazydocker() {
    info "Install lazydocker..."
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh \
            | DIR=/usr/local/bin bash
    else
        err "curl gak ada."; return 1
    fi
}

install_ctop() {
    info "Install ctop..."
    local a ver url; a="$(arch_tag)"; ver="0.7.7"
    url="https://github.com/bcicen/ctop/releases/download/v${ver}/ctop-${ver}-linux-${a}"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "$url" -o /usr/local/bin/ctop || return 1
    elif command -v wget >/dev/null 2>&1; then
        wget -qO /usr/local/bin/ctop "$url" || return 1
    else
        err "curl/wget gak ada."; return 1
    fi
    chmod +x /usr/local/bin/ctop
}

do_monitoring() {
    title "INSTALL MONITORING TOOLS"
    echo -e "   ${C_BOLD}[1]${C_RESET} lazydocker  ${C_GRAY}(TUI lengkap: logs, stats, exec, restart)${C_RESET}"
    echo -e "   ${C_BOLD}[2]${C_RESET} ctop        ${C_GRAY}(real-time metrics per container)${C_RESET}"
    echo -e "   ${C_BOLD}[3]${C_RESET} Dua-duanya"
    echo -e "   ${C_BOLD}[0]${C_RESET} Batal"
    echo ""
    read -rp "$(echo -e "  ${C_CYAN}Pilih: ${C_RESET}")" m
    case "$m" in
        1) install_lazydocker && ok "lazydocker siap. Jalanin: ${C_BOLD}lazydocker${C_RESET}" ;;
        2) install_ctop && ok "ctop siap. Jalanin: ${C_BOLD}ctop${C_RESET}" ;;
        3) install_lazydocker; install_ctop; ok "Selesai. Jalanin: lazydocker / ctop" ;;
        0) : ;;
        *) err "Pilihan gak valid." ;;
    esac
    pause
}

uninstall_pkgs() {
    case "$PKG" in
        apt)
            apt-get purge -y docker-ce docker-ce-cli containerd.io \
                docker-buildx-plugin docker-compose-plugin docker-ce-rootless-extras 2>/dev/null
            apt-get autoremove -y 2>/dev/null
            rm -f /etc/apt/sources.list.d/docker.list /etc/apt/keyrings/docker.asc
            apt-get update -y 2>/dev/null ;;
        dnf)
            dnf -y remove docker-ce docker-ce-cli containerd.io \
                docker-buildx-plugin docker-compose-plugin 2>/dev/null
            rm -f /etc/yum.repos.d/docker-ce.repo ;;
        yum)
            yum -y remove docker-ce docker-ce-cli containerd.io \
                docker-buildx-plugin docker-compose-plugin 2>/dev/null
            rm -f /etc/yum.repos.d/docker-ce.repo ;;
        zypper) zypper --non-interactive remove docker docker-compose docker-buildx 2>/dev/null ;;
        pacman) pacman -Rns --noconfirm docker docker-compose docker-buildx 2>/dev/null ;;
        apk)    apk del docker docker-cli-compose docker-compose 2>/dev/null ;;
        *)      warn "Package manager gak dikenal, lewati purge paket." ;;
    esac
}

do_uninstall() {
    title "UNINSTALL DOCKER"
    warn "Ini bakal: stop service, hapus paket Docker, dan OPSIONAL hapus SEMUA data."
    confirm "Yakin mau uninstall Docker?" || { info "Dibatalkan."; pause; return; }

    info "Stop service docker..."
    if [ "$INIT" = "systemd" ]; then
        systemctl stop docker 2>/dev/null
        systemctl stop containerd 2>/dev/null
        systemctl disable docker 2>/dev/null
        systemctl disable containerd 2>/dev/null
        systemctl disable docker.socket 2>/dev/null
    elif [ "$INIT" = "openrc" ]; then
        rc-service docker stop 2>/dev/null
        rc-update del docker default 2>/dev/null
    fi

    info "Hapus paket Docker..."
    uninstall_pkgs

    echo ""
    local wipe="no"
    if confirm "Hapus SEMUA data Docker juga? (images, containers, volumes — GAK BISA di-undo)"; then
        wipe="yes"
    fi
    if [ "$wipe" = "yes" ]; then
        info "Hapus data Docker..."
        rm -rf /var/lib/docker /var/lib/containerd /etc/docker \
               /var/run/docker /var/run/docker.sock 2>/dev/null
        ok "Semua data Docker dihapus."
    else
        info "Data di /var/lib/docker TETAP disimpan."
    fi

    # Remove user dari group docker
    local u; u="$(target_user)"
    if [ -n "$u" ] && [ "$u" != "root" ] && groups "$u" 2>/dev/null | grep -qw docker; then
        gpasswd -d "$u" docker >/dev/null 2>&1 && ok "User '$u' dihapus dari group docker."
    fi

    echo ""
    ok "UNINSTALL SELESAI."
    pause
}

do_status() {
    title "STATUS & VERSI DOCKER"
    if ! docker_installed; then
        err "Docker belum keinstall di sistem ini."
        pause; return
    fi
    info "Versi:"
    docker --version 2>/dev/null
    docker compose version 2>/dev/null || docker-compose --version 2>/dev/null
    echo ""
    info "Status service:"
    if [ "$INIT" = "systemd" ]; then
        systemctl is-active docker >/dev/null 2>&1 \
            && ok "docker: RUNNING" || err "docker: STOPPED"
        systemctl status docker --no-pager -l 2>/dev/null | head -n 4
    elif [ "$INIT" = "openrc" ]; then
        rc-service docker status 2>/dev/null
    fi
    echo ""
    info "Resource:"
    docker ps -a --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}' 2>/dev/null | head -n 15
    pause
}

docker_service() {
    local action="$1"   # start|stop|restart
    if ! docker_installed; then err "Docker belum keinstall."; pause; return; fi
    if [ "$INIT" = "systemd" ]; then
        systemctl "$action" docker && ok "docker di-${action}."
    elif [ "$INIT" = "openrc" ]; then
        rc-service docker "$action" && ok "docker di-${action}."
    else
        err "Init system gak dikenal."
    fi
    pause
}

do_add_user() {
    title "TAMBAH USER KE GROUP DOCKER"
    read -rp "$(echo -e "${C_CYAN}  Username (kosongkan utk '$(target_user)'): ${C_RESET}")" u
    [ -z "$u" ] && u="$(target_user)"
    if ! id "$u" >/dev/null 2>&1; then err "User '$u' gak ada."; pause; return; fi
    getent group docker >/dev/null 2>&1 || groupadd docker
    usermod -aG docker "$u" && ok "User '$u' ditambahkan ke group docker."
    warn "Logout & login lagi (atau 'newgrp docker') biar aktif."
    pause
}

do_test() {
    title "TEST DOCKER (hello-world)"
    if ! docker_installed; then err "Docker belum keinstall."; pause; return; fi
    docker run --rm hello-world
    pause
}

print_header() {
    clear 2>/dev/null
    echo ""
    echo -e "${C_BCYAN}   ██████╗  ██████╗  ██████╗██╗  ██╗███████╗██████╗ ${C_RESET}"
    echo -e "${C_BCYAN}   ██╔══██╗██╔═══██╗██╔════╝██║ ██╔╝██╔════╝██╔══██╗${C_RESET}"
    echo -e "${C_BBLUE}   ██║  ██║██║   ██║██║     █████╔╝ █████╗  ██████╔╝${C_RESET}"
    echo -e "${C_BBLUE}   ██║  ██║██║   ██║██║     ██╔═██╗ ██╔══╝  ██╔══██╗${C_RESET}"
    echo -e "${C_BBLUE}   ██████╔╝╚██████╔╝╚██████╗██║  ██╗███████╗██║  ██║${C_RESET}"
    echo -e "${C_BBLUE}   ╚═════╝  ╚═════╝  ╚═════╝╚═╝  ╚═╝╚══════╝╚═╝  ╚═╝${C_RESET}"
    echo -e "${C_BMAGENTA}   ███╗   ███╗ █████╗ ███╗   ██╗ █████╗  ██████╗ ███████╗██████╗ ${C_RESET}"
    echo -e "${C_BMAGENTA}   ████╗ ████║██╔══██╗████╗  ██║██╔══██╗██╔════╝ ██╔════╝██╔══██╗${C_RESET}"
    echo -e "${C_BMAGENTA}   ██╔████╔██║███████║██╔██╗ ██║███████║██║  ███╗█████╗  ██████╔╝${C_RESET}"
    echo -e "${C_MAGENTA}   ██║╚██╔╝██║██╔══██║██║╚██╗██║██╔══██║██║   ██║██╔══╝  ██╔══██╗${C_RESET}"
    echo -e "${C_MAGENTA}   ██║ ╚═╝ ██║██║  ██║██║ ╚████║██║  ██║╚██████╔╝███████╗██║  ██║${C_RESET}"
    echo -e "${C_MAGENTA}   ╚═╝     ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝ ╚═════╝ ╚══════╝╚═╝  ╚═╝${C_RESET}"
    echo ""
    echo -e "   ${C_BOLD}${C_BGREEN}DOCKER AUTO INSTALLER${C_RESET} ${C_GRAY}|${C_RESET} ${C_BYELLOW}POWERED BY${C_RESET} ${C_BOLD}${C_BMAGENTA}RESTUGBK${C_RESET}"
    echo -e "   ${C_YELLOW}Github :${C_RESET} ${C_BBLUE}https://github.com/restugbk${C_RESET}"
    echo -e "   ${C_CYAN}══════════════════════════════════════════════════════════════${C_RESET}"
    echo ""
    local dstat
    if docker_installed; then
        dstat="${C_BGREEN}● Sudah Terinstall${C_RESET} ${C_GRAY}($(docker --version 2>/dev/null | awk '{print $3}' | tr -d ','))${C_RESET}"
    else
        dstat="${C_RED}○ Belum Terinstall${C_RESET}"
    fi
    echo -e "   ${C_YELLOW}OS    ${C_RESET} ${C_GRAY}:${C_RESET} ${C_BOLD}${OS_NAME}${C_RESET}"
    echo -e "   ${C_YELLOW}Pkg   ${C_RESET} ${C_GRAY}:${C_RESET} ${C_BOLD}${PKG}${C_RESET}"
    echo -e "   ${C_YELLOW}Init  ${C_RESET} ${C_GRAY}:${C_RESET} ${C_BOLD}${INIT}${C_RESET}"
    echo -e "   ${C_YELLOW}Docker${C_RESET} ${C_GRAY}:${C_RESET} ${dstat}"
    echo ""
}

print_menu() {
    echo -e "   ${C_CYAN}── SETUP ─────────────────────────────────────────${C_RESET}"
    echo -e "   ${C_BGREEN}[1]${C_RESET}  Install Docker ${C_GRAY}(versi terbaru)${C_RESET}"
    echo -e "   ${C_BGREEN}[2]${C_RESET}  Install Docker ${C_GRAY}(versi tertentu)${C_RESET}"
    echo -e "   ${C_RED}[3]${C_RESET}  Uninstall Docker"
    echo -e "   ${C_CYAN}── SERVICE ───────────────────────────────────────${C_RESET}"
    echo -e "   ${C_BCYAN}[4]${C_RESET}  Cek status & versi"
    echo -e "   ${C_BCYAN}[5]${C_RESET}  Start Docker"
    echo -e "   ${C_BCYAN}[6]${C_RESET}  Stop Docker"
    echo -e "   ${C_BCYAN}[7]${C_RESET}  Restart Docker"
    echo -e "   ${C_CYAN}── EKSTRA ────────────────────────────────────────${C_RESET}"
    echo -e "   ${C_BMAGENTA}[8]${C_RESET}  Tambah user ke group docker"
    echo -e "   ${C_BMAGENTA}[9]${C_RESET}  Setup rootless mode"
    echo -e "   ${C_BMAGENTA}[10]${C_RESET} Install monitoring ${C_GRAY}(lazydocker/ctop)${C_RESET}"
    echo -e "   ${C_BMAGENTA}[11]${C_RESET} Test Docker ${C_GRAY}(hello-world)${C_RESET}"
    echo -e "   ${C_CYAN}──────────────────────────────────────────────────${C_RESET}"
    echo -e "   ${C_BYELLOW}[0]${C_RESET}  Keluar"
    echo ""
}

main() {
    require_root
    detect_os
    while true; do
        print_header
        print_menu
        read -rp "$(echo -e "  ${C_CYAN}Pilih menu [0-11]: ${C_RESET}")" choice
        case "$choice" in
            1)  do_install ;;
            2)  do_install_version ;;
            3)  do_uninstall ;;
            4)  do_status ;;
            5)  docker_service start ;;
            6)  docker_service stop ;;
            7)  docker_service restart ;;
            8)  do_add_user ;;
            9)  do_rootless ;;
            10) do_monitoring ;;
            11) do_test ;;
            0)  echo -e "\n  ${C_GREEN}Sampai jumpa, bro!${C_RESET}\n"; exit 0 ;;
            *)  err "Pilihan gak valid: '$choice'"; sleep 1 ;;
        esac
    done
}

main "$@"

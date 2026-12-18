#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
require_root
log_group "$(basename "$0")"

KDE_REMOVE=(

    # KDE PIM BS
    akonadi-server
    akonadi-server-mysql
    mariadb
    mariadb-connector-c
    mariadb-connector-c-config
    mariadb-common
    mariadb-errmsg

    # Fedora BS
    fedora-bookmarks
    fedora-chromium-config
    fedora-chromium-config-kde

    # Unused browser
    firefox

    # Plasma Bloat
    kcharselect
    khelpcenter
    plasma-discover
    plasma-welcome
    plasma-welcome-fedora
    xwaylandvideobridge
    plasma-systemmonitor
    kwrite
    krfb
    plasma-workspace-wallpapers

    # Fedora Flatpak BS
    fedora-flathub-remote
    fedora-workstation-repositories
    fedora-third-party
)

dnf -y remove "${KDE_REMOVE[@]}"
dnf -y autoremove

DEV_DEPS=(
    # Compilers & build tools
    gcc
    gcc-c++
    automake
    autoconf
    make
    cmake
    lld
    python3
    python3-pip
    # Task runner
    just

    # Debugging
    gdb

    # Editors & IDEs
    codium
    kate
    tmux

    # Version control
    git
    git-lfs
    gh

    # Data & scripting
    jq
    yq
    sqlite

    # Development environments
    distrobox

    # Code quality
    shellcheck
)

SHELL_UTILS=(
    # Shell
    zsh

    # Modern CLI replacements
    bat
    eza
    fd-find
    ripgrep

    # Web Fetch
    curl
    wget2

    # Search & navigation
    fzf
    zoxide

    # System monitoring
    btop
    fastfetch
    lm_sensors
    smem

    # File & text utilities
    dos2unix
    plocate
    symlinks

    # Symlinks
    stow
)

CONTAINERS=(
    # Docker
    docker-ce
    docker-compose-plugin
    docker-buildx-plugin

    # Podman
    podman
    podman-compose
)

SYSTEM_UTILS=(
    # Disk & filesystem
    udisks2-btrfs
    libblockdev-btrfs
    cryfs
    scrub
    device-mapper-multipath-libs

    # Process & resource management
    earlyoom
    cockpit
    cockpit-bootc


    # Scheduling
    cronie
    cronie-anacron
    crontabs

    #AppImages
    fuse
    fuse-encfs

    #Adb
    android-tools
    gvfs
)

DESKTOP_APPS=(
    # Desktop utilities
    zenity
    mediawriter
    keepassxc
    xdg-terminal-exec

    # Flatpak
    flatpak
)

dnf_install \
    "${DEV_DEPS[@]}" \
    "${SHELL_UTILS[@]}" \
    "${CONTAINERS[@]}" \
    "${SYSTEM_UTILS[@]}" \
    "${DESKTOP_APPS[@]}" \
    "${REPOSITORIES[@]}"

dnf -y install --exclude=gedit iverilog verilator gtkwave

# Virtualization (enable when needed)
# dnf -y install @virtualization virt-manager

# Nerd Fonts v3.5.1 archives are vendored under /ctx/fonts so builds do not
# fetch them from GitHub; fonts/SHA-256.txt pins the exact archives.
FONT_DIR="/usr/share/fonts/nerd-fonts"
FONT_SRC="/ctx/fonts"

for archive in FiraCode.tar.xz NerdFontsSymbolsOnly.tar.xz; do
    [ -f "$FONT_SRC/$archive" ] || {
        echo "missing font archive: $FONT_SRC/$archive" >&2
        exit 1
    }
done
(cd "$FONT_SRC" && sha256sum -c SHA-256.txt)

mkdir -p "$FONT_DIR"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

mkdir -p "$TMP_DIR/FiraCode" "$TMP_DIR/Symbols"
tar -xJf "$FONT_SRC/FiraCode.tar.xz" -C "$TMP_DIR/FiraCode"
tar -xJf "$FONT_SRC/NerdFontsSymbolsOnly.tar.xz" -C "$TMP_DIR/Symbols"

find "$TMP_DIR/FiraCode" "$TMP_DIR/Symbols" \
  -type f \( -iname '*.ttf' -o -iname '*.otf' \) \
  -exec install -m 644 {} "$FONT_DIR/" \;

fc-cache -f "$FONT_DIR"

echo "FiraCode Nerd Font and Nerd Fonts Symbols Only installed."

log_group_end

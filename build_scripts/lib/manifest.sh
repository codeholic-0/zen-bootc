#!/usr/bin/bash
# shellcheck disable=SC2034  # Lists are consumed by sourced scripts.
# Shared build/validation manifest (side-effect free).

# Keep or Remove Virtualization support
ENABLE_VIRT=0

# Keep or Remove Helium browser (from imput/helium COPR)
ENABLE_HELIUM=1

# Packages removed from the base image.
PACKAGES_REMOVE=(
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

# Replaced by multimedia setup; absent but not removed.
PACKAGES_ABSENT_EXTRA=(ffmpeg-free)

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
    neovim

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
    ShellCheck
    pre-commit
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

    # AppImages
    fuse
    fuse-encfs

    # Adb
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

EXTRA_PACKAGES=(
    iverilog
    verilator
    gtkwave
)

PACKAGES_INSTALL=(
    "${DEV_DEPS[@]}"
    "${SHELL_UTILS[@]}"
    "${CONTAINERS[@]}"
    "${SYSTEM_UTILS[@]}"
    "${DESKTOP_APPS[@]}"
    "${EXTRA_PACKAGES[@]}"
)

PACKAGES_REQUIRED_EXTRA=(
    bootc
    ffmpeg
    vlc
)

PACKAGES_ABSENT=(
    "${PACKAGES_REMOVE[@]}"
    "${PACKAGES_ABSENT_EXTRA[@]}"
)

# Services managed by 30-services.sh.
SERVICES_ENABLED=(
    NetworkManager.service
    plasmalogin.service
    docker.service
    docker.socket
    podman.socket
    earlyoom.service
    crond.service
    cockpit.socket
    bootc-update-crypto-policies.service
    zctl-check.timer
    zen-clear-vt.service
)
SERVICES_MASKED=(NetworkManager-wait-online.service)

# Build residue removed by cleanup.sh.
CLEANUP_PATHS=(
    /var/lib/dnf
    /var/lib/PackageKit
    /var/lib/iscsi
    /var/lib/rpm-state
    /var/lib/flatpak/repo
    /var/lib/flatpak/.changed
    # Removed after install.
    /etc/yum.repos.d/vscodium.repo
    '/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:pbuchan-rh:cockpit-bootc.repo'
    '/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:imput:helium.repo'
)
CLEANUP_GLOBS=(
    '/var/log/dnf5.log*'
)
CLEANUP_EMPTY_DIRS=(
    /var/cache
    /usr/lib/sysimage/libdnf5
    /tmp
)

# Chunkah xattr hints for unpackaged.sh.
XATTR_FONTCONFIG_CACHE=/usr/lib/fontconfig/cache
XATTR_NERD_FONTS=/usr/share/fonts/nerd-fonts
XATTR_HELIUM_DIR=/usr/lib/opt/helium
XATTR_RPM_OSTREE_TMPFILES=/usr/lib/rpm-ostree/tmpfiles.d
XATTR_ZEN_FILES=(
    /usr/bin/zctl
    /usr/lib/systemd/system/zctl-check.service
    /usr/lib/systemd/system/zctl-check.timer
    /usr/libexec/zen-clear-vt
    /usr/lib/systemd/system/zen-clear-vt.service
    /usr/lib/systemd/system/session-.scope.d/10-clear-vt.conf
    /usr/lib/systemd/system/user@.service.d/10-clear-vt.conf
    /usr/lib/systemd/system/bootc-update-crypto-policies.service
    /usr/lib/systemd/system/systemd-remount-fs.service.d/10-composefs-skip.conf
    /usr/lib/systemd/system/fstrim.service.d/workaround-no-root-trim.conf
    /usr/lib/sysusers.d/zen-bootc.conf
    /usr/lib/bootc/kargs.d/10-plymouth.toml
    /usr/lib/bootc/install/10-zen-bootc.toml
    /usr/share/zen-bootc/branding/zenc.txt
    /usr/share/flatpak/remotes.d/flathub.flatpakrepo
    /usr/share/containers/cosign.pub
    /etc/fastfetch/config.jsonc
    /etc/docker/daemon.json
    /etc/zshenv
    /etc/containers/policy.json
    /etc/containers/registries.d/zen-bootc.yaml
)

if (( ENABLE_VIRT )); then
    XATTR_ZEN_FILES+=(/usr/lib/tmpfiles.d/zen-virtualization.conf)
fi

# Extra repos checked under /etc/yum.repos.d.
REPO_FILES_EXTRA=(
    docker-ce.repo
    google-chrome.repo
    rpmfusion-free-tainted.repo
    rpmfusion-free-updates-testing.repo
    rpmfusion-free-updates.repo
    rpmfusion-free.repo
    rpmfusion-nonfree-nvidia-driver.repo
    rpmfusion-nonfree-steam.repo
    rpmfusion-nonfree-tainted.repo
    rpmfusion-nonfree-updates-testing.repo
    rpmfusion-nonfree-updates.repo
    rpmfusion-nonfree.repo
)

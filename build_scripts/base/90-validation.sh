#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
require_root
log_group "$(basename "$0")"

test "$(readlink /etc/os-release)" = "../usr/lib/os-release"

for pkg in docker-ce podman flatpak distrobox kate vlc zsh jq curl bootc ffmpeg codium just xdg-terminal-exec; do
    rpm -q "$pkg" >/dev/null || { echo "missing package: $pkg" >&2; exit 1; }
done

for pkg in firefox plasma-discover plasma-welcome kwrite krfb akonadi-server xwaylandvideobridge ffmpeg-free; do
    if rpm -q "$pkg" >/dev/null 2>&1; then
        echo "unwanted package present: $pkg" >&2; exit 1
    fi
done

rpm -q --qf '%{VENDOR}\n' ffmpeg | grep -qi 'rpm fusion' \
    || { echo "ffmpeg is not from RPM Fusion" >&2; exit 1; }

# Build-only DNF state must not ship: build-prep.sh tuning is undone by
# cleanup.sh, which runs before this validation stage.
[ ! -e /etc/dnf/dnf.conf.bak ] \
    || { echo "build-only dnf.conf.bak shipped" >&2; exit 1; }
if grep -q '^keepcache=1' /etc/dnf/dnf.conf 2>/dev/null; then
    echo "build-only keepcache=1 shipped in dnf.conf" >&2; exit 1
fi
# `dnf versionlock clear` leaves an empty versionlock.toml, so assert there are
# no pins left rather than asserting the file is absent.
if [ -e /etc/dnf/versionlock.toml ] && grep -q 'zstd' /etc/dnf/versionlock.toml; then
    echo "build-only zstd versionlock shipped" >&2; exit 1
fi

systemctl is-enabled NetworkManager.service >/dev/null
systemctl is-enabled plasmalogin.service >/dev/null
systemctl is-enabled docker.service >/dev/null
systemctl is-enabled docker.socket >/dev/null
systemctl is-enabled podman.socket >/dev/null
systemctl is-enabled earlyoom.service >/dev/null
systemctl is-enabled cockpit.socket >/dev/null
systemctl is-enabled crond.service >/dev/null
systemctl is-enabled bootc-update-ca-trust.service >/dev/null
systemctl is-enabled bootc-update-crypto-policies.service >/dev/null
systemctl is-enabled zctl-check.timer >/dev/null
systemctl is-enabled zen-clear-vt.service >/dev/null

flatpak remote-list --system | grep -q flathub

bootc container lint --no-truncate

log_group_end

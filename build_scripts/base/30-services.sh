#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
require_root
log_group "$(basename "$0")"

flatpak remote-add --if-not-exists --system \
    flathub https://dl.flathub.org/repo/flathub.flatpakrepo

flatpak remote-modify --system --enable flathub

systemctl enable \
    NetworkManager.service \
    plasmalogin.service \
    docker.service \
    docker.socket \
    podman.socket \
    earlyoom.service \
    crond.service \
    cockpit.socket \
    bootc-update-ca-trust.service \
    bootc-update-crypto-policies.service \
    zctl-check.timer \
    zen-clear-vt.service \
    -f

# Virtualization Startup (enable when needed)
# systemctl enable libvirtd virtqemud.socket virtnetworkd.socket virtstoraged.socket -f

systemctl disable NetworkManager-wait-online.service -f
systemctl mask NetworkManager-wait-online.service -f

# Disable & drop the flatpak-fedora adding service
systemctl disable flatpak-add-fedora-repos.service -f
rm -f /usr/lib/systemd/system/flatpak-add-fedora-repos.service

log_group_end

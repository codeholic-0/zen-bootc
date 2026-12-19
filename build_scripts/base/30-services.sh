#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
source /ctx/build_scripts/lib/manifest.sh
require_root
log_group "$(basename "$0")"

for service in "${SERVICES_ENABLED[@]}"; do
    systemctl enable "$service" -f
done

# Virtualization Startup (enable when needed)
# systemctl enable libvirtd virtqemud.socket virtnetworkd.socket virtstoraged.socket -f

for service in "${SERVICES_MASKED[@]}"; do
    systemctl disable "$service" -f
    systemctl mask "$service" -f
done

# Disable & drop the flatpak-fedora adding service
systemctl disable flatpak-add-fedora-repos.service -f
rm -f /usr/lib/systemd/system/flatpak-add-fedora-repos.service

log_group_end

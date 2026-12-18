#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
require_root
log_group "$(basename "$0")"

test "$(readlink /etc/os-release)" = "../usr/lib/os-release"

for pkg in docker-ce podman flatpak distrobox kate vlc zsh jq curl bootc ffmpeg codium just xdg-terminal-exec; do
    rpm -q "$pkg" >/dev/null || { echo "missing package: $pkg" >&2; exit 1; }
done

for pkg in firefox plasma-discover plasma-welcome kwrite krfb akonadi-server xwaylandvideobridge ffmpeg-free \
    fedora-flathub-remote fedora-third-party fedora-workstation-repositories; do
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

flatpak_remotes="$(flatpak remote-list --system --show-disabled --columns=name)"
grep -qx 'flathub' <<<"$flatpak_remotes" \
    || { echo "flathub flatpak remote missing" >&2; exit 1; }
if grep -qxE 'fedora(-testing)?' <<<"$flatpak_remotes"; then
    echo "Fedora flatpak remote present" >&2
    exit 1
fi

# The Fedora remote creation unit and its enablement must not ship.
[ ! -e /usr/lib/systemd/system/flatpak-add-fedora-repos.service ] \
    || { echo "flatpak-add-fedora-repos.service shipped" >&2; exit 1; }
[ ! -e /etc/systemd/system/multi-user.target.wants/flatpak-add-fedora-repos.service ] \
    || { echo "flatpak-add-fedora-repos.service still enabled" >&2; exit 1; }
if systemctl is-enabled flatpak-add-fedora-repos.service >/dev/null 2>&1; then
    echo "flatpak-add-fedora-repos.service is enabled" >&2
    exit 1
fi

# chunkah layer hints from shared/unpackaged.sh. If these go missing, delta
# updates silently regress to re-downloading unrelated files.
require_command getfattr
xattr_has() {
    local path=$1 name=$2 want=$3 got
    got=$(getfattr --absolute-names -n "$name" --only-values "$path" 2>/dev/null || true)
    [ "$got" = "$want" ] || {
        echo "missing xattr ${name}=${want} on ${path}" >&2
        exit 1
    }
}
xattr_has /usr/lib/fontconfig/cache user.component fontconfig-cache
xattr_has /usr/lib/fontconfig/cache user.update-interval daily
xattr_has /usr/share/fonts/nerd-fonts user.component zen-fonts
xattr_has /usr/share/fonts/nerd-fonts user.update-interval yearly
xattr_has /usr/bin/zctl user.component zen-bootc
xattr_has /usr/bin/zctl user.update-interval yearly

bootc container lint --fatal-warnings --no-truncate

log_group_end

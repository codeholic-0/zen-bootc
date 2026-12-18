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

# The Flathub remote is declared statically and materialized on first use.
# Do not invoke the flatpak CLI here: it would write /var/lib/flatpak/repo
# and break bootc lint's var-tmpfiles check.
flathub_repo=/usr/share/flatpak/remotes.d/flathub.flatpakrepo
[ -f "$flathub_repo" ] \
    || { echo "missing $flathub_repo" >&2; exit 1; }
grep -qxF '[Flatpak Repo]' "$flathub_repo" \
    || { echo "invalid Flatpak Repo section in $flathub_repo" >&2; exit 1; }
grep -qxF 'Title=Flathub' "$flathub_repo" \
    || { echo "missing Flathub title in $flathub_repo" >&2; exit 1; }
grep -qxF 'Url=https://dl.flathub.org/repo/' "$flathub_repo" \
    || { echo "unexpected Flathub url in $flathub_repo" >&2; exit 1; }
grep -q '^GPGKey=' "$flathub_repo" \
    || { echo "missing Flathub GPG key in $flathub_repo" >&2; exit 1; }
if compgen -G '/usr/share/flatpak/remotes.d/fedora*.flatpakrepo' >/dev/null ||
    compgen -G '/etc/flatpak/remotes.d/fedora*.flatpakrepo' >/dev/null; then
    echo "Fedora flatpak remote present" >&2
    exit 1
fi
[ ! -e /var/lib/flatpak/repo ] \
    || { echo "flatpak repo state shipped in /var" >&2; exit 1; }
[ ! -e /var/lib/flatpak/.changed ] \
    || { echo "flatpak .changed marker shipped in /var" >&2; exit 1; }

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

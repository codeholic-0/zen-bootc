#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
source /ctx/build_scripts/lib/manifest.sh
require_root
log_group "$(basename "$0")"

fail() {
    echo "validation: $*" >&2
    exit 1
}

test "$(readlink /etc/os-release)" = "../usr/lib/os-release" \
    || fail "/etc/os-release is not a symlink to ../usr/lib/os-release"

# Packages
for pkg in "${PACKAGES_INSTALL[@]}" "${PACKAGES_REQUIRED_EXTRA[@]}"; do
    rpm -q "$pkg" >/dev/null || fail "missing package: $pkg"
done

for pkg in "${PACKAGES_ABSENT[@]}"; do
    if rpm -q "$pkg" >/dev/null 2>&1; then
        fail "unwanted package present: $pkg"
    fi
done

rpm -q --qf '%{VENDOR}\n' ffmpeg | grep -qi 'rpm fusion' \
    || fail "ffmpeg is not from RPM Fusion"

# Build-only DNF state
# Ensure build-prep.sh tuning did not ship.
[ ! -e /etc/dnf/dnf.conf.bak ] \
    || fail "build-only dnf.conf.bak shipped"
if grep -Eq '^[[:space:]]*keepcache[[:space:]]*=[[:space:]]*1([[:space:]]|$)' /etc/dnf/dnf.conf 2>/dev/null; then
    fail "build-only keepcache=1 shipped in dnf.conf"
fi
# versionlock.toml may remain with its required version header; assert no entries.
if [ -e /etc/dnf/versionlock.toml ] &&
    sed 's/#.*//' /etc/dnf/versionlock.toml | grep -Eq '^[[:space:]]*\[\[packages\]\]'; then
    fail "build-only version lock shipped in versionlock.toml"
fi

# Cleanup residue
for path in "${CLEANUP_PATHS[@]}"; do
    if [ -e "$path" ] || [ -L "$path" ]; then
        fail "cleanup residue shipped: $path"
    fi
done
for pattern in "${CLEANUP_GLOBS[@]}"; do
    while IFS= read -r path; do
        [ -n "$path" ] || continue
        fail "cleanup residue shipped: $path"
    done < <(compgen -G "$pattern" || true)
done
for dir in "${CLEANUP_EMPTY_DIRS[@]}"; do
    if [ -d "$dir" ] && [ -n "$(find "$dir" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
        fail "cleanup directory is not empty: $dir"
    fi
done

# Repositories
# Extra repos under /etc/yum.repos.d; do not invoke dnf.
for repo in "${REPO_FILES_EXTRA[@]}"; do
    [ -f "/etc/yum.repos.d/$repo" ] \
        || fail "missing repo file: /etc/yum.repos.d/$repo"
done

[ ! -e /etc/yum.repos.d/vscodium.repo ] \
    || fail "removed repo file still present: /etc/yum.repos.d/vscodium.repo"
[ ! -e '/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:pbuchan-rh:cockpit-bootc.repo' ] \
    || fail "removed repo file still present: cockpit-bootc.repo"

# Container signature policy
cmp -s /etc/containers/policy.json /ctx/repo/policy.json \
    || fail "/etc/containers/policy.json differs from repo policy.json"
cmp -s /usr/share/containers/cosign.pub /ctx/repo/cosign.pub \
    || fail "cosign.pub differs from repo cosign.pub"
cmp -s /etc/containers/registries.d/zen-bootc.yaml \
    /ctx/repo/registries.d/zen-bootc.yaml \
    || fail "zen-bootc.yaml differs from repo copy"

# Services
for svc in "${SERVICES_ENABLED[@]}"; do
    systemctl is-enabled "$svc" >/dev/null 2>&1 \
        || fail "service is not enabled: $svc"
done

for svc in "${SERVICES_MASKED[@]}"; do
    state="$(systemctl is-enabled "$svc" 2>/dev/null || true)"
    [ "$state" = "masked" ] \
        || fail "service is not masked: $svc (state: ${state:-unknown})"
done

# Flatpak
# Do not invoke flatpak: it writes /var/lib/flatpak/repo.
flathub_repo=/usr/share/flatpak/remotes.d/flathub.flatpakrepo
[ -f "$flathub_repo" ] \
    || fail "missing $flathub_repo"
cmp -s "$flathub_repo" /ctx/files/usr/share/flatpak/remotes.d/flathub.flatpakrepo \
    || fail "Flathub repo file differs from vendored copy"
if compgen -G '/usr/share/flatpak/remotes.d/fedora*.flatpakrepo' >/dev/null ||
    compgen -G '/etc/flatpak/remotes.d/fedora*.flatpakrepo' >/dev/null; then
    fail "Fedora flatpak remote present"
fi
[ ! -e /var/lib/flatpak/repo ] \
    || fail "flatpak repo state shipped in /var"
[ ! -e /var/lib/flatpak/.changed ] \
    || fail "flatpak .changed marker shipped in /var"

# The Fedora remote creation unit and its enablement must not ship.
[ ! -e /usr/lib/systemd/system/flatpak-add-fedora-repos.service ] \
    || fail "flatpak-add-fedora-repos.service shipped"
[ ! -e /etc/systemd/system/multi-user.target.wants/flatpak-add-fedora-repos.service ] \
    || fail "flatpak-add-fedora-repos.service still enabled"
if systemctl is-enabled flatpak-add-fedora-repos.service >/dev/null 2>&1; then
    fail "flatpak-add-fedora-repos.service is enabled"
fi

# Chunkah layer hints
# Chunkah hints from unpackaged.sh; missing hints regress deltas.
require_command getfattr
xattr_has() {
    local path=$1 name=$2 want=$3 got
    got=$(getfattr --absolute-names -n "$name" --only-values "$path" 2>/dev/null || true)
    [ "$got" = "$want" ] || fail "missing xattr ${name}=${want} on ${path}"
}

xattr_has "$XATTR_FONTCONFIG_CACHE" user.component fontconfig-cache
xattr_has "$XATTR_FONTCONFIG_CACHE" user.update-interval daily
xattr_has "$XATTR_NERD_FONTS" user.component zen-fonts
xattr_has "$XATTR_NERD_FONTS" user.update-interval yearly
for path in "${XATTR_ZEN_FILES[@]}"; do
    xattr_has "$path" user.component zen-bootc
    xattr_has "$path" user.update-interval yearly
done
if [ -e "$XATTR_RPM_OSTREE_TMPFILES" ]; then
    xattr_has "$XATTR_RPM_OSTREE_TMPFILES" user.component rpm-ostree-tmpfiles.d
    xattr_has "$XATTR_RPM_OSTREE_TMPFILES" user.update-interval quarterly
fi

bootc container lint --fatal-warnings --no-truncate

log_group_end

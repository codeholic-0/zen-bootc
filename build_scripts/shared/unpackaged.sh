#!/usr/bin/bash
# Chunkah layer hints for files whose update cadence RPM ownership cannot
# express. Without the hints chunkah defaults everything to weekly and packs
# fast-churning caches together with stable content, so one small change
# re-downloads unrelated files.
# See: https://github.com/coreos/chunkah#customizing-the-layers

set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
require_root
log_group "$(basename "$0")"

require_command setfattr

set_hint() {
    local component=$1 interval=$2
    shift 2
    for path in "$@"; do
        if [ ! -e "$path" ]; then
            echo "unpackaged: skipping missing path: $path" >&2
            continue
        fi
        setfattr -n user.component -v "$component" "$path"
        setfattr -n user.update-interval -v "$interval" "$path"
    done
}

# fc-cache writes here at build time and fontconfig refreshes it whenever
# fonts change; keep the cache out of the stable layers.
FONTCONFIG_CACHE=/usr/lib/fontconfig/cache
[ -d "$FONTCONFIG_CACHE" ] || {
    echo "unpackaged: missing fontconfig cache: $FONTCONFIG_CACHE" >&2
    exit 1
}
set_hint fontconfig-cache daily "$FONTCONFIG_CACHE"

# Pinned Nerd Fonts only change when we bump the download version.
NERD_FONTS=/usr/share/fonts/nerd-fonts
[ -d "$NERD_FONTS" ] || {
    echo "unpackaged: missing nerd fonts: $NERD_FONTS" >&2
    exit 1
}
set_hint zen-fonts yearly "$NERD_FONTS"

# Our own branding/config/units change only when this repo changes them.
ZEN_FILES=(
    /usr/bin/zctl
    /usr/lib/systemd/system/zctl-check.service
    /usr/lib/systemd/system/zctl-check.timer
    /usr/libexec/zen-clear-vt
    /usr/lib/systemd/system/zen-clear-vt.service
    /usr/lib/systemd/system/session-.scope.d/10-clear-vt.conf
    /usr/lib/systemd/system/user@.service.d/10-clear-vt.conf
    /usr/lib/systemd/system/bootc-update-ca-trust.service
    /usr/lib/systemd/system/bootc-update-crypto-policies.service
    /usr/lib/systemd/system/systemd-remount-fs.service.d/10-composefs-skip.conf
    /usr/lib/systemd/system/fstrim.service.d/workaround-no-root-trim.conf
    /usr/lib/sysusers.d/zen-bootc.conf
    /usr/lib/bootc/kargs.d/10-plymouth.toml
    /usr/share/zen-bootc/branding/zenc.txt
    /usr/share/flatpak/remotes.d/flathub.flatpakrepo
    /usr/share/containers/cosign.pub
    /etc/fastfetch/config.jsonc
    /etc/docker/daemon.json
    /etc/zshenv
    /etc/yum.repos.d/vscodium.repo
    /etc/containers/policy.json
    /etc/containers/registries.d/zen-bootc.yaml
)
set_hint zen-bootc yearly "${ZEN_FILES[@]}"

# rpm-ostree creates tmpfiles from packages owning files in /var or /run;
# regenerate quarterly if the base ships that directory.
RPM_OSTREE_TMPFILES=/usr/lib/rpm-ostree/tmpfiles.d
if [ -d "$RPM_OSTREE_TMPFILES" ]; then
    set_hint rpm-ostree-tmpfiles.d quarterly "$RPM_OSTREE_TMPFILES"
fi

log_group_end

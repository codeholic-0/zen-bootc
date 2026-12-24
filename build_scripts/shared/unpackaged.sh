#!/usr/bin/bash
# Chunkah layer hints for files whose update cadence RPM ownership cannot
# express. Without the hints chunkah defaults everything to weekly and packs
# fast-churning caches together with stable content, so one small change
# re-downloads unrelated files.
# See: https://github.com/coreos/chunkah#customizing-the-layers

set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
source /ctx/build_scripts/lib/manifest.sh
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
[ -d "$XATTR_FONTCONFIG_CACHE" ] || {
    echo "unpackaged: missing fontconfig cache: $XATTR_FONTCONFIG_CACHE" >&2
    exit 1
}
set_hint fontconfig-cache daily "$XATTR_FONTCONFIG_CACHE"

# Pinned Nerd Fonts only change when we bump the download version.
[ -d "$XATTR_NERD_FONTS" ] || {
    echo "unpackaged: missing nerd fonts: $XATTR_NERD_FONTS" >&2
    exit 1
}
set_hint zen-fonts yearly "$XATTR_NERD_FONTS"

# Relocated helium-bin payload lives outside RPM ownership; keep it in its own layer.
if (( ENABLE_HELIUM )); then
    [ -d "$XATTR_HELIUM_DIR" ] || {
        echo "unpackaged: missing helium dir: $XATTR_HELIUM_DIR" >&2
        exit 1
    }
    set_hint helium weekly "$XATTR_HELIUM_DIR"
fi

# Our own branding/config/units change only when this repo changes them.
set_hint zen-bootc yearly "${XATTR_ZEN_FILES[@]}"

# rpm-ostree creates tmpfiles from packages owning files in /var or /run;
# regenerate quarterly if the base ships that directory.
if [ -d "$XATTR_RPM_OSTREE_TMPFILES" ]; then
    set_hint rpm-ostree-tmpfiles.d quarterly "$XATTR_RPM_OSTREE_TMPFILES"
fi

log_group_end

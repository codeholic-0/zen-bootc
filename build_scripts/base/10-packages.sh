#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
source /ctx/build_scripts/lib/manifest.sh
require_root
log_group "$(basename "$0")"

dnf -y remove "${PACKAGES_REMOVE[@]}"
dnf -y autoremove

dnf_install "${PACKAGES_INSTALL[@]}"

dnf -y install --exclude=gedit "${EXTRA_PACKAGES[@]}"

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

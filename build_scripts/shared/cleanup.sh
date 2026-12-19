#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
source /ctx/build_scripts/lib/manifest.sh
require_root
log_group "$(basename "$0")"

# Undo build-only DNF tuning from build-prep.sh.
if [ -f /etc/dnf/dnf.conf.bak ]; then
    mv /etc/dnf/dnf.conf.bak /etc/dnf/dnf.conf
fi

# Drop build-only version locks so they are not baked into the image.
dnf versionlock clear

# Remove build residue listed in manifest.sh.
for path in "${CLEANUP_PATHS[@]}"; do
    rm -rf -- "$path"
done
for pattern in "${CLEANUP_GLOBS[@]}"; do
    while IFS= read -r path; do
        [ -n "$path" ] || continue
        rm -rf -- "$path"
    done < <(compgen -G "$pattern" || true)
done
for dir in "${CLEANUP_EMPTY_DIRS[@]}"; do
    [ -d "$dir" ] || continue
    find "$dir" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +
done

# Podman/Buildah supplies runtime-only paths under /run. Never touch
# /run/systemd* (buildah DNS bind mounts) or /run/secrets (secret mounts).
find /run -mindepth 1 \
    ! -path '/run/systemd*' \
    ! -path '/run/secrets' \
    ! -path '/run/secrets/*' \
    ! -name '.containerenv' \
    -delete

# Normalize mtimes so chunkah sees the same bytes for unchanged files on every
# build. Files created at build time otherwise get a fresh mtime, which forces
# their layers to be re-downloaded even when their content did not change.
# -h stamps the symlink itself instead of following it; epoch+1 avoids
# zero-timestamp edge cases. (Aurora unpackaged.sh; chunkah issue #160.)
for dir in /usr /etc /opt; do
    [ -d "$dir" ] || continue
    find "$dir" -newermt '1970-01-01T00:00:00Z' \
        -exec touch -h -a -m -d '1970-01-01T00:00:01Z' {} +
done

# /tmp must stay empty for bootc lint.
mkdir -p /tmp /var/tmp /var/cache

log_group_end

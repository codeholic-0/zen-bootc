#!/usr/bin/env bash
# Image smoke checks for zen-bootc.
#
# Runs INSIDE the built image; the script itself is fed on stdin so it is not
# baked into the image (the image stays a normal bootc image):
#
#   podman run --rm -i "$IMAGE:latest" /bin/bash -s < .github/scripts/smoke.sh
#
# Failures are labelled (ok / FAIL) and the failing command is traced, so the
# Actions log says which invariant broke instead of just "exit code 1".

set -Eeuo pipefail

# shellcheck disable=SC2154  # rc is assigned inside the trap
trap 'rc=$?; printf "smoke: FAILED (line %s, rc %s): %s\n" "$LINENO" "$rc" "$BASH_COMMAND" >&2' ERR

check() {
    local desc=$1; shift
    local out
    if out=$("$@" 2>&1); then
        printf '  ok: %s\n' "$desc"
    else
        printf '  FAIL: %s\n' "$desc" >&2
        [ -n "$out" ] && printf '%s\n' "$out" >&2
        exit 1
    fi
}

VER=${FEDORA_VER:?FEDORA_VER not set in image}

# Build-time package, cleanup, service, Flathub, and xattr invariants are
# asserted by build_scripts/base/90-validation.sh; this covers runtime behavior
# and state that only the final chunked image can prove.

check "os-release ID fedora"          grep -q '^ID=fedora$' /etc/os-release
check "os-release VERSION_ID ${VER}"  grep -q "^VERSION_ID=${VER}$" /etc/os-release

# zctl CLI behavior
check "zctl syntax"                   bash -n /usr/bin/zctl
check "zctl executable"               test -x /usr/bin/zctl
check "zctl help"                     zctl help
check "zctl help rollback"            zctl help rollback
check "zctl rollback --help"          zctl rollback --help

# Runtime configuration
check "fastfetch renders"             fastfetch --pipe false
check "codium product.json valid"     jq -e . /usr/share/codium/resources/app/product.json
check "codium gallery overridden"     jq -e '.extensionsGallery.serviceUrl == "https://marketplace.visualstudio.com/_apis/public/gallery"' /usr/share/codium/resources/app/product.json
check "docker group"                  grep -q '^g docker' /usr/lib/sysusers.d/zen-bootc.conf
check "display-manager alias"         test -e /etc/systemd/system/display-manager.service
check "clear-vt helper"               test -x /usr/libexec/zen-clear-vt

echo "smoke: all checks passed"

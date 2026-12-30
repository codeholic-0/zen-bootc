ARG FEDORA_VER=45

FROM scratch AS build_ctx
COPY build_scripts /build_scripts
# Vendored font archives + checksums, used by 10-packages.sh; never shipped.
COPY fonts /fonts

# Optional virtualization config, installed by 10-packages.sh only when ENABLE_VIRT=1.
COPY files/usr/lib/tmpfiles.d/zen-virtualization.conf /files/zen-virtualization.conf
COPY files/usr/lib/NetworkManager/conf.d/99-unmanaged-libvirt.conf /files/99-unmanaged-libvirt.conf

FROM quay.io/fedora-ostree-desktops/kinoite:${FEDORA_VER}

ARG FEDORA_VER
ENV FEDORA_VER="${FEDORA_VER}"

# System-wide metadata
# OCI labels self-document the image on GHCR/tooling.
LABEL org.opencontainers.image.title="zen-bootc" \
      org.opencontainers.image.description="Personal Immutable OS based on fedora kinoite" \
      org.opencontainers.image.vendor="codeholic-0" \
      org.opencontainers.image.licenses="GPL-3.0-or-later" \
      org.opencontainers.image.source="https://github.com/codeholic-0/zen-bootc" \
      org.opencontainers.image.url="https://github.com/codeholic-0/zen-bootc"


# VSCodium Repo
COPY files/etc/yum.repos.d/vscodium.repo /etc/yum.repos.d/vscodium.repo

# Flathub as a declarative system remote; materialized into /var on first use
# so the image does not ship flatpak repo state (bootc lint var-tmpfiles).
COPY files/usr/share/flatpak/remotes.d/flathub.flatpakrepo /usr/share/flatpak/remotes.d/flathub.flatpakrepo

# Early-boot /etc regeneration unit (enabled by 30-services.sh)
COPY files/usr/lib/systemd/system/bootc-update-crypto-policies.service /usr/lib/systemd/system/bootc-update-crypto-policies.service

# zctl: upgrade check/status/apply CLI + daily check timer
COPY --chmod=0755 files/usr/bin/zctl /usr/bin/zctl
COPY --chmod=0644 files/usr/lib/systemd/system/zctl-check.service /usr/lib/systemd/system/zctl-check.service
COPY --chmod=0644 files/usr/lib/systemd/system/zctl-check.timer /usr/lib/systemd/system/zctl-check.timer

# Plymouth boot splash
# kargs side lives in files/usr/lib/bootc/kargs.d/10-plymouth.toml
# (rhgb quiet, systemd.gpt_auto=0).
COPY files/usr/lib/bootc/kargs.d/10-plymouth.toml /usr/lib/bootc/kargs.d/10-plymouth.toml

# Enforce Sig Verification policy during install
COPY files/usr/lib/bootc/install/10-zen-bootc.toml /usr/lib/bootc/install/10-zen-bootc.toml
# Custom Fetch Logo
COPY files/etc/fastfetch/config.jsonc /etc/fastfetch/config.jsonc
COPY files/usr/share/zen-bootc/branding/zenc.txt /usr/share/zen-bootc/branding/zenc.txt

# Docker daemon config
COPY files/etc/docker/daemon.json /etc/docker/daemon.json

# Global zshenv setup for config dirs
COPY files/etc/zshenv /etc/zshenv
# Client-side signature verification
# /etc/containers/ is the bootc-supported location (/usr/etc fails lint).
# signedIdentity=matchRepository is required for cosign (signs the repo, not
# the tag). registries.d enables .sig attachment downloads for ghcr.io.
RUN mkdir -p /etc/containers/registries.d /usr/share/containers
COPY policy.json /etc/containers/policy.json
COPY cosign.pub /usr/share/containers/cosign.pub
COPY registries.d/zen-bootc.yaml /etc/containers/registries.d/zen-bootc.yaml

# Composefs: systemd-remount-fs skip drop-in
COPY files/usr/lib/systemd/system/systemd-remount-fs.service.d/10-composefs-skip.conf \
     /usr/lib/systemd/system/systemd-remount-fs.service.d/10-composefs-skip.conf

# fstrim: trim /sysroot (the physical root device); composefs / has no trim.
COPY files/usr/lib/systemd/system/fstrim.service.d/workaround-no-root-trim.conf \
     /usr/lib/systemd/system/fstrim.service.d/workaround-no-root-trim.conf

# Clear tty1-tty6 at logout/shutdown so VT handover input is not left in the
# scrollback (password-in-VT leak).
COPY --chmod=0755 files/usr/libexec/zen-clear-vt /usr/libexec/zen-clear-vt
COPY --chmod=0644 files/usr/lib/systemd/system/zen-clear-vt.service \
     /usr/lib/systemd/system/zen-clear-vt.service
COPY --chmod=0644 files/usr/lib/systemd/system/session-.scope.d/10-clear-vt.conf \
     /usr/lib/systemd/system/session-.scope.d/10-clear-vt.conf
COPY --chmod=0644 files/usr/lib/systemd/system/user@.service.d/10-clear-vt.conf \
     /usr/lib/systemd/system/user@.service.d/10-clear-vt.conf

# sysusers: declare docker group (docker-ce creates it via scriptlet)
COPY files/usr/lib/sysusers.d/zen-bootc.conf /usr/lib/sysusers.d/zen-bootc.conf


# Install (network)
# /var/log and /boot are tmpfs so install/scriptlet residue never lands in
# the image layer; whatever the base ships there remains untouched.
RUN --mount=type=bind,from=build_ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache/libdnf5,sharing=locked \
    --mount=type=tmpfs,dst=/var/log \
    --mount=type=tmpfs,dst=/boot \
    /ctx/build_scripts/shared/build-prep.sh && \
    /ctx/build_scripts/base/00-repos.sh && \
    /ctx/build_scripts/base/10-packages.sh && \
    /ctx/build_scripts/base/20-multimedia.sh

# Configure & Clean Up (offline)
RUN --network=none --mount=type=bind,from=build_ctx,source=/,target=/ctx \
    /ctx/build_scripts/base/11-vscodium-gallery.sh && \
    /ctx/build_scripts/base/30-services.sh && \
    /ctx/build_scripts/shared/cleanup.sh && \
    /ctx/build_scripts/shared/unpackaged.sh

# Validate
RUN --network=none --mount=type=bind,from=build_ctx,source=/,target=/ctx \
    /ctx/build_scripts/base/90-validation.sh

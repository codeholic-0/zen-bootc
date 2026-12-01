# Installer ISO

Manual `iso-publish.yaml` dispatch builds a network-installer ISO for
`:latest` and uploads it to SourceForge. Config:
[`disk_config/iso-kde.toml`](../disk_config/iso-kde.toml).

## Build

```bash
gh workflow run iso-publish.yaml --ref main
```

No inputs or variants. The workflow cosign-verifies `:latest` first; the run
summary has the SourceForge URL. Outputs: `zen-bootc-<date>-<sha7>.iso` and
`.sha256` (verify with `sha256sum -c`). Secrets: `SF_SSH_PRIVATE_KEY`,
`SF_USERNAME`. Runner is pinned to `ubuntu-24.04`; BIB is pinned by digest;
upload uses rsync/sftp.

## Local build

Use the pinned BIB digest; `bootc-image-builder:latest` is not interchangeable
(it derives repos from `ID=zenc` and fails).

```bash
sudo podman pull ghcr.io/codeholic-0/zen-bootc:latest
mkdir -p output
sudo podman run --rm -it --privileged \
  -v "$PWD/output:/output" \
  -v /var/lib/containers/storage:/var/lib/containers/storage \
  -v "$PWD/disk_config/iso-kde.toml:/config.toml:ro" \
  quay.io/centos-bootc/bootc-image-builder@sha256:dab86ee6b46dcade411b37f4e70b07d93b6a06da0dbfec6fe89247a220e0d9f8 \
  --rootfs ext4 --type anaconda-iso \
  ghcr.io/codeholic-0/zen-bootc:latest
```

Output: `output/bootiso/install.iso`. BIB does not pull, so the tag must be in
local storage. The kickstart pins the installed system to `:latest` (network
required).

## Install

Interactive Anaconda; `%post` switches to `:latest`. Optional user tools:
`zctl zdev`.

## Dual-boot GRUB

[`user.cfg.example`](user.cfg.example) is an unused sample fragment. Fill in
UUIDs/theme and adapt before editing `/etc/grub.d/40_custom`.

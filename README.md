# zen-bootc

Personal-use atomic OS: one image, one rolling tag (`:latest`), dated rollback
anchors. The old multi-variant setup is frozen on
[`backup`](https://github.com/codeholic-0/zen-bootc/tree/backup).

Image: `ghcr.io/codeholic-0/zen-bootc`

## Install / update

```bash
bootc switch --mutate-in-place --transport registry ghcr.io/codeholic-0/zen-bootc:latest
bootc upgrade
bootc rollback
cosign verify --key cosign.pub ghcr.io/codeholic-0/zen-bootc:latest
```

ISO: Actions → "Publish ISO" (no inputs), or
`gh workflow run iso-publish.yaml --ref main`. See [`docs/iso.md`](docs/iso.md).

## zctl

```bash
zctl check                 # probe (also daily timer)
zctl status                # running / staged / remote
zctl upgrade               # stage; --apply reboots
zctl rollback [--apply]    # boot previous; --apply reboots
zctl update --all          # stage + flatpaks + brew; no reboot
zctl clean [--dry-run]     # prune containers / flatpaks / ostree / brew
zctl logs [-1]             # journal; -1 = previous boot
zctl doctor                # read-only report; bootc needs sudo
zctl switch [--list|<tag>] # browse / pin dated anchors
zctl remove-rollback       # drop rollback deployment
zctl zdev                  # install user-local zdev (no sudo)
```

Sudo for system commands; exceptions: `zdev`, `switch --list`, `logs`.
`clean` elevates only docker/system-flatpak/rpm-ostree steps; `doctor` only bootc.
Nothing applies automatically.

## zdev

User-local dev tools; never baked into the image. Everything except brew lands
in `$HOME`. Brew uses `/home/linuxbrew/.linuxbrew` and may prompt for sudo.

```bash
zctl zdev
# fallback: curl -fsSL https://raw.githubusercontent.com/codeholic-0/zen-bootc/main/zdev-install.sh | bash

zdev                       # list tools
zdev <brew|idea|helium|sdkman|nvm|pnpm|uv|opencode|rust>
zdev update                # self-update from raw main
```

bash/zsh get rc lines; brew and opencode also handle fish. Remove brew with:
`/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/uninstall.sh)"`.

## Layout

```
Containerfile, build_scripts/  image build
files/                         shipped files (zctl, timers, kargs)
disk_config/iso-kde.toml       ISO config
policy.json, cosign.pub,
registries.d/                  signature enforcement
zdev, zdev-install.sh          user-local tooling
docs/iso.md                    ISO guide
legacy/nix/                    dormant leftovers (no Nix in image)
.github/workflows/             CI
```

## Pipeline

One `Containerfile` → build scripts → lint → smoke test → chunkah rechunk →
cosign sign → publish. Weekly rebuild Sat ~18:05 UTC; immutable
`latest-YYYYMMDD-sha7` anchors; cleanup keeps `:latest` + 5 anchors. VSCodium's
gallery is patched at build; CA trust and crypto-policy regenerate at boot.

Push to `main` → CI publishes `:latest`; test with `bootc upgrade` or
`zctl switch`. ISO publishing is manual.

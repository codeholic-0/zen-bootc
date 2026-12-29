# zen-bootc

Personal atomic bootc image. One rolling `:latest` tag plus 5 dated rollback
anchors (`latest-YYYYMMDD-sha7`). Old variants: branch `backup`.

Image: `ghcr.io/codeholic-0/zen-bootc`

## Install

```bash
bootc switch --mutate-in-place --transport registry ghcr.io/codeholic-0/zen-bootc:latest
bootc upgrade
bootc rollback
cosign verify --key cosign.pub --insecure-ignore-tlog ghcr.io/codeholic-0/zen-bootc:latest
```

ISO: Actions → "Publish ISO" or `gh workflow run iso-publish.yaml --ref main`
([docs/iso.md](docs/iso.md)).

## zctl

```bash
zctl check                 # probe (daily timer)
zctl status [--check]      # booted / staged / rollback (no sudo; --check probes remote)
zctl upgrade               # stage; --apply reboots
zctl rollback [--apply]    # boot previous; --apply reboots
zctl update [--all]        # stage; --all also updates system flatpaks
zctl clean [--dry-run] [--all]  # prune ostree, rootful podman/docker, system flatpaks
zctl logs [-1] [journalctl args] # -1 = previous boot
zctl doctor [--verbose]    # read-only image / timer / units / etc / disk report
zctl switch [--list|<tag>] # browse / pin anchors
zctl remove-rollback       # drop rollback deployment
zctl zdev                  # install user-local zdev
```

Sudo except `zctl zdev`, `status`, `switch --list`, and `logs`. Nothing auto-applies.

## zdev

User-local tools, not in the image (brew uses `/home/linuxbrew/.linuxbrew`).

```bash
zctl zdev
# fallback: curl -fsSL https://raw.githubusercontent.com/codeholic-0/zen-bootc/main/zdev-install.sh | bash

zdev                       # list tools
zdev <brew|appman|zed|idea|helium|sdkman|nvm|mise|pnpm|uv|opencode|rust>
zdev idea|helium [--check|--force]
zdev update                # self-update
zdev update-tools          # update tools, appman, and brew/formulae; idea/helium stay manual
zdev clean [--dry-run]     # prune user flatpaks, brew, and appman leftovers
zdev doctor                # read-only tool updates, rootless podman/docker df, /home disk
zdev remove <zed|idea|helium|appman>
```

Brew prints PATH instructions and does not edit rc files; keep `/usr/bin`
before its `git`/`python3` in `PATH`. Uninstall:
`/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/uninstall.sh)"`.

## Repo

```
Containerfile, build_scripts/  image build
files/                         shipped files (zctl, timers, kargs)
fonts/                         vendored Nerd Font archives
disk_config/iso-kde.toml       ISO config
policy.json, cosign.pub, registries.d/  signature enforcement
zdev, zdev-install.sh          user-local tooling
docs/iso.md                    ISO guide
legacy/nix/                    dormant leftovers
.github/scripts/smoke.sh       post-rechunk runtime checks
.github/workflows/             CI
```

CI on `main`: lint → build → rechunk → smoke → sign → publish. Weekly rebuild
Sat ~18:05 UTC; ISO publishing is manual.

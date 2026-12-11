# Homelab Media Server

[![validate](https://github.com/atorres502/homelab/actions/workflows/validate.yml/badge.svg)](https://github.com/atorres502/homelab/actions/workflows/validate.yml)

Infrastructure-as-code for my self-hosted media server: a headless Debian 13 box
running a mix of [CasaOS](https://casaos.io)-managed apps and hand-built Docker Compose stacks,
with zero ports forwarded on the home router.

Everything needed to rebuild the server from a bare Debian install lives here: the Compose
definitions, host config (Samba, systemd units, power settings), and the scripts that apply them.
Secrets stay out of git, and CI scans every push for leaked credentials.

**Live demo:** [server status page](https://debianmediaserver.tailcb49fc.ts.net/), served from this box through Tailscale Funnel.

## Architecture

```mermaid
flowchart LR
    subgraph Internet
        Discord[Discord API]
        Viewer[Status page visitors]
    end

    subgraph Tailnet[Tailscale tailnet]
        Me[My devices]
    end

    subgraph Host[Debian 13 · CasaOS · Docker]
        direction TB
        TS[Tailscale<br/>container]
        Jellyfin[Jellyfin]
        Kuma[Uptime Kuma]
        Bot[discbot<br/>custom image]
        VPN[ProtonVPN<br/>systemd]
        Samba[Samba]
        Data[("/DATA<br/>Media · AppData")]
    end

    Me -- private access --> TS
    Viewer -- Tailscale Funnel :3001 --> TS --> Kuma
    Bot <-- gateway + voice --> Discord
    VPN -- all outbound traffic --> Internet
    Jellyfin --> Data
    Samba --> Data
```

### Design choices

| Problem | Solution |
| --- | --- |
| Expose services without opening router ports (works behind CGNAT) | **Tailscale** for private admin access; **Tailscale Funnel** to publish only the status page |
| Keep the server's outbound traffic private | System-wide **ProtonVPN** tunnel that starts at boot, before login, via a systemd unit |
| A small box shared by media transcoding and a bot | Resource limits (`mem_limit`, `cpus`) and capped json-file logs on the custom stacks |
| Headless machine dropping offline | Sleep, suspend and hibernate targets masked by the bootstrap script |
| Media reachable from every device on the LAN without letting anyone change it | Samba shares over `/DATA`: guests can read, only named users can write, and macOS `fruit` tuning for Finder |
| Knowing when something breaks | **Uptime Kuma** status page, published through Tailscale Funnel |

## Services

| Service | Managed by | Port | Purpose |
| --- | --- | --- | --- |
| [Jellyfin](casaos-apps/jellyfin) | CasaOS | 8097 | Media streaming (movies, TV, music, audiobooks) with hardware transcoding |
| [Tailscale](casaos-apps/tailscale) | CasaOS | 5252 | Mesh VPN and Funnel ingress |
| [Uptime Kuma](stacks/uptime-kuma) | Compose | 3001 | Monitoring and public status page |
| [discbot](stacks/discbot) | Compose, **custom image** | none | Discord music bot I wrote (Python, discord.py, yt-dlp, FFmpeg) |
| ProtonVPN | systemd | none | Boot-time VPN tunnel |
| Samba | systemd | 445 | LAN file shares |

## Repository layout

```
.
├── casaos-apps/          # Compose files exported from CasaOS (secrets redacted, store text stripped)
├── stacks/               # Self-managed Compose stacks
│   ├── discbot/          #   Custom Discord bot: Dockerfile, source, compose
│   └── uptime-kuma/
├── host/
│   ├── samba/            # smb.conf + share definitions (template)
│   └── systemd/          # Unit templates rendered at install time
├── scripts/
│   ├── bootstrap.sh      # Bare Debian -> working server (idempotent)
│   ├── deploy.sh         # Build and (re)deploy Compose stacks
│   ├── export-casaos-apps.sh  # Pull CasaOS app definitions into the repo, redacting secrets
│   └── trim_casaos.py    # Strip app-store metadata from the exported files
└── .github/workflows/    # CI: secret scan, compose validation, linting
```

## Rebuilding the server

```bash
git clone https://github.com/atorres502/homelab.git && cd homelab

# Secrets are never committed: create them from the examples
cp stacks/discbot/.env.example stacks/discbot/.env && $EDITOR stacks/discbot/.env

# Masks sleep, installs CasaOS + Docker, Samba config, systemd units, then deploys the stacks
sudo ./scripts/bootstrap.sh
```

Then install the CasaOS apps from the CasaOS UI with **Custom Install → Import**, using the files in
`casaos-apps/`, and fill in the values marked `REDACTED`.

Redeploy a single stack after a change:

```bash
./scripts/deploy.sh discbot
```

## Keeping secrets out of git

- Runtime secrets live in git-ignored `.env` files; each stack ships a `.env.example`.
- `export-casaos-apps.sh` redacts auth keys, passwords and tokens as it copies CasaOS configs.
- systemd units and Samba shares are templates: the username, home directory and UID are filled in at install time.
- App data, databases, logs and third-party binaries are git-ignored.
- CI runs [gitleaks](https://github.com/gitleaks/gitleaks) on every push, so a leaked key fails the build.

## CI

On every push, [`validate.yml`](.github/workflows/validate.yml) does the following:

- scans the full history for secrets (gitleaks)
- runs `docker compose config` on every Compose file
- lints the Dockerfiles (hadolint), shell scripts (shellcheck) and Python (ruff)
- checks the Samba config with `testparm`

## Roadmap

- [x] Lock down Samba: guests read-only, writes limited to named users
- [ ] Automated backups of `/DATA/AppData` (restic to off-site storage)
- [ ] Pin image tags and let Renovate open update PRs
- [ ] Move host setup from shell into Ansible

## How this was built

I built and run this server myself: the hardware, the OS install, the CasaOS apps, the networking
and the Compose stacks. I used AI assistance (Claude) to turn that setup into a documented,
reproducible repository, including the bootstrap and export scripts, the CI pipeline and these docs.
I've reviewed everything here and can walk through any part of it.

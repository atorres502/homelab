# CasaOS apps

Compose definitions for the apps installed through the CasaOS app store, exported from
`/var/lib/casaos/apps/` with `scripts/export-casaos-apps.sh`. On export, the script:

- redacts anything that looks like a credential
- strips the app-store listing text (descriptions in ~15 languages) and keeps only the
  `x-casaos` keys the dashboard uses to show and link to the app

Variables such as `$AppID`, `$PUID`, `$PGID` and `$TZ` are filled in by CasaOS when the app is
installed. To restore an app, use **CasaOS → App Store → Custom Install → Import** with its file.

| App | Web UI port | Notes |
| --- | --- | --- |
| Jellyfin | 8097 | Hardware transcoding through `/dev/dri`; media library on an external drive mounted at `/Media` |
| Crafty Controller | 8111 (HTTPS) | Java and Bedrock ports for multiple Minecraft servers |
| Tailscale | 5252 | Host networking, so tailnet peers can reach every service; state lives outside the repo |

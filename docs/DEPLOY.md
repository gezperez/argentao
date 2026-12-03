# Deploying the game server (SV8, written 2026-12-03, Server line)

Nothing here is installed or run by the repository: these are the steps and
the files for whoever sets up the machine (`docs/SERVER.md` 11 and 13 say why).

## What runs where

```
players ──wss://game.example.com──▶ Caddy (80/443, TLS) ──ws://127.0.0.1:7777──▶ server
                                                         admin 127.0.0.1:7778 (local only)
```

- One small Linux machine (1 to 2 vCPU, 2 GB), a domain pointing at it.
- **Firewall:** open 22 (SSH), 80 and 443 only. 7777 and 7778 stay closed to
  the world; the server binds 127.0.0.1 unless told otherwise
  (`--address`, which the container sets to 0.0.0.0 inside its own network).
- A user `argentao` that owns `/var/lib/argentao` and nothing else.

## Steps (by hand or by a script of your own)

1. Install Godot 4.7.2 (headless Linux build) or use the container
   (`Dockerfile`, `export_presets.cfg`'s Linux preset: `docs/SERVER.md` 11).
2. Put the game's files in `/opt/argentao` (a checkout or the exported pack).
3. Install Caddy from its own repository; copy `deploy/Caddyfile.example` to
   `/etc/caddy/Caddyfile`, put your domain in it, `systemctl reload caddy`.
4. Make the service (below), `systemctl enable --now argentao`.
5. Test: `ARGENTAO_DATA=/var/lib/argentao /opt/argentao/tools/server_admin.sh status`
   on the machine; then a client with the server `game.example.com`.
6. Backups: `deploy/backup.sh` from cron (below). **Try a restore once.**

## systemd unit (`/etc/systemd/system/argentao.service`)

```ini
[Unit]
Description=IridiumAO game server
After=network.target

[Service]
User=argentao
WorkingDirectory=/opt/argentao
ExecStart=/opt/argentao/tools/server_run.sh --data /var/lib/argentao --port 7777 --admin-port 7778
Environment=ARGENTAO_DATA=/var/lib/argentao
# systemd's stop is SIGTERM: the launcher turns it into a clean stop (everyone
# saved, the world written). Give it time on a big world.
TimeoutStopSec=60
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

## Every day

- Who is on, how the ticks go: `tools/server_admin.sh who` and `status`
  (`status` also tells the slowest tick and the long ones, 13.7).
- Telling people: `tools/server_admin.sh "say The server restarts in 5 minutes"`,
  then `stop` (or `systemctl restart argentao`); a few seconds of pause.
- Logs: `/var/lib/argentao/logs/` (rotated by size, by the server) and Caddy's
  own in `/var/log/caddy/`.
- The name list: `/var/lib/argentao/blocked_names.txt` adds to the shipped one;
  restart to read it.
- The admin secret: `/var/lib/argentao/admin_token` (0600). Do not copy it
  anywhere; to change it, delete the file and restart.

## Backups (docs/SERVER.md 13.6)

```
# /etc/cron.d/argentao-backup  (nightly at 04:10; keeps 14)
10 4 * * *  argentao  /opt/argentao/deploy/backup.sh /var/lib/argentao /var/backups/argentao 14
```

Copy `/var/backups/argentao` off the machine too (the provider's snapshot, or
`rsync` to another place): a backup on the same disk is not one. To restore,
stop the server, `deploy/restore.sh <backup file> /var/lib/argentao`, start it.

## Updating the game

Stop the server (announce first), update `/opt/argentao`, start it. Players on
an older client are refused with "not the same version" (the wire's version,
`sim/link/wire.gd`); raise it when a change breaks compatibility.

## Left for the owner

- The domain, the machine and the account at the provider (not in this repo).
- The mail service for password reset (13.8): which one, and its key.

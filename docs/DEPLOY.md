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

To restore, stop the server, `deploy/restore.sh <backup file> /var/lib/argentao`,
start it.

### Backups off the machine

A backup on the same disk is lost with the disk. `deploy/offsite.sh` copies the
newest one to another place and **checks the copy** against a SHA-256 made
before it left; it fails loudly if they differ.

```
# after backup.sh, in the same cron line or the next one (04:30)
30 4 * * *  argentao  /opt/argentao/deploy/offsite.sh /var/backups/argentao user@other-host:/srv/argentao-backups
30 4 * * *  argentao  /opt/argentao/deploy/offsite.sh /var/backups/argentao /mnt/second-disk/argentao 14
```

The destination is a folder (a second disk; a synced folder such as iCloud
Drive or Dropbox on your own Mac) or `user@host:/path` (ssh keys, no
password). A folder destination keeps the newest 14; a remote one is
pruned by its owner. A backup holds the accounts' password hashes and
emails: keep the destination private.

### Rehearse a restore

`deploy/rehearse.sh <backup file>` restores a backup into a scratch folder,
starts a real server on it with other ports (it touches nothing live),
asks for its status and stops it, then prints `REHEARSAL OK`. Do it once now
and once a month: a backup nobody has restored is a hope, not a backup.
`tests/test_hardening.gd` runs the same chain on every full suite.

### Logs

The server writes `<data>/logs/server.log` and rotates it by size itself: at
1 MB it becomes `server.log.1`, older ones shift up to `.5`, the one past that
is deleted (so about 6 MB at most; `test_log_rotation` checks it). Nothing to
install. Moderation, trade and console files: `moderation.log` and `trades.log`
rotate at their own size limits (kept in the backup); `console.out` (what the
server prints, only when started with `tools/server_ctl.sh`) is cut to the
last megabyte at each start. A quick look: `ls -l /var/lib/argentao/logs`.

## A server on your own machine (no systemd)

`tools/server_ctl.sh` runs the server in the background and talks to it:

```
tools/server_ctl.sh start            # data ./server_data, ports 7777 / 7778
tools/server_ctl.sh status           # running? ticks? exits 1 when it does not answer
tools/server_ctl.sh restart          # clean stop (everyone saved), then start
tools/server_ctl.sh stop
```

Options after `start` are the server's own (`--port`, `--data`, ...). The
launcher's pid is in `<data>/server.pid`. `stop` waits up to 90 s for the
save and never kills it. It does not come back by itself after the Mac
restarts or sleeps; for that use launchd (a `LaunchAgent` running
`tools/server_ctl.sh start`) or just start it when you sit down to play.

## Updating the game

Stop the server (announce first), update `/opt/argentao`, start it. Players on
an older client are refused with "not the same version" (the wire's version,
`sim/link/wire.gd`); raise it when a change breaks compatibility.

## Mail for the reset code (Resend)

The owner chose Resend (DECISIONS 106ad7c6). The server's code is written and
tested against a local fake endpoint; nothing real has been sent. To turn it on:

1. Make an account at resend.com and add your sending domain (it gives you DNS
   records to add at your registrar: **SPF** and **DKIM**, and optionally DMARC).
   Wait until Resend shows the domain as verified. Without a verified domain
   mail from your address is refused (Resend's test sender only mails you).
2. Make an API key limited to "sending access" for that domain.
3. On the machine, create `<data folder>/mail.json` (mode 600, never committed,
   never in a backup you share):

   ```json
   {"provider": "resend", "key": "re_...", "from": "no-reply@yourdomain", "from_name": "IridiumAO"}
   ```
4. Restart the server; the log says `mail: resend as no-reply@yourdomain`.
5. Test it once: `tools/server_admin.sh "mailtest you@example.com"`. The answer
   is "queued"; the outcome (sent, or HTTP code of the refusal) is in the log
   with the address masked (`a***@example.com`). The key is never logged.

Failures: a wrong key (401/403) or an unverified domain (403/422) is logged once
and not retried; a network error, 5xx or 429 is tried three times. The reset
screen answers the same either way (nobody learns who has an account); a failed
mail only shows in the log.

### The confirmation mail

New accounts are mailed a code before they can log in (docs/SERVER.md 13.12), so
**a server without `mail.json` cannot let anyone in**: its log warns at start.
A server on your own machine with no mail service starts with `--no-confirm`
(`tools/server_ctl.sh start --no-confirm`). The mail:

```
Subject: Confirm your IridiumAO account

Welcome to IridiumAO, <name>!

Your confirmation code: ABCD-EFGH-JKLM

Enter it in the game to confirm your email address. It works once and for 30
minutes; you can ask for a new one on the same screen. If you did not make this
account, ignore this mail: it is deleted after 7 days.
```

## Left for the owner

- The domain, the machine and the account at the provider (not in this repo).
- The Resend account, the verified sending domain (SPF, DKIM) and its key in
  `mail.json`: "Mail for the reset code" above.

#!/bin/bash
# Backs up what the server keeps (docs/SERVER.md 13.6): accounts, characters
# and friends (accounts_data/), the world, the bans, reports and penalties
# (bans.json, reports.json, penalties.json), the moderation log, the owner's
# blocked_names.txt and min_version.json.
#
#   deploy/backup.sh <data folder> <backup folder> [keep]
#
# Writes <backup folder>/argentao-YYYYmmdd-HHMMSS.tar.gz with those of the
# files above that exist, then deletes all but the newest `keep` (default 14).
# Logs, the admin token and the STOP file are not part of it. Every file the server writes is written whole and moved into
# place, so a copy made while it runs holds whole files; the world's zones may
# be a few minutes apart (the server saves it every five minutes), which the
# server tolerates. If the admin channel answers, the server is first asked to
# save (`save`), so the copy is as fresh as it can be.
set -e
data="${1:?usage: backup.sh <data folder> <backup folder> [keep]}"
dest="${2:?usage: backup.sh <data folder> <backup folder> [keep]}"
keep="${3:-14}"
[ -d "$data/accounts_data" ] || { echo "no accounts_data in $data" >&2; exit 1; }
mkdir -p "$dest"
here="$(cd "$(dirname "$0")" && pwd)"
if [ -x "$here/../tools/server_admin.sh" ] && [ -r "$data/admin_token" ]; then
	ARGENTAO_DATA="$data" "$here/../tools/server_admin.sh" save >/dev/null 2>&1 && sleep 2 || true
fi
name="argentao-$(date +%Y%m%d-%H%M%S).tar.gz"
parts=(accounts_data)
for extra in world bans.json reports.json penalties.json moderation.log moderation.log.1 trades.log trades.log.1 trade_pending.json blocked_names.txt min_version.json; do
	[ -e "$data/$extra" ] && parts+=("$extra")
done
tar -czf "$dest/$name.part" -C "$data" "${parts[@]}"
mv "$dest/$name.part" "$dest/$name"
echo "$dest/$name"
# Keep the newest `keep`.
ls -1 "$dest"/argentao-*.tar.gz 2>/dev/null | sort -r | tail -n +"$((keep + 1))" | while read -r old; do rm -f "$old"; done

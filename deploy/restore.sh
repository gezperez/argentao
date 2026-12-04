#!/bin/bash
# Puts a backup back (docs/SERVER.md 13.6). Stop the server first.
#
#   deploy/restore.sh <backup file> <data folder>
#
# The backup is unpacked beside the data folder and looked at (it must hold
# accounts_data and, if it had one, world with its meta.json); only then are
# the folder's own accounts_data and world moved aside, to
# <name>.before-restore-<date>, and the new ones moved in (every file the
# backup holds: see backup.sh). Nothing is deleted.
set -e
file="${1:?usage: restore.sh <backup file> <data folder>}"
data="${2:?usage: restore.sh <backup file> <data folder>}"
[ -f "$file" ] || { echo "no such file: $file" >&2; exit 1; }
if [ -e "$data/STOP" ] || { [ -r "$data/admin_token" ] && ARGENTAO_DATA="$data" "$(dirname "$0")/../tools/server_admin.sh" status >/dev/null 2>&1; }; then
	echo "the server looks to be running on $data: stop it first" >&2
	exit 1
fi
mkdir -p "$data"
tmp="$(mktemp -d "$data/.restore.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$file" -C "$tmp"
[ -d "$tmp/accounts_data" ] || { echo "not a backup: no accounts_data inside" >&2; exit 1; }
if [ -d "$tmp/world" ] && [ ! -f "$tmp/world/meta.json" ]; then
	echo "not a backup: the world has no meta.json" >&2
	exit 1
fi
stamp="$(date +%Y%m%d-%H%M%S)"
for part in accounts_data world bans.json reports.json penalties.json moderation.log moderation.log.1 trades.log trades.log.1 trade_pending.json blocked_names.txt min_version.json; do
	[ -e "$data/$part" ] && mv "$data/$part" "$data/$part.before-restore-$stamp"
	[ -e "$tmp/$part" ] && mv "$tmp/$part" "$data/$part"
done
echo "restored $file into $data (the old files are in *.before-restore-$stamp)"

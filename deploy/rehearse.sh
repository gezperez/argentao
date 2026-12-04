#!/bin/bash
# A restore rehearsal (docs/DEPLOY.md): takes a backup file, restores it into
# a scratch folder, starts a real server on it (other ports, nothing shared
# with the live one), asks it for its status, stops it, and says what it
# found. Run it once a month, or after changing how you back up. A backup
# nobody has restored is a hope, not a backup.
#
#   deploy/rehearse.sh <backup file> [game port] [admin port]
set -e
file="${1:?usage: rehearse.sh <backup file> [game port] [admin port]}"
port="${2:-17877}"
admin="${3:-17878}"
here="$(cd "$(dirname "$0")/.." && pwd)"
scratch="$(mktemp -d)"
trap 'ARGENTAO_DATA="$scratch" ARGENTAO_ADMIN_PORT="$admin" "$here/tools/server_ctl.sh" stop >/dev/null 2>&1 || true; rm -rf "$scratch"' EXIT
"$here/deploy/restore.sh" "$file" "$scratch" >/dev/null
accounts=$(ls -1 "$scratch/accounts_data" 2>/dev/null | wc -l | tr -d ' ')
echo "restored: $(ls "$scratch" | tr '\n' ' ')"
ARGENTAO_DATA="$scratch" ARGENTAO_ADMIN_PORT="$admin" "$here/tools/server_ctl.sh" start --port "$port" --admin-port "$admin" --data "$scratch" >/dev/null
status="$(ARGENTAO_DATA="$scratch" ARGENTAO_ADMIN_PORT="$admin" "$here/tools/server_admin.sh" status)"
echo "$status"
grep -E "world loaded|accounts|characters" "$scratch/logs/server.log" 2>/dev/null | head -5 || true
echo "REHEARSAL OK: the backup restores and a server starts on it ($accounts entries in accounts_data)"

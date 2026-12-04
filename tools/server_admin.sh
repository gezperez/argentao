#!/bin/bash
# Sends one command to a running server's admin channel (127.0.0.1 only):
#   tools/server_admin.sh who | status | save | "say hello all" | "kick Name" | stop
# The port is ARGENTAO_ADMIN_PORT (default 7778). The channel wants the secret
# in <data>/admin_token (mode 0600; made by the server on first start): the data
# folder is ARGENTAO_DATA (default ./server_data), or give the secret itself in
# ARGENTAO_ADMIN_TOKEN.
port="${ARGENTAO_ADMIN_PORT:-7778}"
data="${ARGENTAO_DATA:-$(dirname "$0")/../server_data}"
token="${ARGENTAO_ADMIN_TOKEN:-}"
if [ -z "$token" ]; then
	[ -r "$data/admin_token" ] || { echo "cannot read $data/admin_token (set ARGENTAO_DATA)" >&2; exit 1; }
	token=$(head -n 1 "$data/admin_token")
fi
exec 3<>"/dev/tcp/127.0.0.1/$port" || exit 1
printf 'auth %s\n%s\n' "$token" "$*" >&3
while IFS= read -r line <&3; do
	[ "$line" = "ok" ] && break
	echo "$line"
done
exec 3>&-

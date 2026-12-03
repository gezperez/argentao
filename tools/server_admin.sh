#!/bin/bash
# Sends one command to a running server's admin channel (127.0.0.1 only):
#   tools/server_admin.sh who | status | save | "say hello all" | "kick Name" | stop
# The port is ARGENTAO_ADMIN_PORT (default 7778).
port="${ARGENTAO_ADMIN_PORT:-7778}"
exec 3<>"/dev/tcp/127.0.0.1/$port" || exit 1
printf '%s\n' "$*" >&3
while IFS= read -r line <&3; do
	[ "$line" = "ok" ] && break
	echo "$line"
done
exec 3>&-

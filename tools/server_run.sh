#!/bin/bash
# Runs the headless game server on this machine (docs/SERVER.md section 11).
#
#   tools/server_run.sh                 data in ./server_data, game port 7777,
#                                       admin port 7778 (127.0.0.1 only)
#   tools/server_run.sh --port 9000 --data /var/lib/argentao
#
# The options are the ones in server/main.gd. GDScript cannot trap a signal,
# so this script does: on SIGTERM or SIGINT (Ctrl-C, `docker stop`) it makes
# the file STOP in the data folder, the server sees it, saves everyone and the
# world, and exits; this script then exits with its status.
#
# --parent PID (not passed on): stop the same way when that process is gone,
# so a test that is killed does not leave a server running.
cd "$(dirname "$0")/.." || exit 1
args=()
parent=""
while [ $# -gt 0 ]; do
	if [ "$1" = "--parent" ]; then parent="$2"; shift 2; else args+=("$1"); shift; fi
done
data="$PWD/server_data"
for ((i = 0; i < ${#args[@]}; i++)); do
	[ "${args[$i]}" = "--data" ] && data="${args[$((i + 1))]}"
done
case " ${args[*]} " in *" --data "*) ;; *) args=(--data "$data" "${args[@]}") ;; esac
mkdir -p "$data"
rm -f "$data/STOP"
godot --headless --path . --script res://server/main.gd -- "${args[@]}" &
pid=$!
trap 'touch "$data/STOP"' TERM INT
if [ -n "$parent" ]; then
	( while kill -0 "$parent" 2>/dev/null && kill -0 "$pid" 2>/dev/null; do sleep 1; done
	  kill -0 "$pid" 2>/dev/null && touch "$data/STOP" ) &
	watcher=$!
	trap '[ -n "$watcher" ] && kill "$watcher" 2>/dev/null' EXIT
fi
rc=0
while true; do
	wait "$pid"
	rc=$?
	kill -0 "$pid" 2>/dev/null || break
done
exit $rc

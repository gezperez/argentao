#!/bin/bash
# Starts, stops and asks after the game server on THIS machine, in the
# background (docs/DEPLOY.md "A server on your own machine"). On a hosted
# machine systemd does this; here nothing else keeps it up.
#
#   tools/server_ctl.sh start [server options]    (default data ./server_data, ports 7777/7778)
#   tools/server_ctl.sh stop                      (a clean stop: everyone saved, the world written)
#   tools/server_ctl.sh restart [server options]
#   tools/server_ctl.sh status                    (exit 0 when it answers, 1 when it does not)
#
# Environment: ARGENTAO_DATA (data folder), ARGENTAO_ADMIN_PORT (7778). Options
# after `start` are the ones in server/main.gd (`--port`, `--admin-port`,
# `--data`, `--profile`...); give `--data` and `--admin-port` the same way
# to `stop` and `status` through the environment. The launcher's pid is in
# <data>/server.pid, what the server prints in <data>/console.out (kept to
# the last megabyte at each start; the server's own log, rotated by size, is
# in <data>/logs/).
cd "$(dirname "$0")/.." || exit 1
data="${ARGENTAO_DATA:-$PWD/server_data}"
cmd="${1:-status}"
[ $# -gt 0 ] && shift
# Options may name another data folder or admin port.
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
	[ "${args[$i]}" = "--data" ] && data="${args[$((i + 1))]}"
	[ "${args[$i]}" = "--admin-port" ] && export ARGENTAO_ADMIN_PORT="${args[$((i + 1))]}"
done
export ARGENTAO_DATA="$data"
pidfile="$data/server.pid"

running() {
	[ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null
}

do_status() {
	if ! running; then
		echo "not running (no live process in $pidfile)"
		return 1
	fi
	if out=$(tools/server_admin.sh status 2>&1); then
		echo "running, pid $(cat "$pidfile")"
		echo "$out"
		return 0
	fi
	echo "process $(cat "$pidfile") is alive but the admin channel does not answer: $out"
	return 1
}

do_start() {
	if running; then
		echo "already running, pid $(cat "$pidfile")"
		return 0
	fi
	mkdir -p "$data"
	if [ -f "$data/console.out" ] && [ "$(wc -c < "$data/console.out")" -gt 1048576 ]; then
		tail -c 1048576 "$data/console.out" > "$data/console.out.tmp" && mv "$data/console.out.tmp" "$data/console.out"
	fi
	nohup tools/server_run.sh --data "$data" --no-confirm "${@}" >> "$data/console.out" 2>&1 &
	echo $! > "$pidfile"
	for _ in $(seq 1 60); do
		if tools/server_admin.sh status >/dev/null 2>&1; then
			echo "started, pid $(cat "$pidfile")"
			return 0
		fi
		running || { echo "the server stopped at once; see $data/console.out" >&2; rm -f "$pidfile"; return 1; }
		sleep 1
	done
	echo "started (pid $(cat "$pidfile")) but the admin channel is not answering yet; see $data/console.out" >&2
	return 1
}

do_stop() {
	if ! running; then
		echo "not running"
		rm -f "$pidfile"
		return 0
	fi
	pid=$(cat "$pidfile")
	kill -TERM "$pid" 2>/dev/null
	for _ in $(seq 1 90); do
		kill -0 "$pid" 2>/dev/null || { rm -f "$pidfile"; echo "stopped"; return 0; }
		sleep 1
	done
	echo "still running after 90 s (a big world takes time to save); pid $pid. Not killed." >&2
	return 1
}

case "$cmd" in
	start) do_start "$@" ;;
	stop) do_stop ;;
	restart) do_stop && do_start "$@" ;;
	status) do_status ;;
	*) echo "usage: server_ctl.sh start|stop|restart|status [server options]" >&2; exit 2 ;;
esac

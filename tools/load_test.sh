#!/bin/bash
# The load measurement (docs/SERVER.md 6.6): a headless server in one process,
# N bot clients over real WebSockets on localhost in another (tools/load_bots.gd:
# walk, fight, chat, ask for friends, and five logins at once), and the server's
# own `stats` (tick p50, p99, max, bytes sent, memory).
#
#   tools/load_test.sh                 10, 25 and 50 players, 90 s each
#   tools/load_test.sh 50              one size
#   SECONDS_EACH=60 tools/load_test.sh 10 25
#   ARGENTAO_NATIVE=0 tools/load_test.sh   without the C++ library (the engine
#                                          and Argon2id fall back to GDScript/PBKDF2;
#                                          LOAD_HASH_ROUNDS (default 2000) keeps the
#                                          bots' sign-up fast, so burst logins mean nothing then)
#   LOAD_CITIES=thornhold,saltmere tools/load_test.sh   bots spread over the start
#                                          cities (default: all in thornhold, the worst case)
#
# LOAD_BURST=0 leaves the five-logins burst out (the player count is then exactly N).
# (defaults since the flip: --interest 1 and --send-every 2, i.e. 10 Hz)
# LOAD_INTEREST=0 turns the interest box off, LOAD_SEND_EVERY=1 sends at 20 Hz (both on by default: docs/SCALE.md 13).
# LOAD_PROFILE=0 turns the world's profiler off (default on: two clock reads a body).
#
# Takes the heavy lock (docs/TESTING.md): the numbers mean little on a busy
# machine. Needs a free port pair (default 17777/17778).
cd "$(dirname "$0")/.." || exit 1
. tools/heavy_lock.sh
heavy_lock "the load test"
sizes=("$@")
[ ${#sizes[@]} -eq 0 ] && sizes=(10 25 50)
secs="${SECONDS_EACH:-90}"
port="${LOAD_PORT:-17777}"
admin="${LOAD_ADMIN_PORT:-17778}"
echo "native: $([ "$ARGENTAO_NATIVE" = 0 ] && echo off || echo on), $(sysctl -n machdep.cpu.brand_string 2>/dev/null || uname -m), $(date +%F)"
printf '%-7s %-9s %-8s %-8s %-8s %-8s %-12s %-9s %-9s %s\n' players ticks p50ms p99ms maxms over50 srv_B/s/pl bot_B/s rss_MB burst_login_ms
for n in "${sizes[@]}"; do
	data=$(mktemp -d)
	godot --headless --path . --script res://server/main.gd -- --data "$data" --port "$port" --admin-port "$admin" --create-max 10000 --hash-rounds "${LOAD_HASH_ROUNDS:-2000}" --profile "${LOAD_PROFILE:-1}" --send-every "${LOAD_SEND_EVERY:-2}" --interest "${LOAD_INTEREST:-1}" --max-connections "${LOAD_MAXCONN:-0}" --no-confirm > "$data/server.out" 2>&1 &
	spid=$!
	# Wait for the admin channel.
	up=0
	for i in $(seq 1 100); do
		if ARGENTAO_DATA="$data" ARGENTAO_ADMIN_PORT="$admin" tools/server_admin.sh status >/dev/null 2>&1; then up=1; break; fi
		sleep 0.3
	done
	if [ $up = 0 ]; then echo "server did not start"; cat "$data/server.out" | tail -5; kill $spid 2>/dev/null; rm -rf "$data"; exit 1; fi
	adm() { ARGENTAO_DATA="$data" ARGENTAO_ADMIN_PORT="$admin" tools/server_admin.sh "$@"; }
	sleep 2
	base=$(ps -o rss= -p $spid 2>/dev/null | tr -d ' ')
	godot --headless --path . --script res://tools/load_bots.gd -- --port "$port" --n "$n" --seconds "$secs" --cities "${LOAD_CITIES:-thornhold}" --burst "${LOAD_BURST:-5}" > "$data/bots.out" 2>&1 &
	bpid=$!
	# Follow the bots: reset the server's stats when the measuring starts, read them at its end.
	rss=0
	started=0
	while kill -0 $bpid 2>/dev/null; do
		if [ $started = 0 ] && grep -q MEASURE_START "$data/bots.out"; then adm stats reset >/dev/null; started=1; fi
		if [ $started = 1 ]; then
			r=$(ps -o rss= -p $spid 2>/dev/null | tr -d ' '); [ -n "$r" ] && [ "$r" -gt "$rss" ] && rss=$r
		fi
		if [ $started = 1 ] && grep -q MEASURE_END "$data/bots.out" && [ -z "$stats" ]; then stats=$(adm stats); profl=$(adm "stats prof"); fi
		sleep 0.5
	done
	result=$(grep RESULT "$data/bots.out" | tail -1)
	if [ -z "$result" ] || [ -z "$stats" ]; then
		echo "n=$n: no result"; tail -5 "$data/bots.out"; tail -5 "$data/server.out"
	else
		field() { echo "$1" | tr ' ' '\n' | grep "^$2=" | head -1 | cut -d= -f2; }
		sfield() { echo "$stats" | tr ' ' '\n' | grep -A1 "^$1\$" | tail -1; }
		window=$(field "$result" window_s)
		sent=$(sfield sent_bytes)
		play=$(sfield playing)
		burst=$(echo "$result" | sed 's/.*burst_login_ms=//')
		printf '%-7s %-9s %-8s %-8s %-8s %-8s %-12s %-9s %-9s %s\n' "$play" "$(sfield ticks)" "$(sfield p50)" "$(sfield p99)" "$(sfield max)" "$(sfield over50)" \
			"$(awk -v b="$sent" -v w="$window" -v p="$play" 'BEGIN{printf "%.0f", b/w/(p>0?p:1)}')" \
			"$(field "$result" down_bytes_per_s_avg)" "$((rss / 1024))" "$burst"
		echo "   bots: $(echo "$result" | cut -d' ' -f2-10)"
		echo "   server: $stats"
		echo "   memory: server alone (no players, after start) $((base / 1024)) MB; at the peak $((rss / 1024)) MB; per player $(awk -v r="$rss" -v b="$base" -v p="$play" 'BEGIN{printf "%.1f", (r-b)/1024/(p>0?p:1)}') MB"
		echo "   prof: $profl"
		echo "   per tick: world $(sfield world_ms) ms, snapshots $(sfield snap_ms) ms, intents $(sfield intents_ms) ms"
	fi
	stats=""
	profl=""
	touch "$data/STOP"
	wait $spid 2>/dev/null
	rm -rf "$data"
done

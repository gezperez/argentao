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
# LOAD_LADDER=1 starts the server with --ladder and prints the ladder steps it took (SCALE 18.12); rows without it are the baseline.
# LOAD_PROFILE=0 turns the world's profiler off (default on: two clock reads a body).
#
# The crowd rows (docs/SCALE.md 18.7 item 6): everyone in ONE place, past the 64-connection default:
#   LOAD_STAY=1 LOAD_PROCS=6 SECONDS_EACH=60 tools/load_test.sh 200 500 1000
# LOAD_STAY=1: the bots mill about where they spawned instead of walking out of the city.
# LOAD_PROCS=k: k bot processes share the bots (one GDScript process cannot decode 10 snapshots a second for hundreds).
# LOAD_WIRE2=0|1: whether the bots ask for the v2 body section (default 1: the planned client default).
# LOAD_SPACING: seconds between two bots connecting (default 0.2, 0.15 from 200 up).
# LOAD_MAXCONN: the server's --max-connections (default: the size plus 50, so nobody queues).
# A row says PASS only when every bot is playing at the end and the tick p99 is within one tick (50 ms at 20 Hz);
# anything else says FAIL with the reason, and only a PASS row is a claim.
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
printf '%-7s %-9s %-8s %-8s %-8s %-8s %-12s %-9s %-9s %-16s %s\n' players ticks p50ms p99ms maxms over50 srv_B/s/pl bot_B/s rss_MB burst_login_ms row
for n in "${sizes[@]}"; do
	data=$(mktemp -d)
	ladder_arg=""
	[ "${LOAD_LADDER:-0}" = 1 ] && ladder_arg="--ladder"
	godot --headless --path . --script res://server/main.gd -- --data "$data" --port "$port" --admin-port "$admin" --create-max 10000 --hash-rounds "${LOAD_HASH_ROUNDS:-2000}" --profile "${LOAD_PROFILE:-1}" --send-every "${LOAD_SEND_EVERY:-2}" --interest "${LOAD_INTEREST:-1}" --max-connections "${LOAD_MAXCONN:-$((n + 50))}" --hash-waiting "${LOAD_HASH_WAITING:-2000}" --no-confirm $ladder_arg > "$data/server.out" 2>&1 &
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
	procs="${LOAD_PROCS:-1}"
	[ "$n" -gt 60 ] && [ -z "$LOAD_PROCS" ] && procs=$(( (n + 99) / 100 ))
	spacing="${LOAD_SPACING:-0.2}"
	[ "$n" -ge 200 ] && [ -z "$LOAD_SPACING" ] && spacing=0.15
	stay=""
	[ "${LOAD_STAY:-0}" = 1 ] && stay="--stay"
	rm -f "$data/go"
	bpids=()
	per=$(( (n + procs - 1) / procs ))
	left=$n
	for k in $(seq 0 $((procs - 1))); do
		cnt=$per; [ $cnt -gt $left ] && cnt=$left
		[ $cnt -le 0 ] && break
		left=$((left - cnt))
		burst=0; [ $k = 0 ] && burst="${LOAD_BURST:-5}"
		letter=$(printf "\\$(printf '%03o' $((97 + k)))")
		godot --headless --path . --script res://tools/load_bots.gd -- --port "$port" --n "$cnt" --seconds "$secs" --cities "${LOAD_CITIES:-thornhold}" --burst "$burst" --prefix "L$letter" --spacing "$spacing" --go-file "$data/go" --wire2 "${LOAD_WIRE2:-1}" $stay > "$data/bots.out.$k" 2>&1 &
		bpids+=($!)
	done
	nproc_started=${#bpids[@]}
	alive() { for p in "${bpids[@]}"; do kill -0 $p 2>/dev/null && return 0; done; return 1; }
	# Every process READY, then they all go together; the server's stats reset when all are measuring.
	rss=0
	started=0
	released=0
	t_start=$SECONDS
	while alive; do
		if [ $released = 0 ] && [ "$(cat "$data"/bots.out.* 2>/dev/null | grep -c '^READY')" = "$nproc_started" ]; then touch "$data/go"; released=1; fi
		if [ $started = 0 ] && [ "$(cat "$data"/bots.out.* 2>/dev/null | grep -c MEASURE_START)" = "$nproc_started" ]; then adm stats reset >/dev/null; started=1; fi
		if [ $started = 1 ]; then
			r=$(ps -o rss= -p $spid 2>/dev/null | tr -d ' '); [ -n "$r" ] && [ "$r" -gt "$rss" ] && rss=$r
		fi
		if [ $started = 1 ] && grep -q MEASURE_END "$data"/bots.out.* && [ -z "$stats" ]; then stats=$(adm stats); profl=$(adm "stats prof"); loadl=$(adm status); fi
		sleep 0.5
	done
	results=$(cat "$data"/bots.out.* | grep '^RESULT')
	nres=$(echo "$results" | grep -c RESULT)
	if [ "$nres" != "$nproc_started" ] || [ -z "$stats" ]; then
		echo "n=$n: FAIL, no result ($nres of $nproc_started bot processes finished)"; cat "$data"/bots.out.* | grep -E "FAIL|KICKED" | head -5; tail -3 "$data/server.out"
		printf '%-7s %s\n' "$n" "row FAIL (setup or run did not finish)"
	else
		field() { echo "$1" | tr ' ' '\n' | grep "^$2=" | head -1 | cut -d= -f2; }
		sfield() { echo "$stats" | tr ' ' '\n' | grep -A1 "^$1\$" | tail -1; }
		window=$(field "$(echo "$results" | head -1)" window_s)
		sent=$(sfield sent_bytes)
		play=$(sfield playing)
		botplay=$(echo "$results" | tr ' ' '\n' | grep '^playing=' | cut -d= -f2 | paste -sd+ - | bc)
		botdown=$(echo "$results" | awk '{for(i=1;i<=NF;i++){if($i ~ /^playing=/){split($i,a,"=");p=a[2]} if($i ~ /^down_bytes_per_s_avg=/){split($i,b,"=");t+=p*b[2];c+=p}} } END{printf "%.0f", (c > 0 ? t / c : 0)}')
		burst=$(echo "$results" | head -1 | sed 's/.*burst_login_ms=//')
		p99=$(sfield p99)
		verdict="PASS"
		why=""
		[ "$botplay" != "$n" ] && { verdict="FAIL"; why="only $botplay of $n playing at the end"; }
		if awk -v p="$p99" 'BEGIN{exit !(p+0 > 50)}'; then verdict="FAIL"; why="$why p99 ${p99} ms over one tick (50)"; fi
		printf '%-7s %-9s %-8s %-8s %-8s %-8s %-12s %-9s %-9s %-16s %s\n' "$n" "$(sfield ticks)" "$(sfield p50)" "$p99" "$(sfield max)" "$(sfield over50)" \
			"$(awk -v b="$sent" -v w="$window" -v p="$play" 'BEGIN{printf "%.0f", b/w/(p>0?p:1)}')" \
			"$botdown" "$((rss / 1024))" "$burst" "$verdict$why"
		echo "   bots: $nproc_started processes, wire2 ${LOAD_WIRE2:-1}, stay ${LOAD_STAY:-0}, $(echo "$results" | grep -o 'resyncs=[0-9]*' | cut -d= -f2 | paste -sd+ - | bc) resyncs"
		echo "   server: $stats"
		echo "   load: $loadl"
		echo "   memory: server alone (no players, after start) $((base / 1024)) MB; at the peak $((rss / 1024)) MB; per player $(awk -v r="$rss" -v b="$base" -v p="$play" 'BEGIN{printf "%.1f", (r-b)/1024/(p>0?p:1)}') MB"
		echo "   prof: $profl"
		if [ "${LOAD_LADDER:-0}" = 1 ]; then
			echo "   ladder: $(grep -c 'ladder A' "$data/server.out") changes; steps: $(grep -o 'ladder A[0-9] R[0-9] at tick [0-9]*' "$data/server.out" | sed 's/ladder //;s/ at tick /@/' | paste -sd, -)"
		fi
		echo "   per tick: world $(sfield world_ms) ms, snapshots $(sfield snap_ms) ms, intents $(sfield intents_ms) ms"
	fi
	stats=""
	profl=""
	loadl=""
	touch "$data/STOP"
	wait $spid 2>/dev/null
	rm -rf "$data"
done

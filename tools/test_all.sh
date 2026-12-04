#!/bin/bash
# The whole rule suite as several headless Godot processes at once. The tests
# are dealt out longest first by the times earlier runs measured (stored in
# the shared git folder, `test_times.txt`, not committed), so the processes
# end about together. As many processes as the Mac has cores, at most 8 (without the lock, the free cores)
# (TEST_PROCS=n to choose). Prints each part's summary and its failures;
# exits 1 if any part failed.
#
#   tools/test_all.sh
#
# For one group or test while working, run tests/run_tests.gd with TESTS
# (see its header): TESTS=ai godot --headless --path . --script res://tests/run_tests.gd
# Or let tools/test_changed.sh pick the groups a change needs. FORCE=1 runs
# the suite even on a tree that already passed.
cd "$(dirname "$0")/.." || exit 1
# A tree that already passed in full is not tested again (docs/TESTING.md
# TS5): fast-forwards, and merges that changed nothing. Only for a clean
# tree (nothing uncommitted, no new files); FORCE=1 runs anyway.
green="$(git rev-parse --git-common-dir)/test_green_trees"
tree=""
if [ -z "$(git status --porcelain)" ]; then
	tree=$(git rev-parse 'HEAD^{tree}')
	if [ "$FORCE" != 1 ] && grep -q "^$tree " "$green" 2>/dev/null; then
		echo "This tree ($tree) already passed the full suite: $(grep "^$tree " "$green" | tail -1 | cut -d' ' -f2-). Skipped (FORCE=1 runs it again)."
		exit 0
	fi
fi
. tools/heavy_lock.sh
heavy_lock "the test suite"
out=$(mktemp -d)
start=$(date +%s)
store="$(git rev-parse --git-common-dir)/test_times.txt"
touch "$store"
cp "$store" "$out/times_in.txt"
n=$TEST_PROCS
if [ -z "$n" ]; then
	cores=$(sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 4)
	# With the lock held the machine is ours (other heavy runs queue), so the
	# load is mostly other things' leftovers: use every core. Without the lock
	# (HEAVY_LOCK=0), cores minus the load.
	busy=0
	if [ "$HEAVY_LOCK" = 0 ]; then
		busy=$(uptime | sed 's/.*load averages*: *//' | awk '{gsub(",", ".", $1); printf "%d", $1 + 0.5}')
	fi
	n=$(( cores - busy ))
	[ "$n" -gt 8 ] && n=8
	[ "$n" -lt 2 ] && n=2
fi
pids=()
for i in $(seq 1 "$n"); do
	TEST_SHARD="$i/$n" TEST_TIMES="$out/times_in.txt" TEST_TIMES_OUT="$out/times_$i.txt" \
		godot --headless --path . --script res://tests/run_tests.gd > "$out/$i.log" 2>&1 &
	pids+=($!)
done
status=0
for i in $(seq 1 "$n"); do
	wait "${pids[$((i - 1))]}" || status=1
	# The summary line ("N checks, M failures"), not whatever the process printed last (a cleanup error at exit hides it).
	echo "part $i/$n: $(grep -E "checks," "$out/$i.log" | tail -1 | grep . || tail -1 "$out/$i.log")"
	grep -E "^FAIL|assertion failed|SCRIPT ERROR|Parse Error" "$out/$i.log" | sed 's/^/    /'
done
# Keep the measured times for the next deal (the newest of each test wins).
cat "$out/times_in.txt" "$out"/times_[0-9]*.txt 2>/dev/null | awk 'NF == 2 { t[$1] = $2 } END { for (k in t) print k, t[k] }' | sort > "$out/times_new.txt"
[ -s "$out/times_new.txt" ] && cp "$out/times_new.txt" "$store"
native=$(tools/native_test.sh 2>&1) || status=1
echo "native: $(echo "$native" | tr '\n' ' ' | sed 's/native: //g')"
if [ $status -eq 0 ] && [ -n "$tree" ] && [ -z "$(git status --porcelain)" ] && [ "$(git rev-parse 'HEAD^{tree}')" = "$tree" ]; then
	echo "$tree green $(date '+%Y-%m-%d %H:%M') in $(basename "$PWD") at $(git rev-parse --short HEAD)" >> "$green"
fi
echo "all parts done in $(( $(date +%s) - start )) s ($n processes)"
rm -rf "$out"
exit $status

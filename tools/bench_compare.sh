#!/bin/bash
# The speed steps' bench rule (docs/FIXES.md section 0): the bench on the
# last commit and on the working tree, alternating (old, new, old, new),
# and the per-part lines of each run side by side.
#
# The changes to sim/ are stashed for the "old" runs and always put back:
# on success, on failure and when interrupted (a trap on exit). It refuses
# to start when a stash already exists.
#
#   tools/bench_compare.sh [rounds, default 2]
#   BENCH_SEED=8 tools/bench_compare.sh
cd "$(dirname "$0")/.." || exit 1
rounds=${1:-2}
if [ -n "$(git stash list)" ]; then
	echo "A git stash already exists; not starting (git stash list)." >&2
	exit 2
fi
if [ -z "$(git status --porcelain -- sim)" ]; then
	echo "No changes in sim/ to compare against the last commit." >&2
	exit 2
fi
out=$(mktemp -d)
stashed=0
cleanup() {
	if [ "$stashed" = 1 ]; then
		git stash pop -q || echo "Could not put the stash back: see git stash list." >&2
		stashed=0
	fi
}
trap 'cleanup; rm -rf "$out"' EXIT
trap 'exit 130' INT TERM
for r in $(seq 1 "$rounds"); do
	git stash push -q -u -- sim || exit 1
	stashed=1
	godot --headless --path . --script res://tools/ai_bench.gd > "$out/old_$r.log" 2>&1
	cleanup
	godot --headless --path . --script res://tools/ai_bench.gd > "$out/new_$r.log" 2>&1
done
for r in $(seq 1 "$rounds"); do
	for v in old new; do
		printf "%-6s " "${v}_$r"
		awk '/^average tick/{printf "avg %s  ", $3} /^profiled average/{printf "prof %s  ", $3} /median, 99th/{printf "med %s 99th %s  ", $3, $5}
			/^  [a-z:]+ +[0-9.]+$/ && $1 != "step" {printf "%s %s  ", $1, $2}' "$out/${v}_$r.log"
		echo
	done
done

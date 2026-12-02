#!/bin/bash
# The speed steps' bench rule (docs/FIXES.md section 0): the bench on the
# last commit and on the working tree, alternating (old, new, old, new),
# and the per-part lines of each run side by side.
#
# The last commit runs from a temporary worktree (removed on exit, even
# when interrupted): nothing in this folder is stashed or touched, so
# other sessions' uncommitted work stays where it is. "New" is this
# folder as it stands, their uncommitted changes included.
#
#   tools/bench_compare.sh [rounds, default 2]
#   BENCH_SEED=8 tools/bench_compare.sh
cd "$(dirname "$0")/.." || exit 1
rounds=${1:-2}
out=$(mktemp -d)
old=$(mktemp -d)/old
git worktree add -q --detach "$old" HEAD || exit 1
cleanup() {
	git worktree remove --force "$old" 2>/dev/null
	rm -rf "$out" "$(dirname "$old")"
}
trap cleanup EXIT
trap 'exit 130' INT TERM
for r in $(seq 1 "$rounds"); do
	godot --headless --path "$old" --script res://tools/ai_bench.gd > "$out/old_$r.log" 2>&1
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

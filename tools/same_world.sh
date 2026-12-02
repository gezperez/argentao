#!/bin/bash
# The "same world" proof (docs/FIXES.md section 0): tools/same_world.gd on
# the working tree and on the last commit (run from a temporary worktree,
# removed on exit: nothing here is stashed), and a comparison. Exit 0 when
# every body matches at every checkpoint.
#
#   tools/same_world.sh
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
old=$(mktemp -d)/old
git worktree add -q --detach "$old" HEAD || exit 1
cleanup() {
	git worktree remove --force "$old" 2>/dev/null
	rm -rf "$out" "$(dirname "$old")"
}
trap cleanup EXIT
trap 'exit 130' INT TERM
SNAP_OUT="$out/new.txt" godot --headless --path . --script res://tools/same_world.gd > /dev/null 2>&1
SNAP_OUT="$out/old.txt" godot --headless --path "$old" --script res://tools/same_world.gd > /dev/null 2>&1
lines=$(wc -l < "$out/old.txt")
if [ "$lines" -gt 0 ] && cmp -s "$out/old.txt" "$out/new.txt"; then
	echo "same world: $lines body-checkpoints identical ($(tail -1 "$out/new.txt" | cut -d' ' -f1) at the end)"
	# What was proven, for tools/robot_changed.sh: the robot has nothing to
	# see in a change that leaves every body the same (kept in the git
	# folder, never committed).
	tools/sim_change_id.sh > "$(git rev-parse --git-dir)/same_world_ok"
	exit 0
fi
echo "DIFFERENT ($lines lines before, $(wc -l < "$out/new.txt") after); first differences:"
diff "$out/old.txt" "$out/new.txt" | head -10
exit 1

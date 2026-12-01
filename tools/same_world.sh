#!/bin/bash
# The "same world" proof (docs/FIXES.md section 0): tools/same_world.gd on
# the working tree, then on the last commit (the changes to sim/ stashed
# for the run), and a comparison. Exit 0 when every body matches at every
# checkpoint.
#
# The stash is always put back: on success, on failure, and when the run
# is interrupted (a trap on exit). It refuses to start when a stash already
# exists, so it never mixes its own with one left by something else.
#
#   tools/same_world.sh
cd "$(dirname "$0")/.." || exit 1
if [ -n "$(git stash list)" ]; then
	echo "A git stash already exists; not starting (git stash list)." >&2
	exit 2
fi
out=$(mktemp -d)
stashed=0
cleanup() {
	if [ "$stashed" = 1 ]; then
		git stash pop -q || echo "Could not put the stash back: see git stash list." >&2
		stashed=0
	fi
	rm -rf "$out"
}
trap cleanup EXIT
trap 'exit 130' INT TERM
SNAP_OUT="$out/new.txt" godot --headless --path . --script res://tools/same_world.gd > /dev/null 2>&1
if [ -n "$(git status --porcelain -- sim)" ]; then
	git stash push -q -u -- sim || exit 1
	stashed=1
fi
SNAP_OUT="$out/old.txt" godot --headless --path . --script res://tools/same_world.gd > /dev/null 2>&1
if [ "$stashed" = 1 ]; then
	git stash pop -q || { echo "Could not put the stash back: see git stash list." >&2; exit 1; }
	stashed=0
fi
lines=$(wc -l < "$out/old.txt")
if [ "$lines" -gt 0 ] && cmp -s "$out/old.txt" "$out/new.txt"; then
	echo "same world: $lines body-checkpoints identical ($(tail -1 "$out/new.txt" | cut -d' ' -f1) at the end)"
	# What was proven, for tools/robot_changed.sh: the robot has nothing to
	# see in a change that leaves every body the same (kept in the git folder, never
	# committed).
	tools/sim_change_id.sh > "$(git rev-parse --git-dir)/same_world_ok"
	exit 0
fi
echo "DIFFERENT ($lines lines before, $(wc -l < "$out/new.txt") after); first differences:"
diff "$out/old.txt" "$out/new.txt" | head -10
exit 1

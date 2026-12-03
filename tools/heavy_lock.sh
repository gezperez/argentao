#!/bin/bash
# One heavy run at a time on this Mac (docs/TESTING.md TS4). Source it, then
# call `heavy_lock "what this run is"`: it waits, saying whose run it waits
# for, until it holds the lock; the lock is let go when the script ends
# (also on Ctrl-C). The lock is a folder in the repository's shared git
# folder, so every worktree sees it; a lock whose owner is gone is taken over.
#
# HEAVY_LOCK=0 skips it. A script run by one that holds it (test_changed.sh
# running test_all.sh) skips it too (HEAVY_LOCK_HELD).
heavy_lock() {
	[ "$HEAVY_LOCK" = 0 ] && return 0
	[ -n "$HEAVY_LOCK_HELD" ] && return 0
	local dir
	dir="$(git rev-parse --git-common-dir)/heavy.lock"
	local label="$1" waited=0 said=""
	while ! mkdir "$dir" 2>/dev/null; do
		local pid
		pid=$(sed -n 1p "$dir/owner" 2>/dev/null)
		if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
			echo "heavy lock: its owner ($pid) is gone, taking it over."
			rm -rf "$dir"
			continue
		fi
		if [ -z "$pid" ] && [ -d "$dir" ] && [ "$waited" -ge 10 ]; then
			# Made but never filled in: a run that died between the two.
			rm -rf "$dir"
			continue
		fi
		local who
		who=$(sed -n 2p "$dir/owner" 2>/dev/null)
		if [ "$who" != "$said" ] || [ $((waited % 30)) -eq 0 ]; then
			echo "heavy lock: waiting for ${who:-another run} (pid ${pid:-?}) since ${waited}s ..."
			said=$who
		fi
		sleep 2
		waited=$((waited + 2))
	done
	printf '%s\n%s\n' "$$" "$label, $(basename "$PWD"), started $(date +%H:%M:%S)" > "$dir/owner"
	export HEAVY_LOCK_HELD=1
	HEAVY_LOCK_DIR=$dir
	trap 'rm -rf "$HEAVY_LOCK_DIR"' EXIT
	[ "$waited" -gt 0 ] && echo "heavy lock: got it after ${waited}s."
	return 0
}

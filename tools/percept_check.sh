#!/bin/bash
# The percept shadow for a long run (docs/ENGINE.md E7a e1a): WARM ticks of the bench world, SEED, then GDScript's Senses.look against the
# C++ rows. Fails (exit 1) when either output is empty, so an empty compare can never pass as "0 differ".
#   WARM=2400 SEED=11 tools/percept_check.sh
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
OUT="$out" WARM="${WARM:-600}" SEED="${SEED:-7}" godot --headless --path . --script res://tools/percept_dump.gd > "$out/gd.log" 2>&1 < /dev/null
engine/build/percept_shadow . "$out" > "$out/cpp.txt" 2> "$out/err.txt"
if [ ! -s "$out/percepts.txt" ] || [ ! -s "$out/cpp.txt" ]; then
	echo "percept check: an output is empty (GDScript $(wc -l < "$out/percepts.txt" 2>/dev/null || echo 0) lines, C++ $(wc -l < "$out/cpp.txt") lines): $(cat "$out/err.txt")"
	exit 1
fi
if cmp -s "$out/cpp.txt" "$out/percepts.txt"; then
	echo "percept check (WARM=${WARM:-600} SEED=${SEED:-7}): $(wc -l < "$out/percepts.txt" | tr -d ' ') adventurers, $(grep -c 'foes [0-9]' "$out/percepts.txt") with foes, $(grep -c 'prey [0-9]' "$out/percepts.txt") with prey: 0 differ"
	rm -rf "$out"
else
	echo "percept check: differs:"; diff "$out/cpp.txt" "$out/percepts.txt" | head -6; exit 1
fi

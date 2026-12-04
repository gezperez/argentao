#!/bin/bash
# The big recording of docs/ENGINE.md 4.4: the bench world (seed 7, 600
# adventurers, as tools/dump_run.gd builds it) for 2,400 ticks, every blow,
# cast, creature decision... written by sim/recorder.gd in one run, into one
# file per family (blows, creatures, adventurers, groups). Not committed
# (size): written to export/recording/, with the commit it was made from,
# the seed, the tick count and each file's SHA-256 in blows.meta, so anyone
# can regenerate it. The small committed ones (tests/data/e4_small.rec,
# e5_small.rec, ...) are made by tools/record_small.gd.
#
#   tools/record_e4.sh           (writes, then replays each with engine/build/replay when it exists)
cd "$(dirname "$0")/.." || exit 1
out=export/recording
mkdir -p "$out"
ticks=${TICKS:-2400}
rm -f "$out"/*.rec
DUMP_OUT="$out/dump.txt" RECORD_OUT="$out" TICKS=$ticks godot --headless --path . --script res://tools/dump_run.gd > /dev/null 2>&1
{
	echo "commit $(git rev-parse HEAD)"
	echo "seed 7"
	echo "ticks $ticks"
	for f in blows creatures adventurers groups; do
		echo "$f lines $(wc -l < "$out/$f.rec" | tr -d ' ') bytes $(wc -c < "$out/$f.rec" | tr -d ' ') sha256 $(shasum -a 256 "$out/$f.rec" | cut -d' ' -f1)"
	done
} > "$out/blows.meta"
cat "$out/blows.meta"
if [ -x engine/build/replay ]; then
	for f in blows creatures adventurers groups; do
		echo "== $f"
		engine/build/replay . "$out/$f.rec" | tail -2
	done
fi

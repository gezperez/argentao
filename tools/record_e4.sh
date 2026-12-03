#!/bin/bash
# The big recording of docs/ENGINE.md 4.4: the bench world (seed 7, 600
# adventurers, as tools/dump_run.gd builds it) for 2,400 ticks, every blow
# written by sim/recorder.gd. Not committed (size): written to
# export/recording/, with the commit it was made from, the seed, the tick
# count and its SHA-256 in blows.meta, so anyone can regenerate it. The small
# committed one (tests/data/e4_small.rec) is made by tools/record_small.gd.
#
#   tools/record_e4.sh           (writes, then replays with engine/build/replay when it exists)
cd "$(dirname "$0")/.." || exit 1
out=export/recording
mkdir -p "$out"
ticks=${TICKS:-2400}
DUMP_OUT="$out/dump.txt" RECORD_OUT="$out/blows.rec" TICKS=$ticks godot --headless --path . --script res://tools/dump_run.gd > /dev/null 2>&1
sha=$(shasum -a 256 "$out/blows.rec" | cut -d' ' -f1)
cat > "$out/blows.meta" << EOF
commit $(git rev-parse HEAD)
seed 7
ticks $ticks
lines $(wc -l < "$out/blows.rec" | tr -d ' ')
bytes $(wc -c < "$out/blows.rec" | tr -d ' ')
sha256 $sha
EOF
cat "$out/blows.meta"
if [ -x engine/build/replay ]; then
	engine/build/replay . "$out/blows.rec"
fi

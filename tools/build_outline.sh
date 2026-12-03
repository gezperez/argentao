#!/bin/bash
# Builds sim/outline_table.gd (docs/SPEED.md S7): four shards of real duels
# at once, then the merge. About ten minutes. Build again whenever combat
# numbers change (test_outline_table says when).
cd "$(dirname "$0")/.." || exit 1
shards=${1:-4}
rm -f "$HOME/Library/Application Support/Godot/app_userdata/IridiumAO"/outline_part_*.json
pids=()
for i in $(seq 0 $((shards - 1))); do
	OUTLINE_SHARD=$i OUTLINE_SHARDS=$shards godot --headless --path . --script res://tools/build_outline.gd 2>&1 | grep -E 'shard|ERROR' &
	pids+=($!)
done
for p in "${pids[@]}"; do wait "$p"; done
OUTLINE_MERGE=1 godot --headless --path . --script res://tools/build_outline.gd 2>&1 | grep -E 'merged|ERROR'

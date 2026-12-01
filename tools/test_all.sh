#!/bin/bash
# The whole rule suite as five headless Godot processes at once (about 35 s
# instead of two minutes): each slow test alone, the rest in two halves.
# Prints each part's summary and its failures; exits 1 if any part failed.
#
#   tools/test_all.sh
#
# For one group or test while working, run tests/run_tests.gd with TESTS
# (see its header): TESTS=ai godot --headless --path . --script res://tests/run_tests.gd
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
start=$(date +%s)
parts=("slow 1/3" "slow 2/3" "slow 3/3" "quick 1/2" "quick 2/2")
pids=()
for i in "${!parts[@]}"; do
	set -- ${parts[$i]}
	TESTS=$1 TEST_SHARD=$2 godot --headless --path . --script res://tests/run_tests.gd > "$out/$i.log" 2>&1 &
	pids+=($!)
done
status=0
for i in "${!parts[@]}"; do
	wait "${pids[$i]}" || status=1
	echo "${parts[$i]}: $(tail -1 "$out/$i.log")"
	grep -E "^FAIL|assertion failed|SCRIPT ERROR|Parse Error" "$out/$i.log" | sed 's/^/    /'
done
echo "all parts done in $(( $(date +%s) - start )) s"
rm -rf "$out"
exit $status

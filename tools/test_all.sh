#!/bin/bash
# The whole rule suite as seven headless Godot processes at once (about 40 s
# instead of three minutes): each slow test alone, the rest in two halves.
# Prints each part's summary and its failures; exits 1 if any part failed.
#
#   tools/test_all.sh
#
# For one group or test while working, run tests/run_tests.gd with TESTS
# (see its header): TESTS=ai godot --headless --path . --script res://tests/run_tests.gd
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
start=$(date +%s)
parts=("slow 1/5" "slow 2/5" "slow 3/5" "slow 4/5" "slow 5/5" "quick 1/2" "quick 2/2")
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
native=$(tools/native_test.sh 2>&1) || status=1
echo "native: $(echo "$native" | tr '\n' ' ' | sed 's/native: //g')"
echo "all parts done in $(( $(date +%s) - start )) s"
rm -rf "$out"
exit $status

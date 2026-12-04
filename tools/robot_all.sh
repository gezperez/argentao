#!/bin/bash
# The play-test robot, several windows at once (each with its own save,
# settings and screenshots: PLAYTEST_ID). Prints each window's summary and
# failures; exits 1 if any failed. Four windows at most at a time (five made
# a busy Mac stutter). In a shared run the frame-rate check is only a note.
#
#   tools/robot_all.sh             one full run, split by flow over four windows
#                                  (about two minutes: the longest flow)
#   tools/robot_all.sh 3           three copies of the whole run, side by side
#   PLAYTEST_ONLY=teams,busy tools/robot_all.sh  those, spread over up to four
#                                  windows (each window makes its own character)
#   PLAYTEST_ONLY=teams tools/robot_all.sh 4     four copies of one section
cd "$(dirname "$0")/.." || exit 1
. tools/heavy_lock.sh
heavy_lock "the robot"
# A fresh worktree has not imported the art yet (the robot would see no
# textures): import once.
if [ ! -d .godot/imported ]; then
	echo "First run in this folder: importing the project (once)."
	godot --headless --path . --import > /dev/null 2>&1
fi
jobs=()
if [ -z "$1" ] && [ -z "$PLAYTEST_ONLY" ]; then
	# One full run: every section is in one of these flows.
	jobs=("warrior" "busy" "cleric,gladiator" "hunter")
elif [ -z "$1" ]; then
	# Named flows and sections, dealt over up to four windows in turn.
	IFS=',' read -ra names <<< "$PLAYTEST_ONLY"
	for k in "${!names[@]}"; do
		j=$((k % 4))
		jobs[$j]="${jobs[$j]:+${jobs[$j]},}${names[$k]}"
	done
else
	for i in $(seq 1 "${1:-4}"); do
		jobs+=("$PLAYTEST_ONLY")
	done
fi
out=$(mktemp -d)
start=$(date +%s)
pids=()
for i in "${!jobs[@]}"; do
	PLAYTEST_ID="r$((i + 1))" PLAYTEST_ONLY="${jobs[$i]}" godot --path . --script res://tools/playtest.gd > "$out/$i.log" 2>&1 &
	pids+=($!)
done
trap 'kill "${pids[@]}" 2>/dev/null; echo "stopped; logs kept in $out"; for f in "$out"/*.log; do echo "$f: $(grep -E "^-- " "$f" | tail -1)"; done; exit 130' INT TERM
status=0
for i in "${!jobs[@]}"; do
	wait "${pids[$i]}" || status=1
	summary=$(grep -E "checks passed" "$out/$i.log" | tail -1)
	echo "window $((i + 1)) (${jobs[$i]:-full run}): ${summary:-no summary (crashed?)}"
	grep -E "^   FAIL|^   STUCK|SCRIPT ERROR|Parse Error" "$out/$i.log" | sed 's/^/    /'
	[ -z "$summary" ] && status=1
	# A failed or stuck check fails the run too (a stuck window quits cleanly).
	echo "$summary" | grep -qE ' [1-9][0-9]* failed' && status=1
done
# The online play-test (a server in the process, the real screens), after the
# others so it has the machine to itself; only in a full run.
if [ -z "$1" ] && [ -z "$PLAYTEST_ONLY" ]; then
	godot --path . --script res://tools/online_robot.gd > "$out/online.log" 2>&1
	summary=$(grep -E "checks passed" "$out/online.log" | tail -1)
	echo "online play-test: ${summary:-no summary (crashed?)}"
	grep -E "^   FAIL|SCRIPT ERROR|Parse Error" "$out/online.log" | sed 's/^/    /'
	[ -z "$summary" ] && status=1
	echo "$summary" | grep -qE ' [1-9][0-9]* failed' && status=1
fi
echo "${#jobs[@]} windows done in $(( $(date +%s) - start )) s"
if [ $status -eq 0 ]; then rm -rf "$out"; else echo "full logs kept in $out"; fi
exit $status

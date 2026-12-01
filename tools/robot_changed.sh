#!/bin/bash
# The robot sections a change can affect, and only those. Reads the files
# changed against the last commit (or the commit given) and maps them to
# flows and sections of tools/playtest.gd; anything that touches everything
# (the world, the data, the view, the robot itself, maps, art) means the
# full run. Then runs them with tools/robot_all.sh (runs: default 1).
#
#   tools/robot_changed.sh              against HEAD, one run
#   tools/robot_changed.sh HEAD~1 2     against an older commit, two runs
#   ROBOT_DRY=1 tools/robot_changed.sh  only say what it would run
#
# Nothing runs when the change is only in sim/ and tools/same_world.sh
# proved that exact change leaves every body the same (a speed step): the
# robot would see the same game. One run is split over four windows.
#
# Gathering and crafting are not in the normal run (flows "wood" and
# "smithing"); they run here when the changed lines mention them.
cd "$(dirname "$0")/.." || exit 1
base=${1:-HEAD}
runs=${2:-1}
files=$( (git diff --name-only "$base"; git ls-files --others --exclude-standard) | sort -u)
# ROBOT_FILES="a b c" judges those files instead (to try the mapping).
[ -n "$ROBOT_FILES" ] && files=$ROBOT_FILES
pick=""
full=0
only_sim=1
add() { case ",$pick," in *",$1,"*) ;; *) pick="${pick:+$pick,}$1" ;; esac; }
for f in $files; do
	case "$f" in
		tests/*|docs/*|*.md|tools/*|*.uid|*.import|sim/*) ;;
		*) only_sim=0 ;;
	esac
	case "$f" in
		tests/*|docs/*|*.md|tools/test_all.sh|tools/same_world.*|tools/bench_compare.sh|tools/ai_bench.gd|tools/robot_*.sh) ;;
		sim/ai/group.gd|sim/ai/actions/follow_slot.gd|sim/ai/actions/follow_out.gd|sim/ai/actions/stay.gd|sim/ai/actions/hold_here.gd|sim/ai/actions/guard.gd|sim/ai/actions/invite.gd)
			add teams; add team_invite; add team_panel ;;
		sim/combat.gd|sim/ai/actions/fight.gd|sim/ai/actions/creature_*.gd|sim/ai/actions/ability*.gd|sim/ai/creature_inputs.gd)
			add spells_and_melee; add warrior; add gladiator ;;
		sim/events.gd|sim/sessions.gd|sim/adventurers.gd)
			add busy ;;
		sim/ai/*)
			add busy; add teams; add team_invite; add team_panel ;;
		*.uid|*.import) ;;
		*)
			full=1 ;;
	esac
done
# Changed lines about gathering or crafting (that code lives in the world,
# the data and the view, which every change touches).
craft=""
if [ -z "$ROBOT_FILES" ] && { git diff -U0 "$base" -- sim view | grep -E '^[+-]' | grep -vE '^(\+\+\+|---) '; git ls-files --others --exclude-standard -- sim view | xargs cat 2>/dev/null; } |
		grep -qiE 'carpent|forge|woodcut|mining|gather|hatchet|pickaxe|iron_ore|"ore"'; then
	craft="wood,smithing"
fi
[ -n "$ROBOT_CRAFT" ] && craft="wood,smithing"
proven=$(cat "$(git rev-parse --git-dir)/same_world_ok" 2>/dev/null)
if [ -z "$ROBOT_FILES" ] && [ "$only_sim" = 1 ] && [ -n "$proven" ] && [ "$proven" = "$(tools/sim_change_id.sh)" ]; then
	echo "tools/same_world.sh proved this sim/ change leaves every body the same: nothing for the robot to see."
	exit 0
fi
# One run is split over four windows; more runs are copies side by side.
[ "$runs" = 1 ] && runs=""
if [ "$full" = 1 ]; then
	echo "Changed files touch everything: the full robot, ${runs:-1} run(s)${craft:+, then $craft}."
	[ -n "$ROBOT_DRY" ] && exit 0
	tools/robot_all.sh $runs || status=1
	if [ -n "$craft" ]; then
		echo "The change mentions gathering or crafting: also $craft."
		PLAYTEST_ONLY="$craft" tools/robot_all.sh $runs || status=1
	fi
	exit ${status:-0}
elif [ -z "$pick" ]; then
	echo "No change the robot can see (only tests, docs or tools): nothing to run."
else
	echo "Robot sections for this change: $pick${craft:+,$craft} (${runs:-1} run(s))."
	[ -n "$ROBOT_DRY" ] && exit 0
	[ -n "$craft" ] && pick="$pick,$craft"
	PLAYTEST_ONLY="$pick" tools/robot_all.sh $runs
fi

#!/bin/bash
# The tests a change needs, and only those (docs/TESTING.md). Reads the files
# changed against the last commit (or the commit given) and maps them to test
# groups; anything it does not know means the full suite.
#
#   tools/test_changed.sh              against HEAD
#   tools/test_changed.sh HEAD~1       against an older commit
#   TEST_DRY=1 tools/test_changed.sh   only say what it would run
#   TEST_FILES="a b" tools/test_changed.sh   judge those files instead
#
# sim/, content/, maps/, the test base and project.godot: the full suite.
# server/ and sim/link/: the groups link net server players accounts
# hardening forged update zones password standings, then the online robot.
# view/: the groups link client update (then tools/robot_changed.sh for the
# screen). engine/ and native/: tools/native_test.sh and the native group.
# A test file: its own group. Docs, tools and art that no test reads: nothing.
cd "$(dirname "$0")/.." || exit 1
base=${1:-HEAD}
files=$( (git diff --name-only "$base"; git ls-files --others --exclude-standard) | sort -u)
[ -n "$TEST_FILES" ] && files=$TEST_FILES
groups=""
full=0
online=0
native=0
why=""
add() { case " $groups " in *" $1 "*) ;; *) groups="${groups:+$groups }$1" ;; esac; }
note() { why="$why
  $1"; }
# The group of a tests/test_*.gd file, read from run_tests.gd.
group_of() {
	sed -n "s|^[[:space:]]*\"\([a-z_]*\)\": \"res://$1\",.*|\1|p" tests/run_tests.gd
}
for f in $files; do
	case "$f" in
		server/*|sim/link/*)
			for g in link net server players accounts hardening forged update zones password standings social trade; do add $g; done
			online=1; note "$f: the server or the link" ;;
		tests/base.gd|tests/run_tests.gd|project.godot|sim/*|content/*|maps/*)
			full=1; note "$f: the rules or the test base" ;;
		view/*|scenes/*)
			for g in link client update; do add $g; done; note "$f: the screen (then tools/robot_changed.sh)" ;;
		engine/*|native/*|tools/native_test.sh|tools/build_native.sh)
			native=1; add native; note "$f: the native port" ;;
		tools/build_client.sh|tools/make_icon.py|version.json|export_presets.cfg|deploy/*|Dockerfile)
			add client; add update; note "$f: the client build or the server's files" ;;
		tests/test_*.gd)
			g=$(group_of "$f")
			if [ -n "$g" ]; then add "$g"; note "$f: its own group"; else full=1; note "$f: not in run_tests.gd"; fi ;;
		docs/*|*.md|*.uid|*.import|.gitignore) ;;
		tools/*|assets/*) ;;
		*) full=1; note "$f: not known" ;;
	esac
done
echo "Changed: $(echo $files | wc -w | tr -d ' ') file(s).$why"
if [ "$full" = 1 ]; then
	echo "Run: the full suite (tools/test_all.sh)."
elif [ -z "$groups" ]; then
	echo "Run: nothing (only docs, tools or art no test reads)."
else
	echo "Run: groups $groups$([ $online = 1 ] && echo ', then the online robot')."
fi
[ -n "$TEST_DRY" ] && exit 0
status=0
if [ "$full" = 1 ]; then
	tools/test_all.sh || status=1
elif [ -n "$groups" ]; then
	list=${groups// /,}
	out=$(TESTS=$list godot --headless --path . --script res://tests/run_tests.gd 2>&1)
	rc=$?
	echo "$out" | grep -E "^FAIL|assertion failed|SCRIPT ERROR|Parse Error"
	echo "groups: $(echo "$out" | grep -E "checks," | tail -1 | grep . || echo "$out" | tail -1)"
	[ $rc -ne 0 ] && status=1
	if [ $native = 1 ]; then tools/native_test.sh || status=1; fi
	if [ $online = 1 ]; then
		. tools/heavy_lock.sh
		heavy_lock "the online robot"
		log=$(godot --path . --script res://tools/online_robot.gd 2>&1)
		summary=$(echo "$log" | grep -E "checks passed" | tail -1)
		echo "online play-test: ${summary:-no summary (crashed?)}"
		echo "$log" | grep -E "^   FAIL|SCRIPT ERROR|Parse Error" | sed 's/^/    /'
		[ -z "$summary" ] && status=1
		echo "$summary" | grep -qE ' [1-9][0-9]* failed' && status=1
	fi
fi
exit $status

extends SceneTree
## The rule tests, headless and fast. One file per group (tests/test_*.gd,
## each listing its tests in TESTS), helpers in tests/base.gd.
##
##   godot --headless --path . --script res://tests/run_tests.gd
##
## TESTS chooses what runs, by group or test name, separated by commas:
##   TESTS=ai              one group
##   TESTS=ai,items        several
##   TESTS=test_teams      one test
##   TESTS=quick           everything but the slow ones (SLOW)
##   TESTS=slow            only the slow ones
## Empty: everything except OPTIONAL. Each test prints its time. Exit code 1
## when a check failed.
##
## TEST_SHARD=k/n runs only the k-th (1 to n) of n shares of the chosen
## tests: tools/test_all.sh runs the whole suite as several shards at once.
## With TEST_TIMES=<file of "test seconds" lines> the shares are dealt by
## those times, longest first; without it every n-th test. TEST_TIMES_OUT=<file>
## gets this process's times.

const GROUPS := {
	"combat": "res://tests/test_combat.gd",
	"items": "res://tests/test_items.gd",
	"world": "res://tests/test_world.gd",
	"factions": "res://tests/test_factions.gd",
	"people": "res://tests/test_people.gd",
	"ai": "res://tests/test_ai.gd",
	"save": "res://tests/test_save.gd",
	"data": "res://tests/test_data.gd",
	"town": "res://tests/test_town.gd",
	"classes": "res://tests/test_class_table.gd",
	"props": "res://tests/test_props.gd",
	"link": "res://tests/test_link.gd",
	"players": "res://tests/test_players.gd",
	"native": "res://tests/test_native.gd",
	"accounts": "res://tests/test_accounts.gd",
	"net": "res://tests/test_net.gd",
	"wire2_client": "res://tests/test_wire2_client.gd",
	"server": "res://tests/test_server.gd",
	"hardening": "res://tests/test_hardening.gd",
	"forged": "res://tests/test_forged.gd",
	"zones": "res://tests/test_zones.gd",
	"social": "res://tests/test_social.gd",
	"trade": "res://tests/test_trade.gd",
	"client": "res://tests/test_client.gd",
	"update": "res://tests/test_update.gd",
	"changed": "res://tests/test_changed.gd",
	"password": "res://tests/test_password.gd",
	"standings": "res://tests/test_standings.gd",
	"ladder": "res://tests/test_ladder.gd",
}
## Tests that build the whole world and run it for thousands of ticks:
## most of the full run's time. Left out of TESTS=quick.
const SLOW: Array[String] = ["test_sessions", "test_adventurers", "test_persistent_world", "test_save_busy_world", "test_save_old_and_odd", "test_save_old_and_odd_rest", "test_far_fairness", "test_far_progress", "test_dormant_same", "test_signal_stop_and_restart"]
## Slow tests left out of every run but by name (owner, 2026-11-30):
## TESTS=test_gathering.
const OPTIONAL: Array[String] = ["test_gathering", "test_outline_same_lives"]


func _init() -> void:
	var asked: Array = []
	for raw in OS.get_environment("TESTS").split(",", false):
		asked.append(raw.strip_edges())
	var checks := 0
	var failures := 0
	var ran := 0
	var start: int = Time.get_ticks_msec()
	var shard: PackedStringArray = OS.get_environment("TEST_SHARD").split("/", false)
	var shard_k: int = int(shard[0]) - 1 if shard.size() == 2 else 0
	var shard_n: int = maxi(1, int(shard[1])) if shard.size() == 2 else 1
	# Every chosen test, in order: [group, file, name].
	var entries: Array = []
	var files: Array = []
	for group in GROUPS:
		var file = load(GROUPS[group]).new()
		files.append(file)
		for t in file.TESTS:
			if _wanted(t, group, asked):
				entries.append([group, file, t])
	var mine: Dictionary = _my_share(entries, shard_k, shard_n)
	var times: Dictionary = {}
	for i in range(entries.size()):
		if not mine.has(i):
			continue
		var file = entries[i][1]
		var t: String = entries[i][2]
		var before: int = file._failures
		var t0: int = Time.get_ticks_msec()
		file.call(t)
		ran += 1
		var secs: float = (Time.get_ticks_msec() - t0) / 1000.0
		times[t] = secs
		print(("PASS  " if file._failures == before else "FAIL  ") + t + "  (%.1f s)" % secs)
	for file in files:
		checks += file._checks
		failures += file._failures
	_write_times(times)
	for name in asked:
		if not GROUPS.has(name) and not name in ["quick", "slow"] and not _exists(name):
			print("TESTS: no group or test called '%s'. Groups: %s, quick, slow" % [name, ", ".join(GROUPS.keys())])
			failures += 1
	print("%d checks, %d failures (%d tests, %.0f s)" % [checks, failures, ran, (Time.get_ticks_msec() - start) / 1000.0])
	quit(1 if failures > 0 else 0)


## The indexes of `entries` this shard runs. Without TEST_TIMES (a file of
## "test seconds" lines, written by earlier runs): every n-th. With it: the
## tests dealt out longest first, each to the shard with the least time so
## far, so every shard ends about together (docs/TESTING.md TS3). Every
## process of a run reads the same file, so they all agree on the deal.
func _my_share(entries: Array, k: int, n: int) -> Dictionary:
	var mine := {}
	if n <= 1:
		for i in range(entries.size()):
			mine[i] = true
		return mine
	var path: String = OS.get_environment("TEST_TIMES")
	if path == "":
		for i in range(entries.size()):
			if i % n == k:
				mine[i] = true
		return mine
	var known := _read_times(path)
	var cost: Array = []
	for i in range(entries.size()):
		var name: String = entries[i][2]
		# Never timed: a slow one is guessed long, the rest short.
		cost.append(float(known[name]) if known.has(name) else (20.0 if name in SLOW else 1.0))
	var order: Array = range(entries.size())
	order.sort_custom(func(a, b): return cost[a] > cost[b] or (cost[a] == cost[b] and a < b))
	var load_of: Array = []
	load_of.resize(n)
	load_of.fill(0.0)
	for i in order:
		var least := 0
		for j in range(1, n):
			if load_of[j] < load_of[least]:
				least = j
		load_of[least] += cost[i]
		if least == k:
			mine[i] = true
	return mine


func _read_times(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var parts: PackedStringArray = f.get_line().split(" ", false)
		if parts.size() == 2 and parts[1].is_valid_float():
			out[parts[0]] = parts[1].to_float()
	return out


## TEST_TIMES_OUT: where this process writes "test seconds" lines (not
## committed; tools/test_all.sh merges them into its store).
func _write_times(times: Dictionary) -> void:
	var path: String = OS.get_environment("TEST_TIMES_OUT")
	if path == "" or times.is_empty():
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	for name in times:
		f.store_line("%s %.2f" % [name, times[name]])


func _wanted(t: String, group: String, asked: Array) -> bool:
	if asked.is_empty():
		return not t in OPTIONAL
	if t in asked or group in asked:
		return true
	if "quick" in asked:
		return not t in SLOW and not t in OPTIONAL
	if "slow" in asked:
		return t in SLOW
	return false


func _exists(name: String) -> bool:
	for group in GROUPS:
		if name in load(GROUPS[group]).new().TESTS:
			return true
	return false

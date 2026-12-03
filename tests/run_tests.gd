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
## TEST_SHARD=k/n runs only every n-th of the chosen tests, from the k-th
## (1 to n): tools/test_all.sh runs the whole suite as several shards at
## once, about four times faster than one process.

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
	"server": "res://tests/test_server.gd",
	"hardening": "res://tests/test_hardening.gd",
	"forged": "res://tests/test_forged.gd",
	"zones": "res://tests/test_zones.gd",
	"client": "res://tests/test_client.gd",
	"update": "res://tests/test_update.gd",
	"changed": "res://tests/test_changed.gd",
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
	var index := 0
	for group in GROUPS:
		var file = load(GROUPS[group]).new()
		for t in file.TESTS:
			if not _wanted(t, group, asked):
				continue
			index += 1
			if (index - 1) % shard_n != shard_k:
				continue
			var before: int = file._failures
			var t0: int = Time.get_ticks_msec()
			file.call(t)
			ran += 1
			print(("PASS  " if file._failures == before else "FAIL  ") + t + "  (%.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0))
		checks += file._checks
		failures += file._failures
	for name in asked:
		if not GROUPS.has(name) and not name in ["quick", "slow"] and not _exists(name):
			print("TESTS: no group or test called '%s'. Groups: %s, quick, slow" % [name, ", ".join(GROUPS.keys())])
			failures += 1
	print("%d checks, %d failures (%d tests, %.0f s)" % [checks, failures, ran, (Time.get_ticks_msec() - start) / 1000.0])
	quit(1 if failures > 0 else 0)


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

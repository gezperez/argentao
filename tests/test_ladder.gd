extends "res://tests/base.gd"
## The overload ladder's sim side (docs/SCALE.md 18.12): its level is an input (`World.set_ladder`), logged by the recorder, and
## replays; level 0 is the rules as they were; a zone with a player never uses it.

const Dump = preload("res://sim/dump.gd")
const Recorder = preload("res://sim/recorder.gd")

const TESTS: Array[String] = [
	"test_ladder_zero_is_unchanged",
	"test_ladder_replay",
	"test_ladder_leaves_player_zones_alone",
	"test_ladder_env_clock_saves",
]

## The levels the scripted profile runs: tick -> level.
const PROFILE := {100: 1, 200: 2, 300: 3, 500: 0}


func _digest(w) -> int:
	return hash("\n".join(Dump.tick_lines(w)))


## Runs `ticks` of a shipped world; `levels` (tick -> level) are set before that tick's step. Returns the digests every 20th tick.
func _run(w, ticks: int, levels: Dictionary) -> Array:
	var out: Array = []
	for i in range(ticks):
		if levels.has(w.tick):
			w.set_ladder(int(levels[w.tick]))
		w.events.clear()
		w.step()
		if w.tick % 20 == 0:
			out.append(_digest(w))
	return out


func test_ladder_zero_is_unchanged() -> void:
	var a = shipped_world()
	var b = shipped_world()
	var da: Array = _run(a, 400, {})
	# Level 0 asked for over and over is no change at all.
	var zeros := {}
	for t in range(0, 400, 7):
		zeros[t] = 0
	var db: Array = _run(b, 400, zeros)
	check(da == db, "level 0 leaves the world as it was")
	check(not "env_last" in str(a.save_state()["zones"]) if a.save_state().has("zones") else true, "and no ladder clock in the save")


func test_ladder_replay() -> void:
	var a = shipped_world()
	Recorder.clear()
	Recorder.on = true
	var da: Array = _run(a, 700, PROFILE)
	Recorder.on = false
	var lines: PackedStringArray = Recorder.lines.duplicate()
	Recorder.clear()
	# What the recording says of the ladder, and nothing else, drives the second world.
	var seen := {}
	var k_line := false
	for line in lines:
		if line.begins_with("ladder|k|"):
			k_line = true
			var k: Dictionary = JSON.parse_string(line.substr(9))
			check(k.has("ladder_amb_1") and k.has("ladder_scap_3") and k.has("ladder_envp_3") and int(k["ladder_envp_3"]) == 10, "the table is written flat, for the Engine line's constants check")
		elif line.begins_with("ladder|"):
			var f: PackedStringArray = line.split("|")
			seen[int(f[1])] = int(f[2])
	check(k_line and seen == PROFILE, "every level change is a line, in the recording's own words: %s" % str(seen))
	var b = shipped_world()
	var db: Array = _run(b, 700, seen)
	check(da == db, "a world driven by the recorded lines is the same world, every 20th tick")
	# The ladder is not a decoration: a world that never used it differs.
	var c = shipped_world()
	var dc: Array = _run(c, 700, {})
	check(da != dc, "the ladder changes what the far zones do")
	var zc := 0
	for line in lines:
		if line.begins_with("zclock|") and line.contains("\"amb\""):
			zc += 1
			var f: PackedStringArray = line.split("|", true, 3)
			var inp: Dictionary = JSON.parse_string(f[2])
			var out: Dictionary = JSON.parse_string(f[3])
			if bool(inp["player"]):
				check(int(inp["amb"]) == 1 and int(inp["scap"]) == 8 and int(inp["envp"]) == 1, "a zone with a player has the plain row")
			check(out.has("searches") and out.has("env_n") and int(out["searches"]) == int(inp["scap"]), "the outputs carry the searches and the sweep")
	check(zc > 0, "the zone clock lines carry the ladder's inputs while it is on (%d)" % zc)


func test_ladder_leaves_player_zones_alone() -> void:
	var w = shipped_world()
	var home: String = w.map.name
	var far := ""
	w.set_ladder(3)
	w.events.clear()
	w.step()
	for z in w.zones:
		if z != home and int(w.zones[z].get("tier", 0)) == 1 and w._amb.has(z):
			far = z
			break
	check(far != "", "there is a far zone that ran, with nobody in it")
	check(int(w._amb.get(home, 1)) == 1, "the player's zone keeps its decisions")
	w._use_zone(home)
	check(w.decision_steps() == Data.DECISION_TICKS, "decision_steps in the player's zone is the plain one")
	if w.zones[far].get("tier", 0) != 2 and w._amb.has(far):
		check(int(w._amb[far]) == 4, "a far zone with nobody in it decides a quarter as often at level 3")
	# The ground sweep: a pile in the player's zone goes at its second, one in a far zone at the next 10-second boundary.
	var tps: int = w.TICKS_PER_SECOND
	var mine_at: Vector2i = w.player.pos + Vector2i(1, 1)
	w._use_zone(home)
	w.ground[mine_at] = {"items": {}, "gold": 3, "expires": w.tick + tps}
	var cleared_far := -1
	var cleared_home := -1
	w._use_zone(far)
	var far_at: Vector2i = w.map.spawn
	w.ground[far_at] = {"items": {}, "gold": 3, "expires": w.tick + tps}
	w._use_zone(home)
	var t0: int = w.tick
	for i in range(25 * tps):
		w.events.clear()
		w.step()
		if cleared_home < 0 and not w.zones[home]["ground"].has(mine_at):
			cleared_home = w.tick - t0
		if cleared_far < 0 and w.zones[far].get("tier", 0) != 2 and not w.zones[far]["ground"].has(far_at):
			cleared_far = w.tick - t0
	check(cleared_home >= 0 and cleared_home <= 3 * tps, "the player's zone sweeps on time (%d ticks)" % cleared_home)
	if w.zones[far].get("tier", 0) != 2:
		check(cleared_far > cleared_home and cleared_far <= 20 * tps, "a far zone's pile goes at the next 10-second boundary (%d ticks)" % cleared_far)


func test_ladder_env_clock_saves() -> void:
	var a = shipped_world()
	_run(a, 330, {0: 3})
	var text: String = JSON.stringify(a.save_state())
	var has := false
	for z in a.zones:
		if a.zones[z].has("env_last"):
			has = true
	check(has, "a zone that swept on the slow clock has its own clock")
	var b = shipped_world()
	check(b.load_state(JSON.parse_string(text)), "the state loads")
	var same := true
	for z in a.zones:
		if a.zones[z].get("env_last", -1) != b.zones[z].get("env_last", -1):
			same = false
	check(same, "the clocks come back as they were")
	# And the two go on the same: the loaded one told the same level.
	b.set_ladder(3)
	var da: Array = _run(a, 200, {})
	var db: Array = _run(b, 200, {})
	check(da == db, "a world saved and loaded mid-ladder runs on exactly as the one that did not stop")

extends SceneTree
## The decision shadow (docs/ENGINE.md E6g): the bench world (seed 7, 600 adventurers, as tools/dump_run.gd builds it) runs in GDScript;
## each tick of the adventurers sampled is handed whole to the C++ assembly (reflexes, logout, decision, action, task list) through
## the extension, which must come out with the same body, the same calls of the world in the same order, and the same dice.
## Prints what it saw by kind and every difference.
##   WARM    ticks run first, not checked (a later save of the world: the rare kinds, the town trips and logouts, come later). Default 0.
##   TICKS   ticks checked. Default 2400.
##   EVERY   every Nth adventurer (by id) is checked; 1 = all. Default 4.
##   OUT     a file to write the lines to as well (tools replay it: engine/build/replay . <file>), for debugging a difference.
##   SHOW    how many differences to print. Default 8.
##   godot --headless --path . --script res://tools/decision_shadow.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Recorder = preload("res://sim/recorder.gd")


func _env(name: String, fallback: int) -> int:
	return int(OS.get_environment(name)) if OS.get_environment(name) != "" else fallback


func _init() -> void:
	if not ClassDB.class_exists("ArgentaoThink"):
		print("shadow: the extension is not loaded (tools/build_native.sh)")
		quit(2)
		return
	var shadow = ClassDB.instantiate("ArgentaoThink")
	if not shadow.load(ProjectSettings.globalize_path("res://")):
		print("shadow: the content tables did not load")
		quit(2)
		return
	var bad_k: String = shadow.act_consts(Recorder.act_k())
	if bad_k != "":
		print("shadow: the constant %s of the actions differs between the engines" % bad_k)
		quit(1)
		return
	var warm: int = _env("WARM", 0)
	var ticks: int = _env("TICKS", 2400)
	var every: int = _env("EVERY", 4)
	var show: int = _env("SHOW", 8)
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	var w = World.new(7, first)
	w.sessions = true
	w.online_peak = 600
	w.hour = 20.0
	w.spawn_player(first.spawn, "warrior")
	w.populate()
	for name in index["maps"]:
		if name != index["start"]:
			w.add_zone(MapLoader.load_file("res://maps/%s.json" % name))
	w.start_sessions()
	var t0: int = Time.get_ticks_msec()
	for i in range(warm):
		w.events.clear()
		w.step()
	if warm > 0:
		print("shadow: %d ticks of warm-up in %.1f s" % [warm, (Time.get_ticks_msec() - t0) / 1000.0])
	var out = null
	if OS.get_environment("OUT") != "":
		out = FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	Recorder.on = true
	Recorder.think_every = every
	Recorder.clear()
	var lines_n := 0
	var bad := 0
	t0 = Time.get_ticks_msec()
	for i in range(ticks):
		w.events.clear()
		w.step()
		for line in Recorder.lines:
			if not line.begins_with("think|"):
				continue
			lines_n += 1
			if out != null:
				out.store_line(line)
			var err: String = shadow.check(line)
			if err != "":
				bad += 1
				if bad <= show:
					print("shadow: tick %d: %s" % [w.tick, err])
					print("shadow:   %s" % line.substr(0, 400))
		Recorder.clear()
	var secs: float = (Time.get_ticks_msec() - t0) / 1000.0
	print("shadow: %d ticks (from tick %d), every %d. adventurer: %d whole ticks checked, %d differ, in %.1f s" % [ticks, warm, every, lines_n, bad, secs])
	var counts: Dictionary = shadow.counts()
	var keys: Array = counts.keys()
	keys.sort()
	for k in keys:
		print("shadow:   %s %d" % [k, counts[k]])
	if out != null:
		out.close()
	quit(1 if bad > 0 else 0)

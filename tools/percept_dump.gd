extends SceneTree
## The percept shadow's GDScript half (docs/ENGINE.md E7a e1a): the bench world (seed 7, as tools/dump_run.gd builds it) runs WARM ticks;
## its save, each zone's facts (zones.txt) and what Senses.look and foes_on see for every adventurer (percepts.txt) go to OUT.
## engine/build/percept_shadow . OUT must print the same lines as percepts.txt.
##   WARM   ticks to run first. Default 600.   OUT   the folder. Default /tmp/percept_shadow.   SEED   Default 7.
##   godot --headless --path . --script res://tools/percept_dump.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Senses = preload("res://sim/ai/senses.gd")


func _env(name: String, fallback: String) -> String:
	return OS.get_environment(name) if OS.get_environment(name) != "" else fallback


func _ids(list: Array) -> String:
	var out := []
	for c in list:
		out.append(str(c.id))
	return ",".join(out) if not out.is_empty() else "-"


func _init() -> void:
	var out: String = _env("OUT", "/tmp/percept_shadow")
	DirAccess.make_dir_recursive_absolute(out)
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	var w = World.new(int(_env("SEED", "7")), first)
	w.sessions = true
	w.online_peak = 600
	w.hour = 20.0
	w.spawn_player(first.spawn, "warrior")
	w.populate()
	for name in index["maps"]:
		if name != index["start"]:
			w.add_zone(MapLoader.load_file("res://maps/%s.json" % name))
	w.start_sessions()
	for i in range(int(_env("WARM", "600"))):
		w.events.clear()
		w.step()
	var save: Dictionary = w.save_state()
	var s := FileAccess.open(out + "/save.json", FileAccess.WRITE)
	s.store_string(JSON.stringify(save, "", false))
	s.close()
	var zf := FileAccess.open(out + "/zones.txt", FileAccess.WRITE)
	var lines: Array = []
	for name in w.zones:
		w._use_zone(name)
		var m = w.map
		zf.store_line("zone %s %d %d %s %d %s" % [name, m.width, m.height, m.side if m.side != "" else "-", 1 if m.beginner() else 0, m.native_flags().hex_encode()])
		for id in w.entities:
			var e = w.entities[id]
			if e.kind != "adventurer":
				continue
			var p: Dictionary = Senses.look(w, e)
			lines.append([e.id, "percept %d foes %s ally_foe %d prey %d enemies %s allies %d hostiles %d pile %d,%d foes_on %s" % [e.id, _ids(p["foes"]),
				p["ally_foe"].id if p["ally_foe"] != null else -1, p["prey"].id if p["prey"] != null else -1, _ids(p["enemies"]), p["allies"], p["hostiles"],
				p["pile"].x, p["pile"].y, _ids(Senses.foes_on(w, e))]])
	zf.close()
	lines.sort_custom(func(a, b): return a[0] < b[0])
	var pf := FileAccess.open(out + "/percepts.txt", FileAccess.WRITE)
	for l in lines:
		pf.store_line(l[1])
	pf.close()
	print("percept shadow: %d adventurers, %d zones" % [lines.size(), w.zones.size()])
	quit()

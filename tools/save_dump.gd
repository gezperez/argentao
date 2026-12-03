extends SceneTree
## For the C++ loader's test (docs/ENGINE.md E2): runs the bench world (seed 7,
## as tools/dump_run.gd builds it) for TICKS ticks (default 300), then writes
## the save as JSON (SAVE_OUT) and the dump of that same moment (DUMP_OUT).
## tools/native_test.sh feeds the save to engine/build/load_dump and diffs.
##
##   SAVE_OUT=/tmp/s.json DUMP_OUT=/tmp/d.txt godot --headless --path . --script res://tools/save_dump.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Dump = preload("res://sim/dump.gd")


func _init() -> void:
	var ticks: int = int(OS.get_environment("TICKS")) if OS.get_environment("TICKS") != "" else 300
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
	for i in range(ticks):
		w.events.clear()
		w.step()
	var save: Dictionary = w.save_state()
	var s := FileAccess.open(OS.get_environment("SAVE_OUT"), FileAccess.WRITE)
	# Keys in the order they were made (the game's own save sorts them): the C++ zone order follows the file.
	s.store_string(JSON.stringify(save, "", false))
	s.close()
	w.events.clear()
	var d := FileAccess.open(OS.get_environment("DUMP_OUT"), FileAccess.WRITE)
	for line in Dump.tick_lines(w):
		d.store_line(line)
	d.close()
	# What the lines of 4.3 do not hold (engine/src/world.cpp dump_extra).
	var x := FileAccess.open(OS.get_environment("EXTRA_OUT"), FileAccess.WRITE)
	var bodies: Array = []
	for name in w.zones:
		for id in w.zones[name]["entities"]:
			bodies.append(w.zones[name]["entities"][id])
	bodies.sort_custom(func(a, b): return a.id < b.id)
	for e in bodies:
		x.store_line("delay %d move %d attack %d" % [e.id, e.move_delay, e.attack_delay])
	for name in w.zones:
		var z: Dictionary = w.zones[name]
		for at in z["ground"]:
			var pile: Dictionary = z["ground"][at]
			var line := "pile %s %d,%d gold %d expires %d bag %d owner %d until %d items" % [name, at.x, at.y, int(pile["gold"]),
				int(pile["expires"]), 1 if pile.get("bag", false) else 0, int(pile.get("owner", -1)), int(pile.get("owned_until", 0))]
			for item in pile["items"]:
				line += " %s:%d" % [item, int(pile["items"][item])]
			x.store_line(line)
		for at in z.get("worked", {}):
			x.store_line("worked %s %d,%d %d" % [name, at.x, at.y, int(z["worked"][at])])
	x.close()
	quit()

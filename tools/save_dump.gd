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
	s.store_string(JSON.stringify(save))
	s.close()
	w.events.clear()
	var d := FileAccess.open(OS.get_environment("DUMP_OUT"), FileAccess.WRITE)
	for line in Dump.tick_lines(w):
		d.store_line(line)
	d.close()
	quit()

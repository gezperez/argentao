extends SceneTree
## Writes the dump of docs/ENGINE.md 4.3 for the bench world (seed 7, as
## tools/same_world.gd builds it) and, with RECORD_OUT, the recording of 4.4.
## DUMP_OUT: the file (every DUMP_EVERY ticks, default 100; every tick of
## the last 3). TICKS: default 2400.
##
##   DUMP_OUT=/tmp/dump.txt RECORD_OUT=/tmp/blows.txt godot --headless --path . --script res://tools/dump_run.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Dump = preload("res://sim/dump.gd")
const Recorder = preload("res://sim/recorder.gd")


func _init() -> void:
	var ticks: int = int(OS.get_environment("TICKS")) if OS.get_environment("TICKS") != "" else 2400
	var every: int = int(OS.get_environment("DUMP_EVERY")) if OS.get_environment("DUMP_EVERY") != "" else 100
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
	var f := FileAccess.open(OS.get_environment("DUMP_OUT"), FileAccess.WRITE)
	Recorder.on = OS.get_environment("RECORD_OUT") != ""
	for i in range(ticks):
		w.events.clear()
		w.step()
		if (i + 1) % every == 0 or i >= ticks - 3:
			for line in Dump.tick_lines(w):
				f.store_line(line)
	f.close()
	if Recorder.on:
		var r := FileAccess.open(OS.get_environment("RECORD_OUT"), FileAccess.WRITE)
		for line in Recorder.lines:
			r.store_line(line)
		r.close()
	quit()

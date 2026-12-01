extends SceneTree
## The "same world" proof of docs/FIXES.md (as A4 and A5 did it): the bench
## world (seed 7, as tools/ai_bench.gd builds it) run 2,400 ticks; every 200
## ticks and at the end, every body but the player: zone, tile, health,
## target, alive. Written one line per body to the file SNAP_OUT names.
## tools/same_world.sh runs it before and after a change and compares.
##
##   SNAP_OUT=/tmp/new.txt godot --headless --path . --script res://tools/same_world.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")

const TICKS := 2400
const EVERY := 200


func _init() -> void:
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
	var f := FileAccess.open(OS.get_environment("SNAP_OUT"), FileAccess.WRITE)
	for i in range(TICKS):
		w.step()
		if (i + 1) % EVERY == 0:
			var rows: Array = []
			for z in w.zones:
				for id in w.zones[z]["entities"]:
					var e = w.zones[z]["entities"][id]
					if e.kind != "player":
						rows.append([int(id), "t%d %s#%d %s %s hp %d target %d alive %s" % [i + 1, e.kind, id, z, e.pos, e.hp, e.target_id, e.alive]])
			rows.sort_custom(func(a, b): return a[0] < b[0])
			for r in rows:
				f.store_line(r[1])
	f.close()
	quit()

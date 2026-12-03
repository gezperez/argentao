extends SceneTree
## TWEAKS R6: counts jams in the bench world (seed 7, 600 adventurers, every
## shipped map, as tools/dump_run.gd builds it). A jam is a walker whose way
## has been blocked (Entity.blocked_ticks, which counts ticks since it last
## moved on its walk) for more than 10 seconds. One line per jam episode and a
## summary by kind and by place.
##   TICKS=6000 godot --headless --path . --script res://tools/jam_count.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")


func _init() -> void:
	var ticks: int = int(OS.get_environment("TICKS")) if OS.get_environment("TICKS") != "" else 6000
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
	var limit: int = 10 * World.TICKS_PER_SECOND
	var open := {}      # id -> true while its episode is counted
	var episodes: Array = []
	var by_kind := {}
	var by_zone := {}
	for t in range(ticks):
		w.events.clear()
		w.step()
		for zn in w.zones:
			var ents: Dictionary = w.zones[zn]["entities"]
			for id in ents:
				var e = ents[id]
				if e.kind == "npc" and not w.is_townsfolk(e) and e.faction == "":
					continue
				if e.blocked_ticks >= limit and e.alive:
					if not open.has(id):
						open[id] = true
						var kind: String = "townsfolk" if w.is_townsfolk(e) else e.kind
						by_kind[kind] = int(by_kind.get(kind, 0)) + 1
						by_zone[zn] = int(by_zone.get(zn, 0)) + 1
						episodes.append("t%d %s#%d %s (%d,%d) goal %s activity %s" % [w.tick, kind, id, zn, e.pos.x, e.pos.y, str(e.goal), str(e.activity)])
				elif open.has(id) and e.blocked_ticks < limit:
					open.erase(id)
	for line in episodes.slice(0, 40):
		print(line)
	print("jams over %d ticks: %d  by kind %s  by zone %s" % [ticks, episodes.size(), str(by_kind), str(by_zone)])
	quit()

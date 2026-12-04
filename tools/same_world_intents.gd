extends SceneTree
## Like same_world.gd, but with players: four of them in two zones, each driven through a LocalLink by a seeded pseudo-random walk of
## intents (move, attack, cast, use, pickup, talk, shoot, hide, gather ...), links flushed in a fixed order each tick. Every 100 ticks
## and at the end every body, players too: zone, tile, hp, target, gold, alive; one line per body to SNAP_OUT. Run before and after a
## change to the intent path and compare (docs/SCALE.md 18.13).
##   SNAP_OUT=/tmp/new.txt godot --headless --path . --script res://tools/same_world_intents.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const LocalLink = preload("res://sim/link/local_link.gd")

const TICKS := 1200
const EVERY := 100
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


func _init() -> void:
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	var w = World.new(7, first)
	w.sessions = true
	w.online_peak = 300
	w.hour = 20.0
	w.populate()
	for name in index["maps"]:
		if name != index["start"]:
			w.add_zone(MapLoader.load_file("res://maps/%s.json" % name))
	w.start_sessions()
	var zones: Array = [index["start"], index["start"], index["maps"][1] if index["maps"][1] != index["start"] else index["maps"][2], index["start"]]
	var links: Array = []
	for i in 4:
		var z: String = zones[i]
		var spawn: Vector2i = w.zones[z]["map"].spawn
		var p = w.add_player(z, w._free_near(spawn + Vector2i(i, 0)) if z == w.map.name else spawn + Vector2i(i, 0), ["warrior", "hunter", "cleric", "mage"][i], "human", "P%d" % i, "concord")
		links.append(LocalLink.new(w, p.id))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var f := FileAccess.open(OS.get_environment("SNAP_OUT"), FileAccess.WRITE)
	for i in range(TICKS):
		for l in links:
			var n: int = rng.randi_range(0, 3)
			for k in n:
				match rng.randi_range(0, 9):
					0, 1, 2, 3: l.move(DIRS[rng.randi_range(0, 3)])
					4: l.attack()
					5: l.pickup()
					6: l.talk()
					7: l.shoot(Vector2i(rng.randi_range(0, 40), rng.randi_range(0, 40)))
					8: l.hide()
					9: l.gather()
		for l in links:
			l.flush()
		w.step()
		if (i + 1) % EVERY == 0:
			var rows: Array = []
			for z in w.zones:
				for id in w.zones[z]["entities"]:
					var e = w.zones[z]["entities"][id]
					rows.append([int(id), "t%d %s#%d %s %s hp %d target %d gold %d alive %s" % [i + 1, e.kind, id, z, e.pos, e.hp, e.target_id, e.gold, e.alive]])
			rows.sort_custom(func(a, b): return a[0] < b[0])
			for r in rows:
				f.store_line(r[1])
	f.close()
	quit(0)

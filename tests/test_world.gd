extends "res://tests/base.gd"
const Rules = preload("res://sim/link/rules.gd")
## Maps, travel, dungeons, the isles and the mainland, ghosts, mines, horses, boats and the sea.

const TESTS: Array[String] = [
	"test_map_files",
	"test_travel",
	"test_death_in_dungeon",
	"test_random_creature_spots",
	"test_dungeon_generation",
	"test_world",
	"test_home_town",
	"test_visited",
	"test_dungeon_level",
	"test_isle",
	"test_tutorial",
	"test_mainland",
	"test_north",
	"test_south",
	"test_ghost",
	"test_training_grounds",
	"test_mines",
	"test_horses_and_tickets",
	"test_boats",
	"test_sea",
	"test_exits_stay_clear",
	"test_exploration",
	"test_map_generation",
	"test_far_events",
	"test_no_countdowns",
]


func test_map_files() -> void:
	var m = MapGen.generate(5)
	m.exits[Vector2i(4, 4)] = {"to": "crypt", "at": Vector2i(7, 8), "kind": "entrance"}
	var copy = MapLoader.from_dict(JSON.parse_string(JSON.stringify(MapLoader.to_dict(m))))
	check(copy.width == m.width and copy.height == m.height, "size survives a round trip")
	check(copy.cells == m.cells, "every tile survives a round trip")
	check(copy.safe_rect == m.safe_rect and copy.spawn == m.spawn, "town and spawn survive")
	check(copy.spawns.size() == m.spawns.size() and copy.spawns[3]["pos"] == m.spawns[3]["pos"], "creature spawns survive")
	check(copy.exits[Vector2i(4, 4)]["to"] == "crypt" and copy.exits[Vector2i(4, 4)]["at"] == Vector2i(7, 8), "exits survive")
	check(copy.name == m.name and copy.title == m.title, "names survive")
	check(copy.kind == "area" and copy.levels == m.levels and copy.town == m.town and copy.grid == m.grid and copy.biome == m.biome,
		"kind, levels, town, grid and biome survive")
	check(copy.exits[Vector2i(4, 4)]["kind"] == "entrance", "the kind of a way out survives")
	check(MapLoader.load_file("res://maps/does_not_exist.json") == null, "a missing file gives null")
	check(MapLoader.from_dict({}) == null, "an empty document gives null")


func test_travel() -> void:
	var w = linked_world()
	var p = w.player
	var field_wolf = w.spawn_npc("wolf", Vector2i(17, 17))
	check(w.entities.size() == 2, "the field holds the player and a wolf")
	walk_to(w, Vector2i(10, 10))
	check(p.zone == "cave" and w.map.name == "cave", "stepping on an exit changes map")
	check(p.pos == Vector2i(3, 3) and w.entity_at(p.pos) == p, "the player arrives at the exit's target")
	check(w.entities.size() == 1 + int(ceil(w.creature_factor)) and not w.entities.has(field_wolf.id), "the cave has its own creatures (its one spot, times the creature factor, rounded up)")
	check(not w.zones["overworld"]["entities"].has(p.id), "the player left the field")
	check(not w.zones["overworld"]["occupancy"].has(Vector2i(10, 10)), "the tile left behind is free")
	# The rest of the world runs on (Phase M): the field's wolf lives its
	# life without the player, and does not hunt a player who is elsewhere.
	var wolf_pos: Vector2i = field_wolf.pos
	field_wolf.hp = 1
	# Set by hand, not by a blow: wake it as a blow would (docs/SPEED.md S3).
	w.zones["overworld"].get("asleep", {}).erase(field_wolf.id)
	# The cave's skeleton may come for the player meanwhile; this is about the field.
	p.max_hp = 1000000
	p.hp = p.max_hp
	var hp_before: int = p.hp - 100000
	run(w, 2000)
	check(field_wolf.pos != wolf_pos, "maps the player is not on keep running (the wolf wandered)")
	check(field_wolf.hp > 1, "and it healed meanwhile")
	check(p.alive and p.zone == "cave" and p.hp >= hp_before, "while the player in the cave lived on there")
	# Clear the cave's skeleton out of the way, and stand back on the stairs.
	for id in w.entities.keys():
		if w.entities[id] != p:
			w.occupancy.erase(w.entities[id].pos)
			w.entities.erase(id)
	w.occupancy.erase(p.pos)
	p.pos = Vector2i(3, 3)
	w.occupancy[p.pos] = p.id
	run(w, p.move_delay)
	w.try_move(p, Vector2i(1, 0))
	run(w, p.move_delay)
	w.try_move(p, Vector2i(-1, 0))
	check(p.zone == "overworld" and p.pos == Vector2i(10, 10), "walking back onto the exit returns (%s %s alive %s)" % [p.zone, p.pos, p.alive])
	var text: String = JSON.stringify(w.save_state())
	w.travel("cave", Vector2i(5, 5))
	var saved_cave: String = JSON.stringify(w.save_state())
	var w2 = linked_world()
	w2.load_state(JSON.parse_string(saved_cave))
	check(w2.player.zone == "cave" and w2.map.name == "cave" and w2.player.pos == Vector2i(5, 5), "the map is saved and restored")
	check(w2.entities.has(w2.player.id), "a loaded player is registered in the restored map")
	check(not w.travel("nowhere", Vector2i(1, 1)), "travel to an unknown map fails")
	check(text != saved_cave, "saves differ between maps")


func test_death_in_dungeon() -> void:
	var w = linked_world()
	var p = w.player
	w.travel("cave", Vector2i(8, 9))
	p.hp = 1
	p.gold = 50
	p.skills["evasion"] = 0
	# Creatures stand at random spots now (TWEAKS R4): one is put beside it.
	w.spawn_npc("skeleton", Vector2i(9, 9))
	for id in w.entities:
		w.entities[id].skills["melee"] = 100
	for i in range(400):
		if not p.alive:
			break
		w.step()
	check(not p.alive, "the cave skeleton kills the player")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.ghost and p.zone == "cave" and not w.occupancy.has(p.pos) or w.occupancy.get(p.pos, -1) != p.id, "a ghost stays where it fell, taking up no tile")
	check(w.zones["cave"]["ground"].has(Vector2i(8, 9)), "the dropped bag stays in the cave")


## TWEAKS R4: creatures stand and return at random spots; bosses keep their lair.
func test_random_creature_spots() -> void:
	var names := ["southfields", "greywood", "undercroft_2"]
	for map_name in names:
		var m = MapLoader.load_file("res://maps/%s.json" % map_name)
		var w = World.new(5, m)
		w.spawn_player(m.spawn, "warrior")
		w.populate()
		var tiles: Dictionary = {}
		for t in w._spawn_tiles_of(m):
			tiles[t] = true
		check(tiles.size() > 200, "%s: a large walkable area to draw from (%d tiles)" % [map_name, tiles.size()])
		var creatures := 0
		var bosses_home := true
		var bad := 0
		for id in w.entities:
			var e = w.entities[id]
			if e.kind != "npc":
				continue
			if World.spawns_anywhere(e.template):
				creatures += 1
				if not tiles.has(e.pos) or w.distance(e.pos, w.player.pos) <= World.RANDOM_SPAWN_CLEARANCE or m.is_safe(e.pos):
					bad += 1
			elif e.boss:
				var lair := false
				for s in m.spawns:
					if s["template"] == e.template and s["pos"] == e.pos:
						lair = true
				bosses_home = bosses_home and lair
		check(bad == 0, "%s: no creature on safe ground, in a closed pocket, near an exit or near the player (%d bad of %d)" % [map_name, bad, creatures])
		check(bosses_home, "%s: bosses stand on their lair" % map_name)
		var at_spots := 0
		for s in m.spawns:
			if World.spawns_anywhere(s["template"]) and not m.is_blocked(s["pos"]):
				at_spots += 1
		var made := 0
		for id in w.entities:
			if w.entities[id].kind == "npc" and World.spawns_anywhere(w.entities[id].template):
				made += 1
		# The file's count times the factor, rounded up per kind.
		var kinds := {}
		for s in m.spawns:
			if World.spawns_anywhere(s["template"]) and not m.is_blocked(s["pos"]):
				kinds[s["template"]] = int(kinds.get(s["template"], 0)) + 1
		var expected := 0
		for k in kinds:
			expected += int(ceil(float(kinds[k]) * w.creature_factor - 0.000001))
		check(made >= expected - 2 and made <= expected, "%s: the file's count times the factor, rounded up per kind (%d of %d)" % [map_name, made, expected])
		# Many respawns of one creature land on many tiles, all of them allowed.
		var one = null
		for id in w.entities:
			if w.entities[id].kind == "npc" and World.spawns_anywhere(w.entities[id].template):
				one = w.entities[id]
				break
		if one == null:
			continue
		var seen := {}
		var stray := 0
		for i in range(300):
			w.occupancy.erase(one.pos)
			one.alive = false
			one.respawn_at = w.tick
			w._tick_respawn(one)
			if not one.alive:
				continue
			seen[one.pos] = true
			if not tiles.has(one.pos) or w.distance(one.pos, w.player.pos) <= World.RANDOM_SPAWN_CLEARANCE or one.home != one.pos:
				stray += 1
		check(seen.size() > 100 and stray == 0, "%s: 300 respawns land on %d different tiles, all allowed and each its home (%d stray)" % [map_name, seen.size(), stray])
	# A boss that dies comes back on its lair.
	var m2 = MapLoader.load_file("res://maps/undercroft_2.json")
	var w2 = World.new(6, m2)
	w2.spawn_player(m2.spawn, "warrior")
	w2.populate()
	var boss = null
	for id in w2.entities:
		if w2.entities[id].boss:
			boss = w2.entities[id]
	if boss != null:
		var lair: Vector2i = boss.pos
		for i in range(5):
			w2.occupancy.erase(boss.pos)
			boss.alive = false
			boss.respawn_at = w2.tick
			w2._tick_respawn(boss)
		check(boss.alive and boss.pos == lair, "a boss returns to its lair")


func test_dungeon_generation() -> void:
	for dungeon_id in WorldSpec.DUNGEONS:
		var floors: Array = WorldSpec.DUNGEONS[dungeon_id]["floors"]
		for n in range(1, floors.size() + 1):
			for seed_value in [1, 2, 99]:
				var m = DungeonGen.generate(seed_value, dungeon_id, n)
				var label: String = "%s floor %d, seed %d" % [dungeon_id, n, seed_value]
				var reach: Dictionary = MapGen.reachable(m, m.spawn)
				check(m.get_tile(m.spawn) == Tiles.STAIRS_UP and m.kind == "floor" and m.floor == n, "%s: entered on its stairs up" % label)
				var last: bool = n == floors.size()
				if last:
					var bosses := 0
					for s2 in m.spawns:
						if s2["template"] == floors[n - 1]["boss"]:
							bosses += 1
					check(bosses == 1 and not m.has_meta("down"), "%s: the last floor has the boss and no way down" % label)
				else:
					check(m.has_meta("down") and m.get_tile(m.get_meta("down")) == Tiles.STAIRS and reach.has(m.get_meta("down")), "%s: stairs down, reachable" % label)
				var ok := true
				for s2 in m.spawns:
					if not reach.has(s2["pos"]):
						ok = false
				check(ok and m.spawns.size() >= 6, "%s: every creature can be reached (%d)" % [label, m.spawns.size()])
				var open := 0
				for y in range(m.height):
					for x in range(m.width):
						# Walkable tiles (a mine's rock faces are solid, and so
						# is the tile under a blocking prop).
						if not m.is_blocked(Vector2i(x, y)):
							open += 1
				check(reach.size() == open, "%s: no sealed-off rooms" % label)


func test_world() -> void:
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var maps: Dictionary = all_maps()
	check(index["start"] == WorldSpec.START and maps.has(WorldSpec.START), "the world starts in %s" % WorldSpec.START)
	check(index["areas"].size() == WorldSpec.AREAS.size() and index["dungeons"].size() >= 2, "every area and dungeon is in the index")
	for name in maps:
		check(maps[name] != null, "%s loads" % name)
	var start = maps[WorldSpec.START]
	check(start.town != "" and start.is_safe(start.spawn), "the start has a town and you begin inside it")
	for name in maps:
		var m = maps[name]
		# At sea "reachable" and "open" mean by ship, on the water.
		var reach: Dictionary = MapGen.reachable_water(m, m.spawn) if m.biome == "sea" else MapGen.reachable(m, m.spawn)
		# Every way out can be walked (or sailed) to, and leads somewhere real and open.
		for at in m.exits:
			var e: Dictionary = m.exits[at]
			var there = maps.get(e["to"])
			check(reach.has(at), "%s: its %s at %s can be reached" % [name, e["kind"], at])
			var open_there: bool = there != null and (there.get_tile(e["at"]) == Tiles.WATER if there.biome == "sea" else not there.is_blocked(e["at"]))
			check(open_there, "%s: its %s leads to an open tile in %s" % [name, e["kind"], e["to"]])
			if there != null:
				# And there is a way straight back near where you arrive.
				var back := false
				for at2 in there.exits:
					if there.exits[at2]["to"] == name and World.distance(at2, e["at"]) <= 1:
						back = true
				check(back, "%s -> %s: a way back next to where you arrive" % [name, e["to"]])
		# Creatures sit inside the map's level band; towns are safe and hold their folk.
		var in_band := true
		var hostile := 0
		for s2 in m.spawns:
			if s2["template"] == "adventurer":
				continue
			var n: Dictionary = Data.NPCS[s2["template"]]
			if n["hostile"]:
				hostile += 1
				if int(n["level"]) < m.levels.x or int(n["level"]) > m.levels.y:
					in_band = false
					print("    out of band: %s (level %d) in %s %s" % [s2["template"], int(n["level"]), name, m.levels])
				if m.is_safe(s2["pos"]):
					in_band = false
		# A city district (Thornhold's four, docs/MAPS.md 8) is town from
		# wall to wall: no creatures at all.
		var district: bool = m.safe_rect == Rect2i(0, 0, m.width, m.height)
		check(in_band and (hostile > 0) != district, "%s: %d creatures, all inside levels %d-%d and outside any town" % [name, hostile, m.levels.x, m.levels.y])
		if m.kind == "area":
			check((m.town != "") == (m.safe_rect.size.x > 0), "%s: a safe zone exactly when it has a town" % name)
	# Areas next to each other on the grid are joined by a gate both ways.
	for id in WorldSpec.AREAS:
		for side in WorldSpec.neighbours(id):
			var other: String = WorldSpec.neighbours(id)[side]
			var joined := false
			for at in maps[id].exits:
				if maps[id].exits[at]["to"] == other and maps[id].exits[at]["kind"] == "gate":
					joined = true
			check(joined, "%s has a gate %s to %s" % [id, side, other])
			# IAO-style open edges: most of the shared edge can be crossed,
			# the same number of crossings each way, and never at a corner.
			# Most of the shared edge: half its length (96-tile areas, 48;
			# a city district's 44-tile side, 22).
			var edge: int = maps[id].width if side in ["north", "south"] else maps[id].height
			var here_count := 0
			var corner := false
			for at in maps[id].exits:
				if maps[id].exits[at]["to"] == other and maps[id].exits[at]["kind"] == "gate":
					here_count += 1
					var along: int = at.x if side in ["north", "south"] else at.y
					if along < MapGen.EDGE_CORNER or along >= edge - MapGen.EDGE_CORNER:
						corner = true
			var back_count := 0
			for at in maps[other].exits:
				if maps[other].exits[at]["to"] == id and maps[other].exits[at]["kind"] == "gate":
					back_count += 1
			check(here_count >= edge / 2 and here_count == back_count and not corner,
				"%s -> %s: an open edge, %d crossings each way, none at a corner" % [id, other, here_count])
	# Dungeons: the entrance is in its area, floors go down in order and
	# each floor's band starts above the one before.
	for d in index["dungeons"]:
		var area = maps[d["entrance"]]
		var entered := false
		for at in area.exits:
			if area.exits[at]["kind"] == "entrance" and area.exits[at]["to"] == d["floors"][0]:
				entered = true
		check(entered, "%s is entered from %s" % [d["id"], d["entrance"]])
		for k in range(1, d["floors"].size()):
			var above = maps[d["floors"][k - 1]]
			var below = maps[d["floors"][k]]
			check(below.levels.x > above.levels.x, "%s: floor %d is harder than floor %d" % [d["id"], k + 1, k])
			var down := false
			for at in above.exits:
				if above.exits[at]["kind"] == "down" and above.exits[at]["to"] == below.name:
					down = true
			check(down, "%s: stairs down from floor %d to %d" % [d["id"], k, k + 1])
	# The Isle's hub, Valemoor, offers more than one way forward, each a
	# different band.
	var bands := {}
	for side in WorldSpec.neighbours("valemoor"):
		var a: Array = WorldSpec.AREAS[WorldSpec.neighbours("valemoor")[side]]["levels"]
		bands["%d-%d" % [a[0], a[1]]] = true
	check(WorldSpec.neighbours("valemoor").size() >= 3 and bands.size() >= 2, "Valemoor has several ways forward of different difficulty")


func test_home_town() -> void:
	var w = shipped_world()
	var p = w.player
	check(p.home_zone == "" and w.start_zone == WorldSpec.START, "a new character wakes in the start town")
	# Walk into Thornhold's town: it becomes home.
	var thorn = w.zones["thornhold"]["map"]
	w.travel("thornhold", thorn.safe_rect.position + Vector2i(thorn.safe_rect.size.x / 2, thorn.safe_rect.size.y - 1) + Vector2i(0, 1))
	var inside: Vector2i = p.pos + Vector2i(0, -1)
	check(thorn.is_safe(inside) and not w.map.is_blocked(inside), "there is a way into Thornhold's town")
	run(w, p.move_delay)
	check(w.try_move(p, Vector2i(0, -1)) and thorn.is_safe(p.pos), "the character walks in")
	check(p.home_zone == "thornhold", "and Thornhold is now home")
	# Die in a dungeon: wake in Thornhold, not in the start town.
	w.travel("old_cellars_1", w.zones["old_cellars_1"]["map"].spawn)
	p.hp = 1
	p.skills["evasion"] = 0
	var foe = w.spawn_npc("giant_rat", w.map.spawn + Vector2i(1, 0))
	if foe == null or w.map.is_blocked(foe.pos):
		foe = w.spawn_npc("giant_rat", w._free_near(w.map.spawn + Vector2i(2, 0)))
	foe.skills["melee"] = 500
	for i in range(600):
		if not p.alive:
			break
		w.step()
	check(not p.alive, "the character dies in the cellars")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.alive and p.zone == "thornhold" and w.map.is_safe(p.pos), "and wakes in Thornhold (%s)" % p.zone)
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.home_zone == "thornhold", "home is saved")


func test_visited() -> void:
	var w = shipped_world()
	check(w.visited.keys() == [WorldSpec.START], "a new character has seen only the start")
	w.events.clear()
	w.travel("greywood", Vector2i(2, 48))
	var said: Array = w.events.filter(func(ev): return ev["type"] == "travel")
	check(said.size() == 1 and said[0]["first"] and said[0]["zone"] == "greywood", "the first visit is announced as such")
	check(w.visited.has("greywood"), "travelling records the visit")
	w.travel(WorldSpec.START, Vector2i(93, 48))
	w.events.clear()
	w.travel("greywood", Vector2i(2, 48))
	check(not w.events.filter(func(ev): return ev["type"] == "travel")[0]["first"], "a second visit is not")
	w.travel("old_cellars_1", w.zones["old_cellars_1"]["map"].spawn)
	check(World.place_name(w.map) == "the Old Cellars, floor 1", "a floor is named with its number")
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.visited.has("greywood") and w2.visited.has("old_cellars_1") and w2.visited.has(WorldSpec.START), "visits are saved")


## IAO-style: a dungeon floor too far above the character just refuses,
## with a message. No question, no waiting.
func test_dungeon_level() -> void:
	var w = shipped_world()
	var p = w.player
	var thorn = w.zones["barrow_hills"]["map"]
	var door := Vector2i(-1, -1)
	for at in thorn.exits:
		if thorn.exits[at]["kind"] == "entrance":
			door = at
	var crypt = w.zones[thorn.exits[door]["to"]]["map"]
	var need: int = Rules.entry_level(crypt)
	check(need == crypt.levels.x - World.ENTRY_GAP and need > 1, "the crypt (levels %d-%d) asks for level %d" % [crypt.levels.x, crypt.levels.y, need])
	var step := Vector2i.ZERO
	var stand := Vector2i(-1, -1)
	for d in World.DIRS:
		if not thorn.is_blocked(door - d) and not thorn.exits.has(door - d):
			stand = door - d
			step = d
			break
	w.travel("barrow_hills", stand)
	w.events.clear()
	run(w, p.move_delay)
	check(not w.try_move(p, step) and p.zone == "barrow_hills" and p.pos == stand, "a level 1 character cannot go down")
	var said: Array = w.events.filter(func(ev): return ev["type"] == "refused")
	check(said.size() == 1 and said[0]["text"] == "You must be level %d to enter the Sunken Crypt, floor 1." % need, said[0]["text"] if said.size() > 0 else "no message")
	check(said.size() == 1 and said[0]["zone"] == p.zone, "the message is marked as happening where the player stands, so it is shown")
	for i in range(8):
		run(w, p.move_delay)
		w.try_move(p, step)
	check(w.events.filter(func(ev): return ev["type"] == "refused").size() == 1, "pushing at the door does not repeat the message every step")
	var away := false
	for d in World.DIRS:
		if d != step and not away:
			away = w.try_move(p, d)
	check(away and p.zone == "barrow_hills", "and the character is free to walk away")
	p.level = need
	w.travel("barrow_hills", stand)
	run(w, p.move_delay)
	check(w.try_move(p, step) and p.zone == crypt.name, "at level %d it goes down" % need)
	# Open edges never refuse, whatever the level.
	p.level = 1
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	var edge := Vector2i(-1, -1)
	for at in w.map.exits:
		if w.map.exits[at]["to"] == "greywood":
			edge = at
	w.travel("valemoor", edge + Vector2i(-1, 0))
	run(w, p.move_delay)
	check(w.try_move(p, Vector2i(1, 0)) and p.zone == "greywood", "open edges let anyone through")


## The Isle of First Light (docs/WORLD.md 2.1): its own landmass, a level
## cap until you sail, free deaths, and a harbour master to the Mainland.
func test_isle() -> void:
	var w = shipped_world()
	var p = w.player
	check(p.zone == "wreck_beach" and w.map.landmass == "isle" and w.map.is_safe(p.pos), "a new character wakes in the castaways' camp on the Isle")
	check(p.newcomer, "as a newcomer")
	# Landmasses: edges join only areas of the same landmass; floors belong
	# to their entrance's; each landmass has a harbour.
	var harbour_on := {}
	for name in w.zones:
		var m = w.zones[name]["map"]
		check(m.landmass in WorldSpec.LANDMASSES, "%s is on a landmass (%s)" % [name, m.landmass])
		if m.harbour:
			harbour_on[m.landmass] = true
		for at in m.exits:
			var there = w.zones[m.exits[at]["to"]]["map"]
			# The road between a city and its training grounds is the one way
			# across landmasses on foot (PLAN 7.3a).
			if str(m.exits[at]["kind"]) == "path":
				check(there.landmass.begins_with("grounds_") or m.landmass.begins_with("grounds_"), "%s: its road leads to or from training grounds" % name)
				continue
			# Docks lead out to sea and back (PLAN 7.10 M3).
			if str(m.exits[at]["kind"]) == "dock":
				check(there.landmass == "the_sea" or m.landmass == "the_sea", "%s: its dock leads to or from the sea" % name)
				continue
			# A walled city's gates (Thornhold, docs/MAPS.md 8) lead from its
			# districts to the land around it.
			if str(m.exits[at]["kind"]) == "city":
				check(there.landmass.begins_with("city_") != m.landmass.begins_with("city_"), "%s: its city gate leads into or out of a city" % name)
				continue
			check(there.landmass == m.landmass, "%s: its %s stays on %s" % [name, m.exits[at]["kind"], m.landmass])
	for lm in WorldSpec.LANDMASSES:
		# Training grounds are reached by road from their city, not by ship.
		if not lm.begins_with("grounds_") and lm != "the_sea":
			check(harbour_on.has(lm), "%s has a harbour" % lm)
	# The level cap.
	for i in range(40):
		Combat.grant_xp(p, Combat.xp_for_level(p.level))
	check(p.level == Data.ISLE_LEVEL_CAP and p.xp == 0, "a newcomer stops at level %d (%d)" % [Data.ISLE_LEVEL_CAP, p.level])
	Combat.grant_xp(p, 100000)
	check(p.level == Data.ISLE_LEVEL_CAP and p.xp == 0, "and gains nothing more there")
	# Dying on the Isle costs nothing.
	w.travel("southfields", w.zones["southfields"]["map"].spawn)
	p.gold = 100
	p.hp = 1
	w._kill(p, p)
	check(p.gold == 100 and not w.ground.has(p.pos), "dying on the Isle loses no gold")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.alive and w.map.landmass == "isle" and w.map.is_safe(p.pos), "and wakes in a safe place on the Isle (%s)" % p.zone)
	# The harbour master sails to the Mainland.
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	var master = null
	for id in w.entities:
		if w.entities[id].kind == "npc" and w.entities[id].template == "harbour_master":
			master = w.entities[id]
	check(master != null and w.map.is_safe(master.pos), "Valemoor has a harbour master in town")
	if master == null:
		return
	var spot: Vector2i = w._free_near(master.pos + Vector2i(0, 1))
	w.occupancy.erase(p.pos)
	p.pos = spot
	w.occupancy[spot] = p.id
	p.heading = master.pos - spot
	if absi(p.heading.x) + absi(p.heading.y) != 1:
		p.heading = Vector2i(0, -1)
	# The faction was chosen at creation (FACTIONS 11): only where to sail.
	check(w.talk(p) and w.harbour_question()["text"] == "Where do you sail?", "a newcomer is asked only where to sail")
	check(w.answer_harbour("later") and w.harbour_question().is_empty() and p.zone == "valemoor", "'Not yet' leaves things as they were")
	w.talk(p)
	var towns: Array = w.harbour_question()["options"].map(func(o): return o[0])
	check(towns == ["thornhold", "saltmere", "later"], "a follower of the Concord, for Thornhold or Saltmere (%s)" % str(towns))
	check(not w.answer_harbour("cinderfall"), "not to the other faction's town")
	# With a city of origin chosen at creation, that is where the ship goes.
	p.origin = "saltmere"
	w.answer_harbour("later")
	w.talk(p)
	towns = w.harbour_question()["options"].map(func(o): return o[0])
	check(towns == ["saltmere", "later"], "one from Saltmere sails home to Saltmere (%s)" % str(towns))
	p.origin = ""
	w.answer_harbour("later")
	w.talk(p)
	check(w.answer_harbour("thornhold"), "choosing a town")
	# Thornhold is a walled city of its own landmass on the Mainland (docs/MAPS.md 8).
	check(w.map.town == "Thornhold" and w.map.landmass == "city_thornhold", "sails the character there (%s)" % p.zone)
	check(p.side == "concord", "as a follower of the Concord")
	check(not p.newcomer and p.home_zone == "thornhold", "no longer a newcomer, with Thornhold as home")
	Combat.grant_xp(p, Combat.xp_for_level(p.level))
	check(p.level == Data.ISLE_LEVEL_CAP + 1, "and now levels go on past %d" % Data.ISLE_LEVEL_CAP)
	# On the Mainland, in your own town, death costs nothing; out in the
	# open everything you carry goes into a bag.
	p.gold = 100
	var carried: int = p.inventory.size()
	w._kill(p, p)
	check(p.gold == 100 and p.inventory.size() == carried, "dying in your side's town costs nothing")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	w.travel("barrow_hills", w.zones["barrow_hills"]["map"].spawn)
	w._kill(p, p)
	check(p.gold == 0 and p.inventory.is_empty() and w.ground.has(p.pos) and w.ground[p.pos]["bag"] and int(w.ground[p.pos]["gold"]) == 100,
		"out in the open everything, small purse included, lies in a bag")
	var text_bag: String = JSON.stringify(w.save_state())
	var wb = shipped_world()
	wb.load_state(JSON.parse_string(text_bag))
	var found := false
	for at in wb.zones["barrow_hills"]["ground"]:
		if wb.zones["barrow_hills"]["ground"][at].get("bag", false):
			found = true
	check(found, "the bag is saved with the game")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(not w2.player.newcomer and w2.player.side == "concord", "having sailed, and the side, are saved")


## The Isle's tutorial (docs/WORLD.md 2.1): the quests run in order from
## Old Corrin to the harbour master, the card's goal points the way, and
## the experience brings a newcomer close to the level 15 cap.
func test_tutorial() -> void:
	var w = shipped_world()
	var p = w.player
	p.max_hp = 100000
	p.hp = p.max_hp
	check(face_npc(w, "castaway_elder") and w.talk(p) and p.quests.has("shore"), "Old Corrin, at the camp, gives the first quest")
	check(w.tracked_quest(p) == "shore", "the card follows it")
	var goal: Dictionary = w.quest_goal(p, "shore")
	check(goal.get("zone", "") == "wreck_beach" and w.entity_at(goal["pos"]) != null and w.entity_at(goal["pos"]).template == "shore_crab",
		"and points at a shore crab on the beach")
	step_outside(w)
	for i in range(5):
		kill_in_front(w, "shore_crab")
	goal = w.quest_goal(p, "shore")
	check(w.entity_at(goal.get("pos", Vector2i(-1, -1))) != null and w.entity_at(goal["pos"]).template == "castaway_elder", "done: the card points back to Corrin")
	face_npc(w, "castaway_elder")
	w.talk(p)
	w.talk(p)
	check(p.quests["shore"]["state"] == "done" and w.tracked_quest(p) == "to_valemoor", "then sends the character south")
	goal = w.quest_goal(p, "to_valemoor")
	check(goal.get("zone", "") == "valemoor", "the warden is in Valemoor")
	var way: Vector2i = w.way_toward("valemoor")
	check(way.x >= 0 and w.map.exits.has(way) and w.map.exits[way]["to"] == "valemoor" and w.map.get_tile(way) == Tiles.ROAD,
		"and the card points at the road out there (%s)" % way)
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	face_npc(w, "warden")
	w.talk(p)
	check(p.quests["to_valemoor"]["state"] == "done" and not p.quests.has("wolves"), "the warden takes the visit, and nothing more at once")
	var order: Array = []
	var steps := {"wolves": "wolf", "pack": "greymane", "bandits": "bandit", "brood": "broodmother"}
	for i in range(12):
		face_npc(w, "warden")
		w.talk(p)
		var qid: String = w.tracked_quest(p)
		if qid == "" or order.has(qid):
			continue
		order.append(qid)
		var q: Dictionary = Data.QUESTS[qid]
		if q["kind"] == "kill":
			step_outside(w)
			# A guard may take a kill now and then, so keep going until it counts.
			var tries := 0
			while int(p.quests[qid]["progress"]) < int(q["count"]) and tries < 20:
				kill_in_front(w, q["target"])
				tries += 1
		elif q["kind"] == "visit":
			check(face_npc(w, q["target"]) and w.talk(p) and p.quests[qid]["state"] == "done", "%s is handed in to the %s" % [qid, q["target"]])
			if q["target"] == "smith":
				# The smith's own quest: mine the ore, bring it.
				face_npc(w, "smith")
				w.talk(p)
				p.inventory["iron_ore"] = 4
				face_npc(w, "smith")
				w.talk(p)
		if qid == "set_sail":
			break
	check(order == ["wolves", "pack", "smithy", "bandits", "brood", "set_sail"], "the warden's quests run in order (%s)" % str(order))
	check(p.level >= 13 and p.level <= Data.ISLE_LEVEL_CAP, "the tutorial and its kills bring a newcomer to level %d (13 to %d expected)" % [p.level, Data.ISLE_LEVEL_CAP])


## The Mainland's towns (docs/WORLD.md 2.2-2.4) and the lynx's pounce.
func test_mainland() -> void:
	var w = shipped_world()
	var p = w.player
	var sides := {}
	for name in w.zones:
		var m = w.zones[name]["map"]
		# Thornhold is a walled city on the Mainland, a landmass of its own
		# (docs/MAPS.md 8).
		if (m.landmass == "mainland" or m.landmass == "city_thornhold") and m.town != "":
			sides[m.town] = m.side
	check(sides.get("Thornhold", "") == "concord" and sides.get("Saltmere", "") == "concord"
		and sides.get("Eldergrove", "") == "free" and sides.get("Duskwater", "") == "free", "the four towns and their sides (%s)" % str(sides))
	# The healer in Thornhold mends for gold.
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	check(face_npc(w, "healer"), "Thornhold has a healer")
	p.hp = p.max_hp - 40
	p.gold = 100
	w.apply_effect(p, "poisoned", 100, 3)
	var price: int = World.heal_price(p)
	check(price == 20 and w.talk(p) and p.hp == p.max_hp and p.gold == 80 and not p.effects.has("poisoned"),
		"40 health and a poison mended for 20 gold (%d)" % price)
	p.hp = p.max_hp - 40
	p.gold = 5
	w.talk(p)
	check(p.hp == p.max_hp - 40 and p.gold == 5, "not without the gold")
	# Each town has its own shop list.
	check(w.shop_list().has("full_plate") and not Data.SHOP.has("full_plate"), "Thornhold's merchant sells full plate, Valemoor's does not")
	check(face_npc(w, "merchant"), "Thornhold has a merchant")
	p.gold = 100000
	check(not w.try_buy(p, "fishing_rod"), "and will not sell what is not on its list")
	check(w.try_buy(p, "steel_sword"), "but sells what is")
	# A newcomer of the Ember Host sails for Cinderfall and lands in town.
	var u = shipped_world()
	u.player.side = "host"
	u.travel("valemoor", u.zones["valemoor"]["map"].spawn)
	face_npc(u, "harbour_master")
	u.talk(u.player)
	check(u.answer_harbour("cinderfall") and u.player.zone == "cinderfall" and u.map.is_safe(u.player.pos) and u.player.side == "host",
		"a newcomer of the Host lands in Cinderfall, safe in town (%s)" % u.player.zone)
	# Pounce: a lynx two to three tiles away in a line leaps next to you, and
	# its next blow cannot be blocked.
	var lw = open_world()
	var q = lw.player
	var lynx = lw.spawn_npc("lynx", Vector2i(8, 5))
	check(lw._use_abilities(lynx, q) and lynx.pos == Vector2i(6, 5) and lynx.sure_blow, "the lynx pounces next to you")
	check(not lw._use_abilities(lynx, q), "then waits for its cooldown")


## The north (docs/WORLD.md Phase E): snow ground, Rimeholt, and the frost
## creatures' tricks.
func test_north() -> void:
	var w = shipped_world()
	var fm = w.zones["frostmarch"]["map"]
	var snow := 0
	var grass := 0
	var pines := 0
	for y in range(fm.height):
		for x in range(fm.width):
			match fm.get_tile(Vector2i(x, y)):
				Tiles.SNOW: snow += 1
				Tiles.GRASS: grass += 1
				Tiles.PINE: pines += 1
	check(snow > 2000 and grass == 0 and pines > 50, "Frostmarch lies under snow among pines (%d snow, %d grass, %d pines)" % [snow, grass, pines])
	check(fm.town == "Rimeholt" and fm.side == "free", "with Rimeholt, a free town")
	check(Tiles.blocks(Tiles.PINE) and Tiles.blocks_sight(Tiles.PINE) and not Tiles.blocks(Tiles.SNOW), "pines block like trees, snow is open ground")
	check(World.GATHER.has(Tiles.PINE), "and pines can be felled for wood")
	# A snow troll heals itself.
	var t = open_world()
	var troll = t.spawn_npc("snow_troll", Vector2i(15, 15))
	troll.hp = 10
	run(t, World.TICKS_PER_SECOND * 3)
	check(troll.hp >= 10 + 3 * troll.regen, "a snow troll regenerates %d a second (%d)" % [troll.regen, troll.hp])
	# A frost bolt can chill.
	var b = open_world()
	var q = b.player
	q.max_hp = 100000
	q.hp = q.max_hp
	var wisp = b.spawn_npc("frost_wisp", Vector2i(9, 5))
	var chilled := false
	for i in range(20):
		wisp.cast_at = 0
		q.effects.clear()
		b.try_cast(wisp, "frost_bolt", q.pos)
		if q.effects.has("slowed"):
			chilled = true
	check(chilled, "a frost wisp's bolt can slow you")
	# Frost rain: marked first, then strikes the patch, less far from its centre.
	var r = open_world()
	var hero = r.player
	hero.max_hp = 100000
	hero.hp = hero.max_hp
	var wyvern = r.spawn_npc("ice_wyvern", Vector2i(9, 5))
	check(r._use_abilities(wyvern, hero) and r.marked_ground().size() == 1, "the wyvern marks the ground first")
	var before: int = hero.hp
	check(r.marked_ground()[0]["centre"] == hero.pos and r.marked_ground()[0]["radius"] == 2, "a 5x5 patch round where you stood")
	r.tick += int(Data.CREATURE_SPELLS["frost_rain"]["warn"])
	r._use_abilities(wyvern, hero)
	check(hero.hp < before and hero.effects.has("slowed") and r.marked_ground().is_empty(), "then the rain falls on you and slows you")
	# Stepping out of the patch in time avoids it.
	wyvern.ability_ready.clear()
	hero.effects.clear()
	r._use_abilities(wyvern, hero)
	r.occupancy.erase(hero.pos)
	hero.pos += Vector2i(0, 3)
	r.occupancy[hero.pos] = hero.id
	before = hero.hp
	r.tick += int(Data.CREATURE_SPELLS["frost_rain"]["warn"])
	r._use_abilities(wyvern, hero)
	check(hero.hp == before and not hero.effects.has("slowed"), "stepping out of the marked patch in time avoids it")


## The south and the endgame (docs/WORLD.md Phase F).
func test_south() -> void:
	var w = shipped_world()
	var tiles := {}
	for zone in ["ashen_dunes", "cinderfall"]:
		var m = w.zones[zone]["map"]
		var counts := {}
		for y in range(m.height):
			for x in range(m.width):
				var t: int = m.get_tile(Vector2i(x, y))
				counts[t] = int(counts.get(t, 0)) + 1
		tiles[zone] = counts
	check(int(tiles["ashen_dunes"].get(Tiles.SAND, 0)) > 3000 and int(tiles["ashen_dunes"].get(Tiles.GRASS, 0)) == 0, "the Ashen Dunes are sand")
	check(int(tiles["cinderfall"].get(Tiles.ASH, 0)) > 3000 and int(tiles["cinderfall"].get(Tiles.LAVA, 0)) > 0 and int(tiles["cinderfall"].get(Tiles.WATER, 0)) == 0,
		"Cinderfall is ash, with lava for water")
	check(Tiles.blocks(Tiles.LAVA) and not Tiles.blocks_sight(Tiles.LAVA), "lava blocks walking, not sight")
	var cf = w.zones["cinderfall"]["map"]
	check(cf.town == "Cinderfall" and cf.side == "host", "Cinderfall is the Ember Host's town")
	# The Host's town turns away a Concord citizen and serves an Unsworn.
	var p = w.player
	p.newcomer = false
	p.side = "concord"
	w.travel("cinderfall", cf.spawn)
	check(w.enemy_town(p) and not w.serves(p), "Cinderfall refuses a follower of the Concord")
	p.side = "host"
	check(not w.enemy_town(p) and w.serves(p), "and serves its own")
	p.side = "unsworn"
	check(w.enemy_town(p) and not w.serves(p), "but not a renegade")
	# The Black Isles: a third landmass, by ship.
	check(w.zones["black_isles"]["map"].landmass == "black_isles" and w.zones["black_isles"]["map"].town == "Gallowsport", "the Black Isles and Gallowsport")
	w.travel("saltmere", w.zones["saltmere"]["map"].spawn)
	# A citizen again: a renegade is refused passage in an enemy town (owner).
	p.side = "concord"
	face_npc(w, "harbour_master")
	w.talk(p)
	var dest: Array = w.question().get("options", []).map(func(o): return o[0])
	check(dest.has("valemoor") and dest.has("black_isles"), "Saltmere's harbour master asks where to (%s)" % str(dest))
	p.gold += 1000
	check(w.answer("black_isles") and p.zone == "black_isles", "and sails to the Black Isles, ticket paid")
	# Burning, from a salamander's blow or a fire bolt.
	var b = open_world()
	var q = b.player
	q.max_hp = 100000
	q.hp = q.max_hp
	var imp = b.spawn_npc("fire_imp", Vector2i(9, 5))
	var burned := false
	for i in range(30):
		imp.cast_at = 0
		q.effects.clear()
		b.try_cast(imp, "fire_bolt", q.pos)
		if q.effects.has("burning") and int(q.effect_power.get("burning", 0)) == 6:
			burned = true
	check(burned, "a fire imp's bolt can set you burning, 6 a second")
	# A captain rallies his crew.
	var c = open_world()
	var cap = c.spawn_npc("corsair_captain", Vector2i(10, 10))
	var mate = c.spawn_npc("cutthroat", Vector2i(12, 10))
	var far = c.spawn_npc("cutthroat", Vector2i(19, 19))
	c._use_abilities(cap, c.player)
	check(mate.effects.has("fury") and not far.effects.has("fury") and not cap.effects.has("fury"), "the captain rallies the crew near him, not himself")
	# A siren's song draws you in.
	var sw = open_world()
	var hero = sw.player
	var siren = sw.spawn_npc("siren", Vector2i(10, 5))
	var start: Vector2i = hero.pos
	check(sw._use_abilities(siren, hero) and hero.pos == start + Vector2i(2, 0) and hero.effects.has("dazed"), "a siren's song pulls you two steps toward her (%s)" % hero.pos)
	# The basilisk carries the stone gaze.
	check(Data.NPCS["basilisk"]["abilities"].has("stone_gaze"), "the basilisk turns to stone with a look")


## IAO's ghost (owner, 2026-11-30): dying off the Isle leaves you a ghost
## who sees everything and touches nothing, is pushed aside by whoever walks
## onto its tile, and lives again at a priest.
func test_ghost() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	w.travel("southfields", w.zones["southfields"]["map"].spawn)
	w._kill(p, p)
	check(not p.ghost and not p.alive, "on the Isle the dead simply wake again, as IAO's island does")
	run(w, World.PLAYER_RESPAWN_TICKS + 2)
	check(p.alive, "and wake at a safe place")
	w.travel("barrow_hills", w.zones["barrow_hills"]["map"].spawn + Vector2i(0, 6))
	var fell: Vector2i = p.pos
	w._kill(p, p)
	check(p.ghost and not p.alive, "off the Isle the dead walk as ghosts")
	run(w, World.PLAYER_RESPAWN_TICKS * 3)
	check(p.ghost and p.zone == "barrow_hills", "no timer brings a ghost back")
	check(not w.occupancy.has(p.pos) and w.entity_at(p.pos) == null, "a ghost takes up no tile")
	# It sees and walks, but touches nothing.
	run(w, p.move_delay)
	var moved := false
	for d in World.DIRS:
		if not moved and w.try_move(p, d):
			moved = true
	check(moved, "a ghost walks")
	# And keeps walking: twenty steps across the field, not just one.
	var walked := 0
	for i in range(400):
		w.step()
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
			if w.tick >= p.move_at and w.try_move(p, d):
				walked += 1
				break
		if walked >= 20:
			break
	check(walked >= 20, "a ghost keeps walking, step after step (%d steps)" % walked)
	check(not w.try_attack(p) and not w.try_pickup(p), "but cannot fight or pick anything up")
	p.inventory["red_potion"] = 1
	check(not w.use_item(p, "red_potion"), "nor use anything")
	# Creatures ignore it.
	var skel = w.spawn_npc("skeleton", w._free_near(p.pos + Vector2i(2, 0)))
	var hp: int = skel.hp
	run(w, 60)
	check(not w.hostile_to(skel, p) or not p.alive, "creatures pay a ghost no mind")
	# Whoever walks onto a ghost's tile pushes it aside.
	w.occupancy.erase(skel.pos)
	skel.pos = p.pos + Vector2i(1, 0)
	w.occupancy[skel.pos] = skel.id
	skel.move_at = 0
	var ghost_at: Vector2i = p.pos
	if w.is_walkable(ghost_at) and w.try_move(skel, Vector2i(-1, 0)):
		check(skel.pos == ghost_at and p.pos == ghost_at + Vector2i(1, 0), "walking onto a ghost pushes it to where the walker came from")
	else:
		check(false, "the skeleton could step onto the ghost's tile")
	# The living cannot hear it, except a priest.
	w.travel("thornhold", w.zones["thornhold"]["map"].spawn)
	check(face_npc(w, "merchant") and w.talk(p) and p.ghost, "a merchant does not hear a ghost")
	check(not w.serves(p), "and no trade is possible")
	check(face_npc(w, "healer") and w.talk(p) and p.ghost, "talking to the healer does nothing: a ghost is not heard")
	var healer = w.entity_at(p.pos + p.heading)
	var far_spot: Vector2i = w._free_near(healer.pos + Vector2i(3, 0))
	var here: Vector2i = p.pos
	p.pos = far_spot
	check(not w.touch_priest(p, healer.pos) and p.ghost, "right-clicking a priest from afar does nothing")
	p.pos = here
	check(w.touch_priest(p, healer.pos) and p.alive and not p.ghost and p.hp == p.max_hp, "standing beside the healer, a right click raises it, at full health")
	check(w.entity_at(p.pos) == p, "standing on its tile again")
	# Every town has someone who raises the dead (a walled city in one of
	# its districts: Thornhold's healer is in the High Square).
	var holy := {}
	for zone_name in w.zones:
		var m = w.zones[zone_name]["map"]
		if m.town != "":
			holy[m.town] = holy.get(m.town, false)
			for s2 in m.spawns:
				if s2["template"] in ["priest", "healer"]:
					holy[m.town] = true
	for town_name in holy:
		check(holy[town_name], "%s has a priest or healer" % town_name)
	# A ghost is saved as a ghost.
	w.travel("greywood", w.zones["greywood"]["map"].spawn)
	w.travel("barrow_hills", w.zones["barrow_hills"]["map"].spawn + Vector2i(0, 6))
	w._kill(p, p)
	var text: String = JSON.stringify(w.save_state())
	var w2 = shipped_world()
	w2.load_state(JSON.parse_string(text))
	check(w2.player.ghost and not w2.player.alive and w2.entity_at(w2.player.pos) != w2.player, "a ghost comes back a ghost after loading")
	check(not w2.nearest_priest().is_empty(), "and the way to a priest can be found")


## Phase W step 3 (PLAN 7.3a): each starting city has its own training
## grounds, alike in strength, with the Isle's beginner rules.
func test_training_grounds() -> void:
	var w = shipped_world()
	var counts := {}
	for city in Data.ORIGIN_CITIES:
		# The road leaves from the city itself, or from one of its districts
		# (Thornhold's Low Town, docs/MAPS.md 8).
		var road_zone: String = city
		for zn in w.zones:
			if zn == city or w.zones[zn]["map"].landmass == "city_" + city:
				for at in w.zones[zn]["map"].exits:
					if str(w.zones[zn]["map"].exits[at]["kind"]) == "path":
						road_zone = zn
		var cm = w.zones[road_zone]["map"]
		var road := Vector2i(-1, -1)
		for at in cm.exits:
			if str(cm.exits[at]["kind"]) == "path":
				road = at
		check(road.x >= 0 and cm.is_safe(road) and str(cm.exits[road]["to"]) == city + "_fields", "%s has a road inside its walls to its training grounds" % city)
		var fields = w.zones[city + "_fields"]["map"]
		var wilds = w.zones[city + "_wilds"]["map"]
		check(fields.beginner() and wilds.beginner() and fields.town != "", "%s's grounds are beginner ground, with a camp" % city)
		var back := false
		for at in fields.exits:
			if str(fields.exits[at]["kind"]) == "path" and str(fields.exits[at]["to"]) == road_zone:
				back = true
		check(back, "and a road back to %s" % city)
		var crossing := false
		for at in fields.exits:
			if str(fields.exits[at]["to"]) == city + "_wilds":
				crossing = true
		check(crossing, "%s's fields open onto its wilds" % city)
		var mix := {}
		for zone in [city + "_fields", city + "_wilds"]:
			for s in w.zones[zone]["map"].spawns:
				if s["template"] != "adventurer" and not Data.NPCS[s["template"]].get("townsfolk", false):
					mix[s["template"]] = int(mix.get(s["template"], 0)) + 1
		counts[city] = mix
		var trainer := false
		for s in fields.spawns:
			if s["template"] == "trainer":
				trainer = true
		check(trainer, "%s's camp has a trainer" % city)
	check(counts["thornhold"] == counts["saltmere"] and counts["saltmere"] == counts["cinderfall"], "every city's grounds hold the same creatures, so no start is easier (%s)" % str(counts["thornhold"]))
	# Dressed for their region, equal in strength.
	var looks := {}
	for city in Data.ORIGIN_CITIES:
		for id in w.zones[city + "_fields"]["entities"]:
			var c = w.zones[city + "_fields"]["entities"][id]
			if c.template == "wolf":
				looks[city] = [c.display_name, c.tint, c.max_hp, c.min_hit, c.max_hit]
				break
	check(looks["thornhold"][0] == "Wolf" and looks["saltmere"][0] == "Marsh Wolf" and looks["cinderfall"][0] == "Ember Wolf" and looks["saltmere"][1] != "",
		"each city's wolves look their own (%s, %s, %s)" % [looks["thornhold"][0], looks["saltmere"][0], looks["cinderfall"][0]])
	check(looks["thornhold"].slice(2) == looks["saltmere"].slice(2) and looks["saltmere"].slice(2) == looks["cinderfall"].slice(2), "and are just as strong")
	# The road there and back.
	var p = w.player
	p.newcomer = true
	p.side = "host"
	w.travel("cinderfall", w.zones["cinderfall"]["map"].spawn)
	var road2 := Vector2i(-1, -1)
	for at in w.map.exits:
		if str(w.map.exits[at]["kind"]) == "path":
			road2 = at
	w.occupancy.erase(p.pos)
	p.pos = road2 + Vector2i(1, 0)
	w.occupancy[p.pos] = p.id
	p.move_at = 0
	w.try_move(p, Vector2i(-1, 0))
	check(p.zone == "cinderfall_fields" and p.newcomer, "walking onto the road takes you to the grounds' camp, still a beginner")
	# Beginner rules there: no fights between characters, free deaths.
	var other = adventurer_at(w, w._free_near(p.pos + Vector2i(3, 0)), "warrior", 5, "concord")
	check(not w._can_harm(p, other) and not w._can_harm(other, p), "nobody fights other characters in the grounds")
	p.gold = 50
	var bag: int = p.inventory.size()
	w._kill(p, p)
	check(not p.ghost and p.gold == 50 and p.inventory.size() == bag, "dying there costs nothing")
	# The trainer's first quest.
	var t = shipped_world()
	t.travel("thornhold_fields", t.zones["thornhold_fields"]["map"].spawn)
	check(face_npc(t, "trainer") and t.talk(t.player) and t.player.quests.has("g_wolves"), "the trainer hands out the first quest")
	# Out of the city's town into its open field: no longer a beginner.
	var c = shipped_world()
	var q = c.player
	q.newcomer = true
	c.travel("thornhold", c.zones["thornhold"]["map"].spawn)
	# Out through the city gate to the moor (docs/MAPS.md 8), and a step on.
	var gate := Vector2i(-1, -1)
	for at in c.map.exits:
		if str(c.map.exits[at]["kind"]) == "city":
			gate = at
	c.occupancy.erase(q.pos)
	q.pos = gate + Vector2i(0, -1)
	c.occupancy[q.pos] = q.id
	q.move_at = 0
	c.try_move(q, Vector2i(0, 1))
	var out_in: String = q.zone
	for dir in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		if q.newcomer and not c.map.is_blocked(q.pos + dir) and not c.occupancy.has(q.pos + dir):
			q.move_at = 0
			c.try_move(q, dir)
	check(out_in == "thornhold_moor" and not q.newcomer, "walking out of town into the world beyond ends the beginner days (%s)" % out_in)
	# Adventurers born in a city's grounds belong to its faction.
	var s = session_world(300, 21.0)
	var wrong := 0
	var born := 0
	for e in online_bodies(s):
		var zone: String = str(s.roster["chars"][e.record]["zone"])
		var city: String = str(WorldSpec.AREAS.get(zone, {}).get("grounds_of", ""))
		if city != "":
			born += 1
			if e.side != Data.ORIGIN_CITIES[city]["faction"]:
				wrong += 1
	check(born > 0 and wrong == 0, "adventurers in a city's grounds are of its faction (%d there)" % born)


## Dungeon mines (PLAN 7.3b): bronze, silver and gold, each its own rock,
## harder in turn, on the floors the plan names.
func test_mines() -> void:
	check(Tiles.blocks(Tiles.BRONZE_ORE) and Tiles.blocks(Tiles.GOLD_ORE) and Tiles.blocks_sight(Tiles.SILVER_ORE), "mine rocks block like rock")
	var expect := {"old_cellars_2": Tiles.BRONZE_ORE, "spider_hollow_1": Tiles.BRONZE_ORE, "thornhold_cellars_2": Tiles.BRONZE_ORE,
		"sunken_crypt_2": Tiles.SILVER_ORE, "old_catacombs_1": Tiles.SILVER_ORE, "rime_caverns_2": Tiles.GOLD_ORE, "ember_deep_3": Tiles.GOLD_ORE}
	var maps: Dictionary = all_maps()
	for floor_name in expect:
		var m = maps[floor_name]
		var n := 0
		for y in range(m.height):
			for x in range(m.width):
				if m.get_tile(Vector2i(x, y)) == expect[floor_name]:
					n += 1
		check(n >= 6, "%s has a mine chamber (%d faces)" % [floor_name, n])
	var surface := 0
	for name in maps:
		if maps[name].kind == "area":
			for y in range(maps[name].height):
				for x in range(maps[name].width):
					if maps[name].get_tile(Vector2i(x, y)) in [Tiles.BRONZE_ORE, Tiles.SILVER_ORE, Tiles.GOLD_ORE]:
						surface += 1
	check(surface == 0, "the metals are found only underground")
	# The skill each rock needs.
	var w = open_world()
	var p = w.player
	p.inventory["pickaxe"] = 1
	var face: Vector2i = p.pos + Vector2i(1, 0)
	p.heading = Vector2i(1, 0)
	var swing := func(tile: int, skill: int) -> bool:
		w.map.set_tile(face, tile)
		w.zones[w.map.name]["worked"] = {}
		p.skills["mining"] = skill
		p.attack_at = 0
		p.sta = p.max_sta
		return w.try_gather(p)
	check(swing.call(Tiles.BRONZE_ORE, 0), "bronze can be mined from the first swing")
	check(not swing.call(Tiles.SILVER_ORE, 29) and swing.call(Tiles.SILVER_ORE, 30), "silver needs Mining 30")
	check(not swing.call(Tiles.GOLD_ORE, 59) and swing.call(Tiles.GOLD_ORE, 60), "gold needs Mining 60")
	# At the same skill bronze yields most often, then silver, then gold.
	var got := {}
	for tile in [Tiles.BRONZE_ORE, Tiles.SILVER_ORE, Tiles.GOLD_ORE]:
		var item: String = World.GATHER[tile]["item"]
		p.inventory.erase(item)
		for i in range(400):
			swing.call(tile, 60)
		got[tile] = int(p.inventory.get(item, 0))
	check(got[Tiles.BRONZE_ORE] > got[Tiles.SILVER_ORE] and got[Tiles.SILVER_ORE] > got[Tiles.GOLD_ORE] and got[Tiles.GOLD_ORE] > 0,
		"at the same skill, bronze yields more often than silver, silver than gold (%s)" % str(got.values()))
	# A face that gave ore rests a while.
	w.map.set_tile(face, Tiles.GOLD_ORE)
	w.zones[w.map.name]["worked"] = {face: w.tick + 100}
	p.attack_at = 0
	check(not w.try_gather(p), "a face that just gave ore must rest before giving again")
	var text: String = JSON.stringify(w.save_state())
	var w2 = open_world()
	w2.load_state(JSON.parse_string(text))
	check(int(w2.zones[w2.map.name].get("worked", {}).get(face, 0)) == w.tick + 100, "and the rest is saved")
	check(Data.RECIPES["brass_bound_sword"]["needs"].has("bronze_ore") and Data.RECIPES["masterwork_sword"]["needs"].has("gold_ore"), "the smith works the metals into the higher gear")


## Horses and ship tickets (PLAN 7.10).
func test_horses_and_tickets() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.level = 12
	p.gold = 6000
	w.travel("saltmere", w.zones["saltmere"]["map"].spawn)
	check(face_npc(w, "stable_master") and w.shop_list(p).has("riding_horse") and not w.shop_list(p).has("red_potion"), "the stable master sells horses, nothing else")
	check(w.try_buy(p, "riding_horse") and int(p.inventory.get("riding_horse", 0)) == 1 and p.gold == 6000 - Combat.buy_price(p, "riding_horse"), "a riding horse for its price")
	check(not w.try_ride(p) and p.mounted == "", "nobody mounts in town")
	# Out in the field.
	var f = open_world()
	var r = f.player
	r.level = 12
	r.inventory["riding_horse"] = 1
	r.inventory["war_horse"] = 1
	var dmg_foot: Vector2i = Combat.damage_range(r)
	var def_foot: Vector2i = Combat.body_defense(r)
	check(f.try_ride(r) and r.mounted == "riding_horse", "J mounts the best horse its level allows (not the war horse at 12)")
	check(Combat.damage_range(r).x > dmg_foot.x and Combat.body_defense(r).x > def_foot.x, "a horse adds damage and armour")
	var half: int = Combat.mount_bonus(r, "hit")
	r.skills["riding"] = 100
	check(Combat.mount_bonus(r, "def") >= half, "and more with Riding")
	r.move_at = 0
	f.try_move(r, Vector2i(1, 0))
	var mounted_cd: int = f.cooldown_left(r, "move")
	check(mounted_cd < r.move_delay, "riding is faster (%d ticks a step against %d)" % [mounted_cd, r.move_delay])
	check(int(r.practice.get("riding", 0)) > 0 or int(r.skills["riding"]) > 0, "and trains Riding")
	check(not f.try_meditate(r) and not f.try_hide(r), "no meditating or hiding on horseback")
	check(f.try_ride(r) and r.mounted == "", "J again dismounts")
	# Into town, or down a dungeon: off the horse.
	var t = shipped_world()
	var q = t.player
	q.newcomer = false
	q.level = 12
	q.inventory["riding_horse"] = 1
	t.travel("southfields", t.zones["southfields"]["map"].spawn)
	t.try_ride(q)
	check(q.mounted == "riding_horse", "mounted in the fields")
	t.travel("old_cellars_1", t.zones["old_cellars_1"]["map"].spawn)
	check(q.mounted == "", "and off the horse going underground")
	# Dying keeps the horse.
	t.travel("southfields", t.zones["southfields"]["map"].spawn)
	t.try_ride(q)
	t._kill(q, q)
	check(q.mounted == "" and int(q.inventory.get("riding_horse", 0)) == 1, "dying keeps the horse (never dropped)")
	# Ship tickets.
	var s = shipped_world()
	var sp = s.player
	check(s.ticket_price("isle", "mainland", sp) == 300 and s.ticket_price("mainland", "isle", sp) == 300, "a passage between the Isle and the Mainland costs 300")
	sp.newcomer = false
	sp.gold = 100
	# Ships leave from Thornhold's Harbour district (docs/MAPS.md 8).
	s.travel("thornhold_harbour", s.zones["thornhold_harbour"]["map"].spawn)
	check(not s.sail("valemoor") and sp.zone == "thornhold_harbour" and sp.gold == 100, "no ticket, no passage")
	sp.gold = 1000
	check(s.sail("valemoor") and sp.zone == "valemoor" and sp.gold == 700, "with the fare it sails (1000 -> %d)" % sp.gold)
	sp.reputation = {"concord": Data.REPUTATION_FULL}
	s.travel("thornhold_harbour", s.zones["thornhold_harbour"]["map"].spawn)
	check(s.ticket_price("mainland", "isle", sp) < 300, "reputation buys cheaper passage from your own towns")
	var n = shipped_world()
	n.player.gold = 0
	n.travel("valemoor", n.zones["valemoor"]["map"].spawn)
	check(n.sail("thornhold") and n.player.zone == "thornhold", "a newcomer's first passage off the Isle is free")


## Rowboats (PLAN 7.10 M2): water is a road for whoever carries one.
func test_boats() -> void:
	var s = shipped_world()
	s.travel("valemoor", s.zones["valemoor"]["map"].spawn)
	check(face_npc(s, "shipwright") and s.shop_list(s.player).has("rowboat"), "Valemoor's shipwright sells rowboats")
	var w = open_world()
	var p = w.player
	p.level = 6
	# A strip of water east of the player.
	for y in range(0, 20):
		for x in range(8, 14):
			w.map.set_tile(Vector2i(x, y), Tiles.WATER)
	w.occupancy.erase(p.pos)
	p.pos = Vector2i(7, 5)
	w.occupancy[p.pos] = p.id
	p.move_at = 0
	check(not w.try_move(p, Vector2i(1, 0)) and p.pos == Vector2i(7, 5), "without a boat, water stops you")
	p.inventory["rowboat"] = 1
	p.inventory["riding_horse"] = 1
	p.level = 12
	w.try_ride(p)
	p.move_at = 0
	check(w.try_move(p, Vector2i(1, 0)) and p.pos == Vector2i(8, 5) and p.sailing and p.mounted == "", "with one, you push off (leaving the horse ashore)")
	for i in range(4):
		p.move_at = 0
		w.try_move(p, Vector2i(1, 0))
	check(p.pos == Vector2i(12, 5) and p.sailing, "and row across the water")
	check(int(p.practice.get("navigation", 0)) > 0 or int(p.skills["navigation"]) > 0, "training Navigation")
	var wolf = w.spawn_npc("wolf", Vector2i(7, 6))
	wolf.move_at = 0
	check(not w.try_move(wolf, Vector2i(1, 0)), "creatures cannot follow you out")
	p.move_at = 0
	w.try_move(p, Vector2i(1, 0))
	p.move_at = 0
	w.try_move(p, Vector2i(1, 0))
	check(p.pos == Vector2i(14, 5) and not p.sailing, "land again leaves the boat at the shore")
	check(int(p.inventory.get("rowboat", 0)) == 1, "and you keep it")


## The open sea (PLAN 7.10 M3): docks, ships, sailing between landmasses.
func test_sea() -> void:
	var w = shipped_world()
	var p = w.player
	p.newcomer = false
	p.level = 20
	w.travel("valemoor", w.zones["valemoor"]["map"].spawn)
	var dock := Vector2i(-1, -1)
	for at in w.map.exits:
		if str(w.map.exits[at]["kind"]) == "dock":
			dock = at
	check(dock.x >= 0 and w.map.is_safe(dock) and str(w.map.exits[dock]["to"]) == "the_strait", "Valemoor has a dock out to the Strait")
	w.occupancy.erase(p.pos)
	p.pos = dock + Vector2i(-1, 0)
	w.occupancy[p.pos] = p.id
	p.move_at = 0
	p.inventory["rowboat"] = 1
	check(not w.try_move(p, Vector2i(1, 0)) and p.zone == "valemoor", "a rowboat is not for the open sea")
	p.inventory["sloop"] = 1
	p.skills["navigation"] = 19
	p.move_at = 0
	check(not w.try_move(p, Vector2i(1, 0)), "a sloop needs Navigation 20")
	p.skills["navigation"] = 20
	p.move_at = 0
	w.try_move(p, Vector2i(1, 0))
	check(p.zone == "the_strait" and p.sailing and w.map.get_tile(p.pos) == Tiles.WATER, "with a sloop, the dock takes you out to sea, afloat")
	# Across the Strait to Thornhold's dock.
	var goal := Vector2i(-1, -1)
	for at in w.map.exits:
		if str(w.map.exits[at]["to"]) == "thornhold_harbour":
			goal = at
	for i in range(400):
		if p.zone != "the_strait":
			break
		sail_step(w, goal)
	check(p.zone == "thornhold_harbour" and not p.sailing and w.map.is_safe(p.pos), "and across the Strait to Thornhold's dock, ashore in town (%s)" % p.zone)
	check(int(p.practice.get("navigation", 0)) > 0 or int(p.skills["navigation"]) > 20, "the voyage trains Navigation")
	var sea = w.zones["the_open_sea"]["map"]
	var crossing := false
	for at in w.zones["the_strait"]["map"].exits:
		if str(w.zones["the_strait"]["map"].exits[at]["to"]) == "the_open_sea":
			crossing = true
	check(crossing and sea.biome == "sea", "the Strait opens on the Open Sea, toward the Black Isles")


func test_exits_stay_clear() -> void:
	# A corridor whose only way to the player runs over the exit tile.
	var w = new_char("warrior")
	var p = w.player
	for y in range(0, 14):
		for x in range(0, 14):
			if y != 5:
				w.map.set_tile(Vector2i(x, y), Tiles.WALL)
	var door := Vector2i(7, 5)
	w.map.exits[door] = {"to": "nowhere", "at": Vector2i(1, 1)}
	var wolf = w.spawn_npc("wolf", Vector2i(10, 5))
	var stood_on_door := false
	for i in range(400):
		w.step()
		if wolf.pos == door:
			stood_on_door = true
	check(not stood_on_door, "a chasing creature never stands on an exit")
	check(wolf.pos.x > door.x, "so it stays on its side of the door (%s)" % wolf.pos)
	check(not w.try_move(wolf, Vector2i(-1, 0)) or wolf.pos != door, "and cannot be pushed onto it either")
	check(w.path_step(wolf, p.pos, 12) == Vector2i.ZERO, "its pathfinding does not route over the exit")
	var maps: Dictionary = all_maps()
	for name in maps:
		var m = maps[name]
		var clear := true
		for s in m.spawns:
			if m.exits.has(s["pos"]):
				clear = false
		check(clear, "no creature starts on an exit in %s" % name)


func test_exploration() -> void:
	var m = GameMap.new(60, 40)
	var w = World.new(1, m)
	var p = w.spawn_player(Vector2i(5, 5))
	check(w.is_explored(Vector2i(5, 5)) and w.is_explored(Vector2i(5 + Data.SIGHT, 5 + Data.SIGHT)), "what is in sight at the start is known")
	check(not w.is_explored(Vector2i(5 + Data.SIGHT + 1, 5)) and not w.is_explored(Vector2i(50, 30)), "what is out of sight is not")
	check(not w.is_explored(Vector2i(-1, 0)) and not w.is_explored(Vector2i(60, 0)), "nothing outside the map is ever known")
	var before: float = w.explored_share()
	check(before > 0.0 and before < 0.2, "a new character has seen a small part of the map (%.3f)" % before)
	for i in range(12):
		w.try_move(p, Vector2i(1, 0))
		run(w, p.move_delay)
	check(p.pos.x == 17 and w.is_explored(Vector2i(17 + Data.SIGHT, 5)), "walking reveals the map ahead")
	check(w.explored_share() > before, "and the known share grows")
	check(w.is_explored(Vector2i(5, 5)), "what was seen stays known after walking away")
	check(w.reveal() == 0, "standing still reveals nothing new")
	var share: float = w.explored_share()
	var text: String = JSON.stringify(w.save_state())
	var w2 = World.new(1, GameMap.new(60, 40))
	w2.spawn_player(Vector2i(5, 5))
	w2.load_state(JSON.parse_string(text))
	check(is_equal_approx(w2.explored_share(), share) and w2.is_explored(Vector2i(17 + Data.SIGHT, 5)), "the explored map is saved")
	# Each map keeps its own record.
	var lw = linked_world()
	var field_share: float = lw.explored_share()
	lw.travel("cave", Vector2i(3, 3))
	check(lw.explored.has("cave") and lw.explored.has("overworld"), "each map has its own record")
	check(lw.explored_share() != field_share or lw.map.name == "cave", "and its own share")
	lw.travel("overworld", Vector2i(10, 10))
	check(is_equal_approx(lw.explored_share(), field_share) or lw.explored_share() > field_share, "coming back finds the old map still known")
	# A save from a differently sized map is ignored rather than trusted.
	var w3 = World.new(1, GameMap.new(20, 20))
	w3.spawn_player(Vector2i(5, 5))
	w3.load_state(JSON.parse_string(text))
	check(w3.explored["overworld"].size() == 400, "a record of the wrong size is thrown away")


func test_map_generation() -> void:
	var m = MapGen.generate(42)
	check(not m.is_blocked(m.spawn), "spawn is walkable")
	check(m.is_safe(m.spawn), "spawn is inside the town")
	var reach: Dictionary = MapGen.reachable(m, m.spawn)
	check(reach.size() > m.width * m.height / 2, "most of the map is reachable from the spawn")
	var hostile := 0
	var all_ok := true
	for s in m.spawns:
		if not reach.has(s["pos"]):
			all_ok = false
		if s["template"] != "adventurer" and Data.NPCS[s["template"]]["hostile"]:
			hostile += 1
			if m.is_safe(s["pos"]):
				all_ok = false
	check(all_ok, "every creature spawn is reachable and hostiles start outside the town")
	check(hostile >= 20, "the wilderness is populated (%d)" % hostile)


## docs/SPEED.md S1: with far_events off, a fight in another zone leaves
## nothing in w.events, and ends just as it does with them on; the
## player's zone is stepped first.
func test_far_events() -> void:
	var ends: Array[String] = []
	var far_counts: Array[int] = []
	for far in [true, false]:
		var w = open_world(3)
		var m = GameMap.new(30, 30)
		m.name = "far_field"
		m.spawn = Vector2i(2, 2)
		w.add_zone(m)
		w.far_events = far
		# The far field must run (S1's events), not be in outline (S7).
		w.outline_on = false
		var home: String = w.map.name
		w._use_zone("far_field")
		var a = adventurer_at(w, Vector2i(10, 10), "warrior", 5)
		var wolf = w.spawn_npc("wolf", Vector2i(12, 10))
		w._use_zone(home)
		check(w._zone_order()[0] == w.player.zone, "the player's zone is stepped first")
		var from_far := 0
		for t in range(200):
			w.step()
			for ev in w.events:
				if str(ev.get("zone", "")) == "far_field":
					from_far += 1
			w.events.clear()
		far_counts.append(from_far)
		w._use_zone("far_field")
		ends.append(snapshot(w))
		w._use_zone(home)
	check(far_counts[0] > 0, "with far events on, the fight there is reported (%d events)" % far_counts[0])
	check(far_counts[1] == 0, "with them off, nothing from that zone (%d)" % far_counts[1])
	check(ends[0] == ends[1], "and the fight ends the same either way")


## docs/SPEED.md S2: timers are "ready at tick N", so a zone's tick counts
## nothing down: no "-= 1" in _step_zone or _tick_effects, and no old
## countdown fields anywhere in the world or the bodies.
func test_no_countdowns() -> void:
	var src: String = FileAccess.get_file_as_string("res://sim/world.gd")
	var body := ""
	for name in ["func _step_zone(", "func _tick_effects(", "func _tick_respawn("]:
		var from: int = src.find(name)
		var to: int = src.find("\nfunc ", from + 1)
		body += src.substr(from, to - from)
	check(not body.contains("-= 1"), "the zone's tick counts nothing down")
	var old := false
	for f in ["res://sim/world.gd", "res://sim/entity.gd"]:
		var text: String = FileAccess.get_file_as_string(f)
		for field in ["move_cd", "attack_cd", "cast_cd", "item_cd", "respawn_in"]:
			# Only the save's keys keep the old names (in quotes).
			for line in text.split("\n"):
				if line.contains(field) and not line.contains("\"" + field + "\"") and not line.strip_edges().begins_with("#"):
					old = true
	check(not old, "no countdown fields are left, only the save's keys")

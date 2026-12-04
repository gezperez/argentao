extends SceneTree
## Builds the whole world from sim/world_spec.gd into maps/:
##   godot --headless --path . --script res://tools/build_maps.gd
## One file per area and per dungeon floor, plus maps/world.json, the index
## the game loads. The map files are plain JSON and can be edited by hand,
## but a rebuild overwrites them.

const MapGen = preload("res://sim/map_gen.gd")
const DungeonGen = preload("res://sim/dungeon_gen.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const WorldSpec = preload("res://sim/world_spec.gd")
const Tiles = preload("res://sim/tiles.gd")
const CityGen = preload("res://sim/city_gen.gd")
const TownDressing = preload("res://sim/town_dressing.gd")

const SEED := 20261130
## Dungeons added after the world was first built (docs/MAPS.md step 7), in
## the order they came: each takes a seed of its own (see the dungeons loop).
const LATE_DUNGEONS: Array[String] = ["undercroft", "bog_warrens", "wreckers_cave", "coiled_temple"]
const DIR := "res://maps/"


func _init() -> void:
	var maps := {}
	var i := 0
	for id in WorldSpec.AREAS:
		if WorldSpec.AREAS[id]["biome"] == "sea":
			maps[id] = MapGen.generate_sea(SEED + i * 101, WorldSpec.AREAS[id], id)
		elif WorldSpec.AREAS[id].get("district", false):
			# A capital's district, laid out by hand (docs/MAPS.md 8).
			maps[id] = CityGen.build(id, WorldSpec.AREAS[id])
		else:
			maps[id] = MapGen.generate(SEED + i * 101, WorldSpec.AREAS[id], id)
		i += 1

	# Open edges: each open edge tile leads to the tile just inside the same
	# spot of the neighbour's opposite edge (both areas share the pattern, so
	# that spot is open too). A crossing is kept only when its edge tile can
	# be walked to on both sides; otherwise both ends are closed with trees.
	var reach := {}
	for id in WorldSpec.AREAS:
		reach[id] = MapGen.reachable_water(maps[id], maps[id].spawn) if maps[id].biome == "sea" else MapGen.reachable(maps[id], maps[id].spawn)
	var crossings := 0
	for id in WorldSpec.AREAS:
		var here = maps[id]
		var open: Dictionary = here.get_meta("edge_open")
		var sides: Dictionary = WorldSpec.neighbours(id)
		for side in open:
			var other: String = sides[side]
			var there = maps[other]
			for t in open[side]:
				var mirror: Vector2i = _mirror(t, side, there)
				if reach[id].has(t) and reach[other].has(mirror):
					here.exits[t] = {"to": other, "at": _arrival(t, side, there), "kind": "gate"}
					crossings += 1
				elif here.biome != "sea":
					# Closed with trees (a city's districts with wall), but a
					# river's mouth stays water.
					for pair in [[here, t], [there, mirror]]:
						var mm = pair[0]
						if mm.get_tile(pair[1]) != Tiles.WATER:
							mm.set_tile(pair[1], Tiles.WALL if mm.biome == "city" else (Tiles.PINE if mm.biome in MapGen.SNOW_BIOMES else Tiles.TREE))

	# Training grounds (PLAN 7.3a): a road inside each starting city's walls
	# leads out to its grounds' camp, and back.
	for id in WorldSpec.AREAS:
		var g: String = WorldSpec.AREAS[id].get("grounds", "")
		if g == "" or not maps.has(g):
			continue
		var city = maps[id]
		var fields = maps[g]
		var road := Vector2i(city.safe_rect.position.x + 2, city.safe_rect.position.y + 2)
		var back := Vector2i(fields.safe_rect.position.x + 2, fields.safe_rect.position.y + 2)
		if city.has_meta("postern"):
			# A district's postern in its wall (docs/MAPS.md 8).
			road = city.get_meta("postern")[0]
			city.exits[road] = {"to": g, "at": back + Vector2i(1, 0), "kind": "path"}
			fields.set_tile(back, Tiles.ROAD)
			fields.set_tile(back + Vector2i(1, 0), Tiles.FLOOR)
			fields.spawns = fields.spawns.filter(func(s): return s["pos"] != back and s["pos"] != back + Vector2i(1, 0))
			fields.exits[back] = {"to": id, "at": city.get_meta("postern")[1], "kind": "path"}
			continue
		for m in [[city, road], [fields, back]]:
			m[0].set_tile(m[1], Tiles.ROAD)
			m[0].set_tile(m[1] + Vector2i(1, 0), Tiles.FLOOR)
			m[0].spawns = m[0].spawns.filter(func(s): return s["pos"] != m[1] and s["pos"] != m[1] + Vector2i(1, 0))
		city.exits[road] = {"to": g, "at": back + Vector2i(1, 0), "kind": "path"}
		fields.exits[back] = {"to": id, "at": road + Vector2i(1, 0), "kind": "path"}

	# Docks (PLAN 7.10 M3): a dock inside each harbour town leads out to sea
	# (with a ship), to a water tile by the named edge; that tile leads back.
	for id in WorldSpec.AREAS:
		var docks: Dictionary = WorldSpec.AREAS[id].get("docks", {})
		for sea_id in docks:
			if not maps.has(sea_id):
				continue
			var town = maps[id]
			var sea = maps[sea_id]
			var dock := Vector2i(town.safe_rect.end.x - 3, town.safe_rect.position.y + 2)
			var landing: Vector2i = dock + Vector2i(-1, 0)
			if town.has_meta("dock"):
				# A district's own dock: the end of its pier (docs/MAPS.md 8).
				dock = town.get_meta("dock")[0]
				landing = town.get_meta("dock")[1]
			else:
				town.set_tile(dock, Tiles.ROAD)
				town.set_tile(landing, Tiles.FLOOR)
			town.spawns = town.spawns.filter(func(s): return s["pos"] != dock and s["pos"] != landing)
			var side: String = docks[sea_id][0]
			var along: int = int(docks[sea_id][1])
			var at := Vector2i(3 if side == "west" else sea.width - 4, along)
			if side == "north" or side == "south":
				at = Vector2i(along, 3 if side == "north" else sea.height - 4)
			sea.set_tile(at, Tiles.WATER)
			town.exits[dock] = {"to": sea_id, "at": at, "kind": "dock"}
			sea.exits[at] = {"to": id, "at": landing, "kind": "dock"}

	# A capital's gates (docs/MAPS.md 8): each gate of the walled city on the
	# moor leads into the district on that side, and that district's gate
	# back out in front of it.
	for id in WorldSpec.AREAS:
		var city: Dictionary = WorldSpec.AREAS[id].get("city", {})
		if city.is_empty():
			continue
		var moor = maps[id]
		var gates: Dictionary = moor.get_meta("city_gates")
		for side in city:
			var district = maps[city[side]]
			var g: Array = district.get_meta("gate")
			var outside: Vector2i = gates[side] + WorldSpec.SIDES[side]
			# "city": a city gate, joining the moor's landmass to the city's.
			moor.exits[gates[side]] = {"to": district.name, "at": g[1], "kind": "city"}
			district.exits[g[0]] = {"to": id, "at": outside, "kind": "city"}

	# Dungeons: the entrance leads to floor 1's stairs up; each floor's stairs
	# down lead to the next floor's stairs up, and back.
	var dungeons: Array = []
	var k := 0
	for id in WorldSpec.AREAS:
		var dungeon_id: String = WorldSpec.AREAS[id]["dungeon"]
		if dungeon_id == "":
			continue
		var area = maps[id]
		var floors: Array = []
		# Dungeons added later take seeds of their own, so the ones before
		# them keep their floors exactly.
		var late: int = LATE_DUNGEONS.find(dungeon_id)
		var dk: int = k if late < 0 else 1000 + late
		for n in range(1, WorldSpec.DUNGEONS[dungeon_id]["floors"].size() + 1):
			floors.append(DungeonGen.generate(SEED + 5000 + dk * 31 + n, dungeon_id, n))
			floors[-1].landmass = area.landmass
		if late < 0:
			k += 1
		var entrance: Vector2i = area.get_meta("entrance")
		area.exits[entrance] = {"to": floors[0].name, "at": floors[0].spawn, "kind": "entrance"}
		floors[0].exits[floors[0].spawn] = {"to": area.name, "at": entrance, "kind": "up"}
		# A second way in (MAPS 11.2): to floor 1's second stairs up.
		if area.has_meta("entrance2") and floors[0].has_meta("up2"):
			var e2: Vector2i = area.get_meta("entrance2")
			var up2: Vector2i = floors[0].get_meta("up2")
			area.exits[e2] = {"to": floors[0].name, "at": up2, "kind": "entrance"}
			floors[0].exits[up2] = {"to": area.name, "at": e2, "kind": "up"}
		# Nobody stands on an entrance (one inside a town may meet a spot).
		area.spawns = area.spawns.filter(func(s): return not area.exits.has(s["pos"]) or area.exits[s["pos"]]["kind"] != "entrance")
		for n in range(floors.size() - 1):
			var down: Vector2i = floors[n].get_meta("down")
			floors[n].exits[down] = {"to": floors[n + 1].name, "at": floors[n + 1].spawn, "kind": "down"}
			floors[n + 1].exits[floors[n + 1].spawn] = {"to": floors[n].name, "at": down, "kind": "up"}
		var names: Array = []
		for f in floors:
			maps[f.name] = f
			names.append(f.name)
		var first: Array = WorldSpec.DUNGEONS[dungeon_id]["floors"][0]["levels"]
		var final: Array = WorldSpec.DUNGEONS[dungeon_id]["floors"][-1]["levels"]
		dungeons.append({
			"id": dungeon_id, "title": WorldSpec.DUNGEONS[dungeon_id]["title"], "entrance": id,
			"floors": names, "levels": [int(first[0]), int(final[1])],
		})

	# Lights, dressing and paths for the dressed towns (POLISH PO21).
	TownDressing.apply(maps)

	# Write every map, then the index; remove map files no longer in the world.
	# MAPS_OUT=/a/folder/ writes them there instead, to compare a change
	# before it replaces maps/.
	var out: String = OS.get_environment("MAPS_OUT") if OS.get_environment("MAPS_OUT") != "" else DIR
	DirAccess.make_dir_recursive_absolute(out)
	var ok := true
	for id in maps:
		ok = MapLoader.save_file(maps[id], out + id + ".json") and ok
	var areas: Array = []
	for id in WorldSpec.AREAS:
		var a: Dictionary = WorldSpec.AREAS[id]
		areas.append({
			"id": id, "title": a["title"], "landmass": a["landmass"], "grid": a["grid"], "levels": a["levels"],
			"biome": a["biome"], "town": a["town"], "dungeon": a["dungeon"], "harbour": a.get("harbour", false),
		})
	# Each zone's summary, so the far world can run without its map (S7c).
	var zones := {}
	for id in maps:
		zones[id] = MapLoader.summary(maps[id])
	var index := {
		"start": WorldSpec.START, "landmasses": WorldSpec.LANDMASSES,
		"areas": areas, "dungeons": dungeons, "maps": maps.keys(), "zones": zones,
	}
	var f := FileAccess.open(out + "world.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(index, "\t"))
	f.close()
	var stale := 0
	for file in DirAccess.get_files_at(out):
		if file.ends_with(".json") and file != "world.json" and not maps.has(file.get_basename()):
			DirAccess.remove_absolute(out + file)
			stale += 1
	print("%d maps written (%d areas, %d dungeon floors), %d edge crossings, %d stale files removed" % [
		maps.size(), WorldSpec.AREAS.size(), maps.size() - WorldSpec.AREAS.size(), crossings, stale])
	quit(0 if ok else 1)


## The edge tile of `there` facing edge tile `t` on side `side` of this area.
static func _mirror(t: Vector2i, side: String, there) -> Vector2i:
	match side:
		"north":
			return Vector2i(t.x, there.height - 1)
		"south":
			return Vector2i(t.x, 0)
		"west":
			return Vector2i(there.width - 1, t.y)
		_:
			return Vector2i(0, t.y)


## Where a step through edge tile `t` on side `side` lands in `there`.
static func _arrival(t: Vector2i, side: String, there) -> Vector2i:
	match side:
		"north":
			return Vector2i(t.x, there.height - 2)
		"south":
			return Vector2i(t.x, 1)
		"west":
			return Vector2i(there.width - 2, t.y)
		_:
			return Vector2i(1, t.y)

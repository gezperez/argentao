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

const SEED := 20261130
const DIR := "res://maps/"


func _init() -> void:
	var maps := {}
	var i := 0
	for id in WorldSpec.AREAS:
		maps[id] = MapGen.generate(SEED + i * 101, WorldSpec.AREAS[id], id)
		i += 1

	# Gates: each edge tile leads to the matching tile one step inside the
	# neighbour's opposite gate. All areas are the same size, so the tiles
	# line up.
	for id in WorldSpec.AREAS:
		var here = maps[id]
		var gates: Dictionary = here.get_meta("gate_tiles")
		var sides: Dictionary = WorldSpec.neighbours(id)
		for side in gates:
			var there = maps[sides[side]]
			for t in gates[side]:
				here.exits[t] = {"to": there.name, "at": _arrival(t, side, there), "kind": "gate"}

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
		for n in range(1, WorldSpec.DUNGEONS[dungeon_id]["floors"].size() + 1):
			floors.append(DungeonGen.generate(SEED + 5000 + k * 31 + n, dungeon_id, n))
		k += 1
		var entrance: Vector2i = area.get_meta("entrance")
		area.exits[entrance] = {"to": floors[0].name, "at": floors[0].spawn, "kind": "entrance"}
		floors[0].exits[floors[0].spawn] = {"to": area.name, "at": entrance, "kind": "up"}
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

	# Write every map, then the index; remove map files no longer in the world.
	DirAccess.make_dir_recursive_absolute(DIR)
	var ok := true
	for id in maps:
		ok = MapLoader.save_file(maps[id], DIR + id + ".json") and ok
	var areas: Array = []
	for id in WorldSpec.AREAS:
		var a: Dictionary = WorldSpec.AREAS[id]
		areas.append({
			"id": id, "title": a["title"], "grid": a["grid"], "levels": a["levels"],
			"biome": a["biome"], "town": a["town"], "dungeon": a["dungeon"],
		})
	var index := {
		"start": WorldSpec.START, "grid": [WorldSpec.GRID.x, WorldSpec.GRID.y],
		"areas": areas, "dungeons": dungeons, "maps": maps.keys(),
	}
	var f := FileAccess.open(DIR + "world.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(index, "\t"))
	f.close()
	var stale := 0
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".json") and file != "world.json" and not maps.has(file.get_basename()):
			DirAccess.remove_absolute(DIR + file)
			stale += 1
	print("%d maps written (%d areas, %d dungeon floors), %d stale files removed" % [
		maps.size(), WorldSpec.AREAS.size(), maps.size() - WorldSpec.AREAS.size(), stale])
	quit(0 if ok else 1)


## Where a step through gate tile `t` on side `side` lands in `there`.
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

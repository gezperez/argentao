extends SceneTree
## Regenerates the shipped map files:
##   godot --headless --path . --script res://tools/build_maps.gd
## The files in maps/ are plain JSON and can also be edited by hand.

const MapGen = preload("res://sim/map_gen.gd")
const DungeonGen = preload("res://sim/dungeon_gen.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Tiles = preload("res://sim/tiles.gd")

const SEED := 20261130


func _init() -> void:
	var over = MapGen.generate(SEED)
	var crypt = DungeonGen.generate(SEED + 1)

	# Put the crypt entrance out in the Barrowlands, the hardest ring, where
	# the land around it already matches what waits below.
	var reach: Dictionary = MapGen.reachable(over, over.spawn)
	var used := {}
	for s in over.spawns:
		used[s["pos"]] = true
	var entrance := Vector2i(-1, -1)
	for y in range(over.height):
		for x in range(over.width):
			var p := Vector2i(x, y)
			var d: int = maxi(absi(x - over.spawn.x), absi(y - over.spawn.y))
			if entrance.x < 0 and reach.has(p) and not used.has(p) and d >= 38 and d <= 44 and x > over.spawn.x:
				entrance = p
	over.set_tile(entrance, Tiles.STAIRS)
	over.exits[entrance] = {"to": crypt.name, "at": crypt.spawn}
	crypt.exits[crypt.spawn] = {"to": over.name, "at": entrance}

	DirAccess.make_dir_recursive_absolute("res://maps")
	var ok: bool = MapLoader.save_file(over, "res://maps/overworld.json")
	ok = MapLoader.save_file(crypt, "res://maps/crypt.json") and ok
	print("overworld %dx%d, crypt entrance at %s" % [over.width, over.height, entrance])
	print("crypt %dx%d, %d creatures" % [crypt.width, crypt.height, crypt.spawns.size()])
	quit(0 if ok and entrance.x >= 0 else 1)

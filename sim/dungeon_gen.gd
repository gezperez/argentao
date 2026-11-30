extends RefCounted
## Dungeon floor generator: rooms joined by corridors. The first room holds
## the stairs up (where the floor is entered); the last holds the stairs down
## or, on the last floor, the boss. tools/build_maps.gd links the stairs.

const GameMap = preload("res://sim/game_map.gd")
const Tiles = preload("res://sim/tiles.gd")
const WorldSpec = preload("res://sim/world_spec.gd")


## Builds floor `n` (from 1) of dungeon `dungeon_id`. The returned map's
## `spawn` is the stairs up; when it is not the last floor, the meta value
## "down" holds the stairs down.
static func generate(seed_value: int, dungeon_id: String, n: int, w: int = 48, h: int = 40):
	var spec: Dictionary = WorldSpec.DUNGEONS[dungeon_id]
	var floors: Array = spec["floors"]
	var here: Dictionary = floors[n - 1]
	var last: bool = n == floors.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m = GameMap.new(w, h)
	m.name = WorldSpec.floor_id(dungeon_id, n)
	m.title = spec["title"]
	m.kind = "floor"
	m.dungeon = dungeon_id
	m.floor = n
	m.levels = Vector2i(int(here["levels"][0]), int(here["levels"][1]))
	m.cells.fill(Tiles.WALL)

	var rooms: Array[Rect2i] = []
	var tries := 0
	while rooms.size() < int(here["rooms"]) and tries < 400:
		tries += 1
		var size := Vector2i(rng.randi_range(5, 9), rng.randi_range(4, 7))
		var at := Vector2i(rng.randi_range(1, w - size.x - 2), rng.randi_range(1, h - size.y - 2))
		var room := Rect2i(at, size)
		var clear := true
		for other in rooms:
			if other.grow(1).intersects(room):
				clear = false
				break
		if clear:
			rooms.append(room)

	for room in rooms:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				m.set_tile(Vector2i(x, y), Tiles.FLOOR)
	for i in range(1, rooms.size()):
		var a: Vector2i = rooms[i - 1].get_center()
		var b: Vector2i = rooms[i].get_center()
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			m.set_tile(Vector2i(x, a.y), Tiles.FLOOR)
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			m.set_tile(Vector2i(b.x, y), Tiles.FLOOR)

	m.spawn = rooms[0].get_center()
	m.set_tile(m.spawn, Tiles.STAIRS_UP)
	var final_room: Rect2i = rooms[rooms.size() - 1]
	var taken := {m.spawn: true, final_room.get_center(): true}
	if not last:
		m.set_tile(final_room.get_center(), Tiles.STAIRS)
		m.set_meta("down", final_room.get_center())

	var kinds: Array = here["creatures"]
	for i in range(1, rooms.size() - 1):
		for k in range(rng.randi_range(1, 2)):
			_put(m, rng, rooms[i], taken, str(kinds[(i + k) % kinds.size()]))
	if last:
		m.spawns.append({"template": here["boss"], "pos": final_room.get_center()})
	_put(m, rng, final_room, taken, str(kinds[kinds.size() - 1]))
	_put(m, rng, final_room, taken, str(kinds[kinds.size() - 1]))
	return m


static func _put(m, rng: RandomNumberGenerator, room: Rect2i, taken: Dictionary, template: String) -> void:
	for attempt in range(40):
		var p := Vector2i(
			rng.randi_range(room.position.x, room.end.x - 1),
			rng.randi_range(room.position.y, room.end.y - 1)
		)
		if not taken.has(p):
			taken[p] = true
			m.spawns.append({"template": template, "pos": p})
			return

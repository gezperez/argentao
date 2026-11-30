extends RefCounted
## Deterministic rooms-and-corridors dungeon. The first room holds the stairs
## out, the last room holds the boss.

const GameMap = preload("res://sim/game_map.gd")
const Tiles = preload("res://sim/tiles.gd")


static func generate(seed_value: int, w: int = 48, h: int = 40):
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m = GameMap.new(w, h)
	m.name = "crypt"
	m.title = "the Sunken Crypt"
	m.cells.fill(Tiles.WALL)

	var rooms: Array[Rect2i] = []
	var tries := 0
	while rooms.size() < 9 and tries < 400:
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
	m.set_tile(m.spawn, Tiles.STAIRS)

	var taken := {m.spawn: true}
	for i in range(1, rooms.size() - 1):
		for n in range(rng.randi_range(1, 2)):
			_put(m, rng, rooms[i], taken, ["skeleton", "ghoul", "wraith"][(i + n) % 3])
	var last: Rect2i = rooms[rooms.size() - 1]
	taken[last.get_center()] = true
	m.spawns.append({"template": "bone_knight", "pos": last.get_center()})
	_put(m, rng, last, taken, "ghoul")
	_put(m, rng, last, taken, "ghoul")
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

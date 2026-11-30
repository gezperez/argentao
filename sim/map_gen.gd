extends RefCounted
## Deterministic overworld generator: a walled town in the middle of a wilderness.

const GameMap = preload("res://sim/game_map.gd")
const Tiles = preload("res://sim/tiles.gd")

const TOWN_W := 22
const TOWN_H := 14
## Rings of land around the town, easiest nearest. Creatures are placed
## only inside their ring, so a new character can stay near town and walk
## out to harder land as it levels.
const REGIONS := [
	{"name": "Valemoor", "until": 11, "levels": "safe"},
	{"name": "The Meadows", "until": 20, "levels": "1-2"},
	{"name": "Greywood", "until": 32, "levels": "3-6"},
	{"name": "The Barrowlands", "until": 999, "levels": "9+"},
]
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]


static func generate(seed_value: int, w: int = 96, h: int = 96):
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m = GameMap.new(w, h)
	m.name = "overworld"
	m.title = "Valemoor"

	_blobs(m, rng, Tiles.DIRT, 14, 2, 5)
	_blobs(m, rng, Tiles.WATER, 7, 2, 4)

	for y in range(h):
		for x in range(w):
			var p := Vector2i(x, y)
			var edge: bool = x == 0 or y == 0 or x == w - 1 or y == h - 1
			if edge:
				m.set_tile(p, Tiles.TREE)
			elif m.get_tile(p) == Tiles.GRASS and rng.randf() < 0.07:
				m.set_tile(p, Tiles.TREE)

	# A few outcrops of ore rock out in the wilds.
	for i in range(8):
		var c := Vector2i(rng.randi_range(6, w - 7), rng.randi_range(6, h - 7))
		for n in range(3):
			var p: Vector2i = c + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			if m.get_tile(p) == Tiles.GRASS or m.get_tile(p) == Tiles.DIRT:
				m.set_tile(p, Tiles.ORE)

	var town := Rect2i((w - TOWN_W) / 2, (h - TOWN_H) / 2, TOWN_W, TOWN_H)
	_build_town(m, town)
	m.safe_rect = town
	m.spawn = town.position + town.size / 2

	var reach: Dictionary = reachable(m, m.spawn)
	var open: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			var p := Vector2i(x, y)
			if reach.has(p) and not town.grow(2).has_point(p):
				open.append(p)

	m.spawns.append({"template": "merchant", "pos": m.spawn + Vector2i(3, -2)})
	m.spawns.append({"template": "banker", "pos": m.spawn + Vector2i(-4, -2)})
	m.spawns.append({"template": "warden", "pos": m.spawn + Vector2i(0, -4)})
	m.spawns.append({"template": "smith", "pos": m.spawn + Vector2i(6, 3)})
	var taken := {}
	m.regions = REGIONS.duplicate(true)
	# The Meadows (levels 1-2).
	_scatter(m, rng, open, taken, "rat", 14, 12, 20)
	_scatter(m, rng, open, taken, "beetle", 10, 12, 20)
	_scatter(m, rng, open, taken, "wolf", 12, 14, 20)
	# Greywood (levels 3-6).
	_scatter(m, rng, open, taken, "boar", 9, 21, 32)
	_scatter(m, rng, open, taken, "bandit", 10, 21, 32)
	_scatter(m, rng, open, taken, "spider", 7, 25, 32)
	_scatter(m, rng, open, taken, "bandit_archer", 5, 25, 32)
	# The Barrowlands (level 9 and up).
	_scatter(m, rng, open, taken, "skeleton", 9, 33, 200)
	_scatter(m, rng, open, taken, "hedge_mage", 6, 33, 200)
	return m


## Flood fill over walkable tiles. Returns a set as {Vector2i: true}.
static func reachable(m, start: Vector2i) -> Dictionary:
	var seen := {}
	if m.is_blocked(start):
		return seen
	seen[start] = true
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = p + d
			if not seen.has(n) and not m.is_blocked(n):
				seen[n] = true
				queue.append(n)
	return seen


static func _blobs(m, rng: RandomNumberGenerator, tile: int, count: int, rmin: int, rmax: int) -> void:
	for i in range(count):
		var c := Vector2i(rng.randi_range(4, m.width - 5), rng.randi_range(4, m.height - 5))
		var r: int = rng.randi_range(rmin, rmax)
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				var dx: int = x - c.x
				var dy: int = y - c.y
				if dx * dx + dy * dy <= r * r - rng.randi_range(0, r):
					m.set_tile(Vector2i(x, y), tile)


static func _build_town(m, town: Rect2i) -> void:
	# Clear a dirt apron so the gates are never walled in by trees or water.
	var apron: Rect2i = town.grow(3)
	for y in range(apron.position.y, apron.end.y):
		for x in range(apron.position.x, apron.end.x):
			m.set_tile(Vector2i(x, y), Tiles.DIRT)
	for y in range(town.position.y, town.end.y):
		for x in range(town.position.x, town.end.x):
			var on_wall: bool = (
				x == town.position.x or y == town.position.y
				or x == town.end.x - 1 or y == town.end.y - 1
			)
			m.set_tile(Vector2i(x, y), Tiles.WALL if on_wall else Tiles.FLOOR)
	var cx: int = town.position.x + town.size.x / 2
	var cy: int = town.position.y + town.size.y / 2
	for o in [-1, 0]:
		m.set_tile(Vector2i(cx + o, town.position.y), Tiles.FLOOR)
		m.set_tile(Vector2i(cx + o, town.end.y - 1), Tiles.FLOOR)
		m.set_tile(Vector2i(town.position.x, cy + o), Tiles.FLOOR)
		m.set_tile(Vector2i(town.end.x - 1, cy + o), Tiles.FLOOR)


static func _scatter(
	m, rng: RandomNumberGenerator, open: Array[Vector2i], taken: Dictionary,
	template: String, count: int, dmin: int, dmax: int
) -> void:
	if open.is_empty():
		return
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 200:
		tries += 1
		var p: Vector2i = open[rng.randi_range(0, open.size() - 1)]
		if taken.has(p):
			continue
		var d: int = maxi(absi(p.x - m.spawn.x), absi(p.y - m.spawn.y))
		if d < dmin or d > dmax:
			continue
		taken[p] = true
		m.spawns.append({"template": template, "pos": p})
		placed += 1

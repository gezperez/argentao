extends RefCounted
## Area generator: one outdoor map of the world from its spec in
## sim/world_spec.gd. Biome ground and features, a walled town in the centre
## when the area has one, open edges on each side that touches a neighbouring
## area (IAO-style: most of the edge can be crossed, broken here and there by
## trees), a road from the middle of each such side to the centre, a dungeon
## entrance when the area has a dungeon, and the area's creatures.
## tools/build_maps.gd links the edges and entrances.

const GameMap = preload("res://sim/game_map.gd")
const Tiles = preload("res://sim/tiles.gd")
const WorldSpec = preload("res://sim/world_spec.gd")
const Data = preload("res://sim/data.gd")

const TOWN_W := 22
const TOWN_H := 14
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
## Tiles at each end of a shared edge that stay closed, so corners never
## lead anywhere.
const EDGE_CORNER := 3
## Adventurers placed in an area unless its spec says otherwise (P2; P4's
## roster and sessions replace this).
const ADVENTURERS_PER_AREA := 4
## Closed stretches along an open edge: how many, and how long.
const EDGE_BREAKS := Vector2i(2, 4)
const EDGE_BREAK_LEN := Vector2i(3, 9)
## Ground features by biome: [tree density, dirt patches, water patches].
const BIOMES := {
	"meadow": [0.07, 14, 7],
	"forest": [0.16, 10, 5],
	"moor": [0.04, 26, 6],
	"coast": [0.03, 8, 3],
	"marsh": [0.05, 12, 22],
	"rock": [0.02, 32, 2],
	"snow": [0.06, 10, 4],
	"snow_forest": [0.16, 6, 3],
	"ice": [0.03, 6, 10],
	"frozen_coast": [0.03, 6, 3],
	"desert": [0.0, 10, 2],
	"volcanic": [0.0, 8, 9],
	"plain": [0.03, 20, 4],
	"isle": [0.08, 8, 3],
}
## Biomes under snow: grass becomes snow and trees become snow-laden pines.
const SNOW_BIOMES: Array[String] = ["snow", "snow_forest", "ice", "frozen_coast"]
## The coast biome: rows of sea along each side with no neighbour, then a
## strip of beach.
const SEA_ROWS := 16
const BEACH_ROWS := 4


## `spec` is an entry of WorldSpec.AREAS; `area_id` its id. With no spec, the
## start area is built (handy for tests). Returns the map; for an area with a
## dungeon, `entrance` holds the entrance tile, and `edge_open` maps each side
## with a neighbour to its open edge tiles.
## A sea area (PLAN 7.10 M3): open water, islets with their creatures, and
## every shared edge open on the water.
static func generate_sea(seed_value: int, spec: Dictionary, area_id: String, w: int = 96, h: int = 96):
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m = GameMap.new(w, h)
	m.name = area_id
	m.title = spec["title"]
	m.kind = "area"
	m.levels = Vector2i(int(spec["levels"][0]), int(spec["levels"][1]))
	m.biome = "sea"
	m.town = ""
	m.grid = Vector2i(int(spec["grid"][0]), int(spec["grid"][1]))
	m.landmass = spec.get("landmass", "")
	m.cells.fill(Tiles.WATER)
	var land: Array[Vector2i] = []
	for i in range(9):
		var c := Vector2i(rng.randi_range(12, w - 13), rng.randi_range(12, h - 13))
		var r: int = rng.randi_range(3, 6)
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				var p := Vector2i(x, y)
				if (p - c).length_squared() <= r * r - rng.randi_range(0, r):
					m.set_tile(p, Tiles.SAND if (p - c).length_squared() > (r - 2) * (r - 2) else Tiles.GRASS)
					land.append(p)
	m.spawn = Vector2i(w / 2, h / 2)
	# Open lanes keep all the water one sea: a cross through the middle and
	# the rows the docks come in on (WorldSpec "docks").
	var lanes_y: Array = [h / 2]
	for town in WorldSpec.AREAS:
		var docks: Dictionary = WorldSpec.AREAS[town].get("docks", {})
		if docks.has(area_id):
			lanes_y.append(int(docks[area_id][1]))
	for x in range(w):
		for ly in lanes_y:
			m.set_tile(Vector2i(x, int(ly)), Tiles.WATER)
	for y in range(h):
		m.set_tile(Vector2i(w / 2, y), Tiles.WATER)
	# Whatever water the lanes do not reach is filled in as islet.
	var sea: Dictionary = reachable_water(m, m.spawn)
	for y in range(h):
		for x in range(w):
			var p := Vector2i(x, y)
			if m.get_tile(p) == Tiles.WATER and not sea.has(p):
				m.set_tile(p, Tiles.SAND)
				land.append(p)
	var edge_open := {}
	var neighbours: Dictionary = WorldSpec.neighbours(area_id)
	for side in neighbours:
		var tiles: Array[Vector2i] = []
		var length: int = w if side in ["north", "south"] else h
		for i in range(EDGE_CORNER, length - EDGE_CORNER):
			var t: Vector2i
			match side:
				"north": t = Vector2i(i, 0)
				"south": t = Vector2i(i, h - 1)
				"west": t = Vector2i(0, i)
				_: t = Vector2i(w - 1, i)
			if m.get_tile(t) == Tiles.WATER:
				tiles.append(t)
		edge_open[side] = tiles
	m.set_meta("edge_open", edge_open)
	var taken := {}
	for entry in spec["creatures"]:
		var placed := 0
		var tries := 0
		while placed < int(entry[1]) and tries < 400 and not land.is_empty():
			tries += 1
			var p: Vector2i = land[rng.randi_range(0, land.size() - 1)]
			if not taken.has(p) and not m.is_blocked(p):
				taken[p] = true
				m.spawns.append({"template": str(entry[0]), "pos": p})
				placed += 1
	return m


## Water tiles a ship can reach from `start`.
static func reachable_water(m, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = p + d
			if not seen.has(n) and m.in_bounds(n) and m.get_tile(n) == Tiles.WATER:
				seen[n] = true
				queue.append(n)
	return seen


static func generate(seed_value: int, spec: Dictionary = {}, area_id: String = "", w: int = 96, h: int = 96):
	if spec.is_empty():
		area_id = WorldSpec.START
		spec = WorldSpec.AREAS[area_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m = GameMap.new(w, h)
	m.name = area_id
	m.title = spec["title"]
	m.kind = "area"
	m.levels = Vector2i(int(spec["levels"][0]), int(spec["levels"][1]))
	m.biome = spec["biome"]
	m.town = spec["town"]
	m.grid = Vector2i(int(spec["grid"][0]), int(spec["grid"][1]))
	m.landmass = spec.get("landmass", "")
	m.harbour = spec.get("harbour", false)
	m.side = spec.get("side", "")
	var look: Array = BIOMES.get(m.biome, BIOMES["meadow"])

	_blobs(m, rng, Tiles.DIRT, int(look[1]), 2, 5)
	_blobs(m, rng, Tiles.WATER, int(look[2]), 2, 4)
	for y in range(h):
		for x in range(w):
			var p := Vector2i(x, y)
			var edge: bool = x == 0 or y == 0 or x == w - 1 or y == h - 1
			if edge:
				m.set_tile(p, Tiles.TREE)
			elif m.get_tile(p) == Tiles.GRASS and rng.randf() < float(look[0]):
				m.set_tile(p, Tiles.TREE)
	if m.biome in ["coast", "frozen_coast", "isle"]:
		_coast(m, WorldSpec.neighbours(area_id))
	# A few outcrops of ore rock.
	for i in range(8):
		var c := Vector2i(rng.randi_range(6, w - 7), rng.randi_range(6, h - 7))
		for n in range(3):
			var p: Vector2i = c + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			if m.get_tile(p) == Tiles.GRASS or m.get_tile(p) == Tiles.DIRT:
				m.set_tile(p, Tiles.ORE)

	var centre := Vector2i(w / 2, h / 2)
	var town := Rect2i((w - TOWN_W) / 2, (h - TOWN_H) / 2, TOWN_W, TOWN_H)
	if m.town != "":
		_build_town(m, town)
		m.safe_rect = town
	else:
		# A clearing at the centre where the roads meet.
		for y in range(centre.y - 3, centre.y + 3):
			for x in range(centre.x - 3, centre.x + 3):
				m.set_tile(Vector2i(x, y), Tiles.DIRT)
	m.spawn = town.position + town.size / 2 if m.town != "" else centre

	# Open edges and roads. Each side that touches a neighbour is opened
	# along most of its length, in a pattern both areas share (so a crossing
	# lines up with an open tile on the other side), and a road two tiles
	# wide runs from its middle in to the town wall or the clearing.
	var edge_open := {}
	var neighbours: Dictionary = WorldSpec.neighbours(area_id)
	for side in neighbours:
		_road(m, side, town if m.town != "" else Rect2i(centre - Vector2i(3, 3), Vector2i(6, 6)))
		edge_open[side] = _open_edge(m, side, edge_pattern(area_id, neighbours[side], w if side in ["north", "south"] else h))
	m.set_meta("edge_open", edge_open)

	var reach: Dictionary = reachable(m, m.spawn)
	var roads := {}
	for y in range(h):
		for x in range(w):
			if m.get_tile(Vector2i(x, y)) == Tiles.ROAD:
				roads[Vector2i(x, y)] = true

	# The dungeon entrance: a reachable, open tile well away from the centre
	# and off the roads, chosen the same way every time.
	if spec["dungeon"] != "":
		var best := Vector2i(-1, -1)
		for y in range(4, h - 4):
			for x in range(4, w - 4):
				var p := Vector2i(x, y)
				var d: int = maxi(absi(x - m.spawn.x), absi(y - m.spawn.y))
				if reach.has(p) and not roads.has(p) and d >= 26 and d <= 34 and m.get_tile(p) != Tiles.STAIRS:
					if best.x < 0 or (p.x + p.y * 7) % 13 == seed_value % 13:
						best = p
		m.set_tile(best, Tiles.STAIRS)
		m.set_meta("entrance", best)

	# Deserts: sand for grass, no trees. Volcanoes: ash, and lava for water.
	if m.biome in ["desert", "volcanic"]:
		for y in range(h):
			for x in range(w):
				var t := Vector2i(x, y)
				var tile: int = m.get_tile(t)
				if tile == Tiles.GRASS or (tile == Tiles.TREE and x > 0 and y > 0 and x < w - 1 and y < h - 1):
					m.set_tile(t, Tiles.SAND if m.biome == "desert" else Tiles.ASH)
				elif tile == Tiles.WATER and m.biome == "volcanic":
					m.set_tile(t, Tiles.LAVA)
	if m.biome in SNOW_BIOMES:
		for y in range(h):
			for x in range(w):
				var t := Vector2i(x, y)
				if m.get_tile(t) == Tiles.GRASS:
					m.set_tile(t, Tiles.SNOW)
				elif m.get_tile(t) == Tiles.TREE:
					m.set_tile(t, Tiles.PINE)

	var open: Array[Vector2i] = []
	var apron: Rect2i = town.grow(2) if m.town != "" else Rect2i(centre - Vector2i(4, 4), Vector2i(8, 8))
	# Creatures keep off the two outer rings, where travellers arrive.
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			var p := Vector2i(x, y)
			if reach.has(p) and not apron.has_point(p) and m.get_tile(p) != Tiles.STAIRS:
				open.append(p)

	if m.town != "":
		var folk: Array = spec["folk"]
		for i in range(folk.size()):
			m.spawns.append({"template": folk[i], "pos": m.spawn + WorldSpec.FOLK_SPOTS[i]})
	var taken := {}
	var near: int = 12 if m.town != "" else 6
	for entry in spec["creatures"]:
		_scatter(m, rng, open, taken, str(entry[0]), int(entry[1]), near, 200)
	# Adventurers hunting here (docs/PEOPLE.md P2): a few camps in the field.
	_scatter(m, rng, open, taken, "adventurer", int(spec.get("adventurers", ADVENTURERS_PER_AREA)), near, 40)
	# Townsfolk (docs/PEOPLE.md 3.2): four to ten, more in towns with more folk.
	if m.town != "":
		var inside: Array[Vector2i] = []
		for y in range(town.position.y + 1, town.end.y - 1):
			for x in range(town.position.x + 1, town.end.x - 1):
				var t := Vector2i(x, y)
				var used := false
				for sp in m.spawns:
					if sp["pos"] == t:
						used = true
				if not used and not m.is_blocked(t):
					inside.append(t)
		var count: int = clampi(3 + spec["folk"].size(), 4, 10)
		for i in range(count):
			if inside.is_empty():
				break
			var at: Vector2i = inside.pop_at(rng.randi_range(0, inside.size() - 1))
			m.spawns.append({"template": Data.TOWNSFOLK[rng.randi_range(0, Data.TOWNSFOLK.size() - 1)], "pos": at})
	# Herb patches (PLAN 7.3): many in green country, few in snow, sand and ash.
	var herbs: int = 30 if m.biome in ["meadow", "forest", "marsh", "moor", "plain"] else 10
	var placed := 0
	var guard := 0
	while placed < herbs and guard < herbs * 50 and not open.is_empty():
		guard += 1
		var p: Vector2i = open[rng.randi_range(0, open.size() - 1)]
		if m.get_tile(p) in [Tiles.GRASS, Tiles.DIRT, Tiles.SNOW, Tiles.SAND, Tiles.ASH] and not taken.has(p):
			m.set_tile(p, Tiles.HERB)
			taken[p] = true
			placed += 1
	return m


## Which tiles along the edge two areas share are open, the same for both
## (true = open). Seeded by the pair of area ids, so either area computes it.
static func edge_pattern(a: String, b: String, length: int) -> Array:
	var pair: Array = [a, b]
	pair.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s" % pair)
	var open: Array = []
	open.resize(length)
	for i in range(length):
		open[i] = i >= EDGE_CORNER and i < length - EDGE_CORNER
	for k in range(rng.randi_range(EDGE_BREAKS.x, EDGE_BREAKS.y)):
		var run: int = rng.randi_range(EDGE_BREAK_LEN.x, EDGE_BREAK_LEN.y)
		var at: int = rng.randi_range(EDGE_CORNER, length - EDGE_CORNER - run)
		for i in range(at, at + run):
			# The road in the middle always stays open.
			if absi(i - length / 2) > 2:
				open[i] = false
	return open


## Opens one side by `pattern`: open tiles and the tile just inside them are
## cleared to ground; closed ones are trees. Returns the open edge tiles.
static func _open_edge(m, side: String, pattern: Array) -> Array:
	var tiles: Array = []
	for i in range(pattern.size()):
		var edge: Vector2i
		var inside: Vector2i
		match side:
			"north":
				edge = Vector2i(i, 0)
				inside = Vector2i(i, 1)
			"south":
				edge = Vector2i(i, m.height - 1)
				inside = Vector2i(i, m.height - 2)
			"west":
				edge = Vector2i(0, i)
				inside = Vector2i(1, i)
			_:
				edge = Vector2i(m.width - 1, i)
				inside = Vector2i(m.width - 2, i)
		if not pattern[i]:
			m.set_tile(edge, Tiles.TREE)
			continue
		for t in [edge, inside]:
			if m.is_blocked(t):
				m.set_tile(t, Tiles.GRASS)
		tiles.append(edge)
	return tiles


## Lays a road two tiles wide from the middle of `side` in to `goal`.
static func _road(m, side: String, goal: Rect2i) -> void:
	var w: int = m.width
	var h: int = m.height
	var tiles: Array = []
	var cx: int = w / 2
	var cy: int = h / 2
	match side:
		"north":
			for y in range(0, goal.position.y):
				for x in [cx - 1, cx]:
					tiles.append(Vector2i(x, y))
		"south":
			for y in range(goal.end.y, h):
				for x in [cx - 1, cx]:
					tiles.append(Vector2i(x, y))
		"west":
			for x in range(0, goal.position.x):
				for y in [cy - 1, cy]:
					tiles.append(Vector2i(x, y))
		"east":
			for x in range(goal.end.x, w):
				for y in [cy - 1, cy]:
					tiles.append(Vector2i(x, y))
	for t in tiles:
		m.set_tile(t, Tiles.ROAD)


## Sea along every side without a neighbour, then a beach strip.
static func _coast(m, neighbours: Dictionary) -> void:
	for side in WorldSpec.SIDES:
		if neighbours.has(side):
			continue
		for depth in range(SEA_ROWS + BEACH_ROWS):
			var tile: int = Tiles.WATER if depth < SEA_ROWS else Tiles.DIRT
			var length: int = m.width if side in ["north", "south"] else m.height
			for i in range(length):
				var p: Vector2i
				match side:
					"north": p = Vector2i(i, depth)
					"south": p = Vector2i(i, m.height - 1 - depth)
					"west": p = Vector2i(depth, i)
					_: p = Vector2i(m.width - 1 - depth, i)
				# Only the sea's own rows go under water; the beach must not
				# cover sea already laid by another side.
				if tile == Tiles.WATER or m.get_tile(p) != Tiles.WATER:
					m.set_tile(p, tile)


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

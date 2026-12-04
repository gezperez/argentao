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
const Props = preload("res://sim/props.gd")

const TOWN_W := 22
const TOWN_H := 14
## A capital's walled city as seen from its moor (MAPS 8).
const CITY_W := 30
const CITY_H := 22
## Along the city wall, a tower this many tiles apart (and at every corner).
const TOWER_EVERY := 6
## Areas renamed after the world was first built, by their old id, so their
## shared edges and rivers come out as before.
const EDGE_ALIAS := {"thornhold_moor": "thornhold"}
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
	_space_trees(m, seed_value)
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
	# A capital (MAPS 8) shows as its walled city, its districts maps of
	# their own entered by its gates.
	var city: bool = spec.has("city")
	if city:
		town = Rect2i((w - CITY_W) / 2, (h - CITY_H) / 2, CITY_W, CITY_H)
		_build_city(m, town)
	elif m.town != "":
		_build_town(m, town)
		m.safe_rect = town
	else:
		# A clearing at the centre where the roads meet.
		for y in range(centre.y - 3, centre.y + 3):
			for x in range(centre.x - 3, centre.x + 3):
				m.set_tile(Vector2i(x, y), Tiles.DIRT)
	m.spawn = town.position + town.size / 2 if m.town != "" else centre
	if city:
		# Outside the south gate.
		m.spawn = Vector2i(town.position.x + town.size.x / 2, town.end.y + 1)
	var walled: bool = city or m.town != ""

	# Open edges and roads. Each side that touches a neighbour is opened
	# along most of its length, in a pattern both areas share (so a crossing
	# lines up with an open tile on the other side), and a road two tiles
	# wide runs from its middle in to the town wall or the clearing.
	var edge_open := {}
	var neighbours: Dictionary = WorldSpec.neighbours(area_id)
	for side in neighbours:
		_road(m, side, town if walled else Rect2i(centre - Vector2i(3, 3), Vector2i(6, 6)))
		edge_open[side] = _open_edge(m, side, edge_pattern(area_id, neighbours[side], w if side in ["north", "south"] else h))
	m.set_meta("edge_open", edge_open)
	if city:
		# The gates, in the middle of each side, opened after the roads.
		var gates := {}
		var mid := Vector2i(town.position.x + town.size.x / 2, town.position.y + town.size.y / 2)
		gates["north"] = Vector2i(mid.x, town.position.y)
		gates["south"] = Vector2i(mid.x, town.end.y - 1)
		gates["west"] = Vector2i(town.position.x, mid.y)
		gates["east"] = Vector2i(town.end.x - 1, mid.y)
		for side in gates:
			m.set_tile(gates[side], Tiles.ROAD)
			# The wall's gate stands on it; the way goes through the arch.
			m.remove_prop(gates[side])
			m.add_prop("town_gate", gates[side])
			# The ground in front of each gate stays open, roads or not.
			var out: Vector2i = gates[side] + WorldSpec.SIDES[side]
			if m.is_blocked(out):
				m.set_tile(out, Tiles.DIRT)
		m.set_meta("city_gates", gates)
	if m.biome in RIVER_BIOMES:
		_rivers(m, seed_value, area_id, neighbours, town.grow(5) if walled else Rect2i(centre - Vector2i(5, 5), Vector2i(10, 10)))
		_ford_gaps(m, m.spawn)

	var reach: Dictionary = reachable(m, m.spawn)
	var roads := {}
	for y in range(h):
		for x in range(w):
			if m.get_tile(Vector2i(x, y)) == Tiles.ROAD:
				roads[Vector2i(x, y)] = true

	# The dungeon entrance: a reachable, open tile well away from the centre
	# and off the roads, chosen the same way every time.
	if spec["dungeon"] != "":
		var dspec: Dictionary = WorldSpec.DUNGEONS[spec["dungeon"]]
		if dspec.get("in_town", false) and m.town != "":
			# Inside the town's walls, by its south-west corner (until a town
			# has districts: docs/MAPS.md 11.1).
			var at := Vector2i(town.position.x + 2, town.end.y - 3)
			m.set_tile(at, Tiles.STAIRS)
			m.set_meta("entrance", at)
		else:
			# One entrance anywhere in the ring; two, one in the north half and
			# one in the south.
			var halves: Array = [0] if int(dspec.get("entrances", 1)) < 2 else [-1, 1]
			for half in halves:
				var best := Vector2i(-1, -1)
				for y in range(4, h - 4):
					for x in range(4, w - 4):
						var p := Vector2i(x, y)
						var d: int = maxi(absi(x - m.spawn.x), absi(y - m.spawn.y))
						if half != 0 and signi(y - m.spawn.y) != half:
							continue
						if reach.has(p) and not roads.has(p) and d >= 26 and d <= 34 and m.get_tile(p) != Tiles.STAIRS:
							if best.x < 0 or (p.x + p.y * 7) % 13 == seed_value % 13:
								best = p
				m.set_tile(best, Tiles.STAIRS)
				m.set_meta("entrance2" if half == 1 else "entrance", best)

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
	var apron: Rect2i = town.grow(2) if walled else Rect2i(centre - Vector2i(4, 4), Vector2i(8, 8))
	# Creatures keep off the two outer rings, where travellers arrive.
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			var p := Vector2i(x, y)
			if reach.has(p) and not apron.has_point(p) and m.get_tile(p) != Tiles.STAIRS:
				open.append(p)

	if m.town != "":
		var folk: Array = spec["folk"]
		var built: Dictionary = {} if city or str(m.town).ends_with("Camp") else _town_buildings(m, folk)
		var keep_free: Dictionary = built.get("keep_free", {})
		for i in range(folk.size()):
			var at: Vector2i = m.spawn + WorldSpec.FOLK_SPOTS[i]
			if built.get("doors", {}).has(i):
				at = built["doors"][i]
			elif m.get_tile(at) == Tiles.WALL or keep_free.has(at):
				at = _nearest_free(m, at, keep_free)
			keep_free[at] = true
			m.spawns.append({"template": folk[i], "pos": at})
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
	if LANDMARKS:
		_landmarks(m, seed_value, apron, taken)
	return m


## Landmarks are switched on once the owner says yes to their sample
## (docs/maps/land-sample-2.png); until then a rebuild leaves them out.
const LANDMARKS := true


## Landmarks by climate (docs/MAPS.md 3.3), from props that exist: reeds on
## the shores and lily pads on the water in green country; a ring of
## standing stones on a moor; boulders in rock; bushes in meadows and woods;
## an oasis with palms, and cacti, in the desert. Its own dice; never on a
## road, stairs, a herb, anyone's spot, the edge rows or the town; and a
## blocking one only where it cuts nothing off (Props: one tile each).
static func _landmarks(m, seed_value: int, keep_out: Rect2i, taken: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 23 + 9
	var spots := {}
	for s in m.spawns:
		spots[s["pos"]] = true
	spots[m.spawn] = true
	var free := func(p: Vector2i) -> bool:
		return p.x >= 4 and p.y >= 4 and p.x < m.width - 4 and p.y < m.height - 4 and not keep_out.grow(2).has_point(p) \
			and not spots.has(p) and not taken.has(p) and m.prop_on(p) == Vector2i(-1, -1) \
			and m.get_tile(p) in [Tiles.GRASS, Tiles.DIRT, Tiles.SNOW, Tiles.SAND, Tiles.ASH]
	var put := func(kind: String, p: Vector2i) -> bool:
		if not free.call(p) or (Props.blocks_walk(kind) and not _cuts_nothing(m, p)):
			return false
		return m.add_prop(kind, p)
	var green: bool = m.biome in ["meadow", "forest", "moor", "marsh", "plain", "coast", "isle"]
	# Shores: reeds on land beside water, lily pads on still water by land.
	if green:
		for y in range(4, m.height - 4):
			for x in range(4, m.width - 4):
				var p := Vector2i(x, y)
				var wet := 0
				var dry := 0
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if m.get_tile(p + d) == Tiles.WATER:
						wet += 1
					elif not m.is_blocked(p + d):
						dry += 1
				if m.get_tile(p) == Tiles.WATER and dry > 0 and m.prop_on(p) == Vector2i(-1, -1) and rng.randf() < 0.12:
					m.add_prop("lily_pad", p)
				elif wet >= 1 and rng.randf() < (0.35 if m.biome == "marsh" else 0.18):
					put.call("reeds", p)
	var scatter := func(kind: String, count: int) -> void:
		for i in range(count * 8):
			if count <= 0:
				return
			if put.call(kind, Vector2i(rng.randi_range(4, m.width - 5), rng.randi_range(4, m.height - 5))):
				count -= 1
	match m.biome:
		"meadow", "plain":
			scatter.call("bush", 18)
		"forest", "isle":
			scatter.call("bush", 24)
		"moor":
			scatter.call("bush", 10)
			scatter.call("boulder", 8)
			# A ring of standing stones, somewhere open.
			for i in range(30):
				var c := Vector2i(rng.randi_range(12, m.width - 13), rng.randi_range(12, m.height - 13))
				if keep_out.grow(8).has_point(c):
					continue
				var ring: Array = []
				for k in range(8):
					var a: float = TAU * k / 8.0
					ring.append(c + Vector2i(roundi(cos(a) * 3.0), roundi(sin(a) * 3.0)))
				if ring.all(func(p): return free.call(p)):
					for p in ring:
						put.call("standing_stone", p)
					break
		"rock":
			for i in range(6):
				var c := Vector2i(rng.randi_range(8, m.width - 9), rng.randi_range(8, m.height - 9))
				for k in range(rng.randi_range(3, 6)):
					put.call("boulder", c + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2)))
		"desert":
			scatter.call("cactus", 16)
			# An oasis: a pool, palms round it.
			for i in range(30):
				var c := Vector2i(rng.randi_range(14, m.width - 15), rng.randi_range(14, m.height - 15))
				if keep_out.grow(10).has_point(c) or not free.call(c):
					continue
				for y in range(c.y - 2, c.y + 3):
					for x in range(c.x - 2, c.x + 3):
						var p := Vector2i(x, y)
						if (p - c).length_squared() <= 4 and free.call(p) and _cuts_nothing(m, p):
							m.set_tile(p, Tiles.WATER)
				for k in range(10):
					var a: float = TAU * k / 10.0
					put.call("palm", c + Vector2i(roundi(cos(a) * 4.0), roundi(sin(a) * 4.0)))
				break


## Whether blocking tile `p` keeps everything around it joined: the open
## tiles among its eight neighbours must form one chain (walking goes four
## ways, so the chain links neighbours next to each other in the ring).
static func _cuts_nothing(m, p: Vector2i) -> bool:
	var ring: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
	var open: Array[bool] = []
	for d in ring:
		open.append(m.in_bounds(p + d) and not m.is_blocked(p + d))
	# The ring's open runs, counting only runs that hold a side (not just a
	# corner: a corner alone is not a step away).
	var runs := 0
	for i in range(8):
		if open[i] and not open[(i + 7) % 8]:
			var j := i
			var side := false
			while open[j % 8] and j < i + 8:
				if (j % 8) % 2 == 0:
					side = true
				j += 1
			if side:
				runs += 1
	if open.all(func(o): return o):
		return true
	return runs <= 1

## Green country where rivers run (docs/MAPS.md 3.3).
const RIVER_BIOMES: Array[String] = ["meadow", "forest", "moor", "marsh", "plain"]
## How often a shared edge between two river biomes carries a river (in 100).
const RIVER_CHANCE := 40
## Tiles between fords along a river away from roads.
const FORD_EVERY := 26


## Where a river crosses the edge two areas share, the same for both: the
## tile along the edge, or -1 for none. Seeded by the pair of area ids.
static func river_crossing(a: String, b: String, length: int) -> int:
	var pair: Array = [EDGE_ALIAS.get(a, a), EDGE_ALIAS.get(b, b)]
	pair.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("river|%s|%s" % pair)
	if rng.randi_range(0, 99) >= RIVER_CHANCE:
		return -1
	var at: int = rng.randi_range(EDGE_CORNER + 6, length / 2 - 10)
	return at if rng.randi_range(0, 1) == 0 else length - 1 - at


## Rivers (docs/MAPS.md 3.3): water two tiles wide from each crossing shared
## with a neighbouring river area, bending around the town or clearing
## (`keep_out`). Two crossings are joined; a lone one runs into a lake.
## Where a road crosses, the road stays and a bridge stands on it; every
## FORD_EVERY tiles away from roads, a ford of walkable ground.
static func _rivers(m, seed_value: int, area_id: String, neighbours: Dictionary, keep_out: Rect2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 13 + 5
	var mouths: Array = []
	for side in neighbours:
		var other: String = neighbours[side]
		if not WorldSpec.AREAS[other]["biome"] in RIVER_BIOMES:
			continue
		var length: int = m.width if side in ["north", "south"] else m.height
		var at: int = river_crossing(area_id, other, length)
		if at < 0:
			continue
		match side:
			"north":
				mouths.append(Vector2i(at, 0))
			"south":
				mouths.append(Vector2i(at, m.height - 1))
			"west":
				mouths.append(Vector2i(0, at))
			_:
				mouths.append(Vector2i(m.width - 1, at))
	if mouths.is_empty():
		return
	var ends: Array = []
	if mouths.size() == 1:
		# A lone river ends in a lake away from the town.
		var lake := Vector2i(-1, -1)
		for i in range(40):
			var c := Vector2i(rng.randi_range(14, m.width - 15), rng.randi_range(14, m.height - 15))
			if not keep_out.grow(8).has_point(c) and (c - mouths[0]).length() > 20:
				lake = c
				break
		if lake.x < 0:
			return
		var r: int = rng.randi_range(4, 6)
		for y in range(lake.y - r, lake.y + r + 1):
			for x in range(lake.x - r, lake.x + r + 1):
				var p := Vector2i(x, y)
				if (p - lake).length_squared() <= r * r - rng.randi_range(0, r) and _river_may_take(m, p, keep_out) and m.get_tile(p) != Tiles.ROAD:
					m.set_tile(p, Tiles.WATER)
		ends = [[mouths[0], lake]]
	else:
		for i in range(1, mouths.size()):
			ends.append([mouths[0], mouths[i]])
	for e in ends:
		# Bend around the middle: through a waypoint pushed away from it.
		var mid: Vector2 = (Vector2(e[0]) + Vector2(e[1])) / 2.0
		var centre := Vector2(keep_out.get_center())
		var away: Vector2 = mid - centre
		if away.length() < 1.0:
			away = Vector2(1, 0).rotated(rng.randf() * TAU)
		var reach_out: float = maxf(keep_out.size.x, keep_out.size.y) * 0.5 + 14.0
		var way: Vector2 = centre + away.normalized() * maxf(away.length(), reach_out)
		var waypoint := Vector2i(clampi(int(way.x), 6, m.width - 7), clampi(int(way.y), 6, m.height - 7))
		# Both halves start at their mouth, so each enters straight and the
		# row inside the edge (where travellers arrive) stays dry beside it.
		var back: Array = _wander(m, rng, e[1], waypoint)
		back.reverse()
		var path: Array = _wander(m, rng, e[0], waypoint) + back
		var since_ford := FORD_EVERY / 2
		for p in path:
			since_ford += 1
			var ford: bool = since_ford >= FORD_EVERY and p.x > 3 and p.y > 3 and p.x < m.width - 4 and p.y < m.height - 4
			if ford:
				since_ford = 0
			for t in [p, p + Vector2i(1, 0), p + Vector2i(0, 1), p + Vector2i(1, 1)]:
				if not m.in_bounds(t) or not _river_may_take(m, t, keep_out):
					continue
				if m.get_tile(t) == Tiles.ROAD:
					m.add_prop("bridge", t)
				elif ford:
					m.set_tile(t, Tiles.DIRT)
					m.add_prop("ford", t)
				elif m.prop_on(t) == Vector2i(-1, -1):
					m.set_tile(t, Tiles.WATER)


## Fords wherever a river cuts off ground: from what can be reached from
## `from`, across water one or two tiles wide, to ground that cannot. Repeats
## until nothing more is joined (or ten fords).
static func _ford_gaps(m, from: Vector2i) -> void:
	for k in range(10):
		var reach: Dictionary = reachable(m, from)
		var done := false
		for r in reach:
			for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var w1: Vector2i = r + dir
				if m.get_tile(w1) != Tiles.WATER:
					continue
				var crossing: Array = [w1]
				var land: Vector2i = w1 + dir
				if m.get_tile(land) == Tiles.WATER:
					crossing.append(land)
					land += dir
				if m.in_bounds(land) and land.x > 0 and land.y > 0 and land.x < m.width - 1 and land.y < m.height - 1 \
						and not m.is_blocked(land) and not reach.has(land):
					for t in crossing:
						m.set_tile(t, Tiles.DIRT)
						m.add_prop("ford", t)
					done = true
					break
			if done:
				break
		if not done:
			return


## Whether a river may turn tile `p` to water: not in the town or clearing,
## not on stairs, walls or a ford already laid.
static func _river_may_take(m, p: Vector2i, keep_out: Rect2i) -> bool:
	var tile: int = m.get_tile(p)
	return not keep_out.has_point(p) and tile != Tiles.STAIRS and tile != Tiles.WALL and tile != Tiles.FLOOR


## A wandering line of tiles from `a` to `b`: mostly toward `b`, now and then
## a step aside, so a river bends.
static func _wander(m, rng: RandomNumberGenerator, a: Vector2i, b: Vector2i) -> Array:
	var path: Array = [a]
	var c: Vector2i = a
	# From a mouth on the edge, first straight inward, so the river never runs
	# along the rows inside the edge where travellers arrive.
	var inward := Vector2i.ZERO
	if a.x == 0:
		inward = Vector2i(1, 0)
	elif a.x == m.width - 1:
		inward = Vector2i(-1, 0)
	elif a.y == 0:
		inward = Vector2i(0, 1)
	elif a.y == m.height - 1:
		inward = Vector2i(0, -1)
	for i in range(600):
		if c == b:
			break
		var d: Vector2i = b - c
		var step: Vector2i
		if i < 6 and inward != Vector2i.ZERO:
			step = inward
		elif rng.randf() < 0.25:
			# Aside: across the main direction.
			step = Vector2i(0, rng.randi_range(0, 1) * 2 - 1) if absi(d.x) >= absi(d.y) else Vector2i(rng.randi_range(0, 1) * 2 - 1, 0)
		elif absi(d.x) >= absi(d.y):
			step = Vector2i(signi(d.x), 0)
		else:
			step = Vector2i(0, signi(d.y))
		var n: Vector2i = c + step
		if n.x < 0 or n.y < 0 or n.x >= m.width or n.y >= m.height:
			continue
		c = n
		path.append(c)
	return path


## Which tiles along the edge two areas share are open, the same for both
## (true = open). Seeded by the pair of area ids, so either area computes it.
static func edge_pattern(a: String, b: String, length: int) -> Array:
	var pair: Array = [EDGE_ALIAS.get(a, a), EDGE_ALIAS.get(b, b)]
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


## Dense stands of trees kept in a forest, as walls among the spaced trees.
const FOREST_STANDS := {"forest": 4, "snow_forest": 4}


## Spaces the trees inside an area (docs/MAPS.md 3.3): the new trees' crowns
## are three tiles wide, so trees stand at least three tiles apart (two in a
## forest), except in a forest's few dense stands. The edge rows are left alone (closed edges are walls). Uses
## its own dice, so the rest of the area comes out as before.
static func _space_trees(m, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7 + 3
	var stands: Array = []
	for i in range(int(FOREST_STANDS.get(m.biome, 0))):
		stands.append([Vector2i(rng.randi_range(10, m.width - 11), rng.randi_range(10, m.height - 11)), rng.randi_range(3, 5)])
	for y in range(1, m.height - 1):
		for x in range(1, m.width - 1):
			var p := Vector2i(x, y)
			if m.get_tile(p) != Tiles.TREE:
				continue
			var in_stand := false
			for s in stands:
				if (p - s[0]).length_squared() <= s[1] * s[1]:
					in_stand = true
			if in_stand:
				continue
			# Only the trees already kept (above, and to the left) count.
			var gap: int = 1 if FOREST_STANDS.has(m.biome) else 2
			var crowded := false
			for dy in range(-gap, 1):
				for dx in range(-gap, gap + 1):
					var n: Vector2i = p + Vector2i(dx, dy)
					if (dy == 0 and dx >= 0) or n.x <= 0 or n.y <= 0 or n.x >= m.width - 1:
						continue
					if m.get_tile(n) == Tiles.TREE:
						crowded = true
			if crowded:
				m.set_tile(p, Tiles.GRASS)
	# Fill each stand.
	for s in stands:
		for y in range(s[0].y - s[1], s[0].y + s[1] + 1):
			for x in range(s[0].x - s[1], s[0].x + s[1] + 1):
				var p := Vector2i(x, y)
				if (p - s[0]).length_squared() <= s[1] * s[1] and m.get_tile(p) == Tiles.GRASS and rng.randf() < 0.75:
					m.set_tile(p, Tiles.TREE)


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


## A capital's walled city on its moor: a dirt apron, the city wall all round
## with rooftops showing inside; the gates are opened later.
static func _build_city(m, city: Rect2i) -> void:
	var apron: Rect2i = city.grow(3)
	for y in range(apron.position.y, apron.end.y):
		for x in range(apron.position.x, apron.end.x):
			m.set_tile(Vector2i(x, y), Tiles.DIRT)
	for y in range(city.position.y, city.end.y):
		for x in range(city.position.x, city.end.x):
			m.set_tile(Vector2i(x, y), Tiles.WALL)
	var inner: Rect2i = city.grow(-1)
	for y in range(inner.position.y + 2, inner.end.y, 3):
		for x in range(inner.position.x + 2, inner.end.x - 1, 4):
			m.add_prop("rooftops", Vector2i(x, y))
	# The wall's pieces round the ring: a tower at each corner and every TOWER_EVERY tiles along a run.
	for y in range(city.position.y, city.end.y):
		for x in range(city.position.x, city.end.x):
			if x != city.position.x and y != city.position.y and x != city.end.x - 1 and y != city.end.y - 1:
				continue
			var along: int = (x - city.position.x) if (y == city.position.y or y == city.end.y - 1) else (y - city.position.y)
			var corner: bool = (x == city.position.x or x == city.end.x - 1) and (y == city.position.y or y == city.end.y - 1)
			m.add_prop("town_tower" if corner or along % TOWER_EVERY == 0 else "town_wall", Vector2i(x, y))


## The service buildings of a walled town (not a camp): a temple for the
## priest, a bank for the banker, a smithy for the smith and an inn for the
## cook, two along the north wall and two along the south one, the south
## ones a row up so a street of two rows runs under them (the temple's and
## the bank's people have counters: far from the merchant's, as before), each with its
## person standing at its door. The slots keep the gates' columns and the
## cross street between the west and east gates clear, and the corner where
## the road to a town's grounds comes in (x -8 and -9, y -5) and the one where
## the dock lands (x 7 and 8, y -5). Returns {"doors":
## {folk index: door tile}, "keep_free": {tile: true}} (the doors and the
## tiles in front of them, which nobody else may take).
const TOWN_BUILDINGS := {
	"priest": ["temple", Vector2i(-4, -3)], "banker": ["bank", Vector2i(-6, 3)],
	"smith": ["smithy", Vector2i(5, 3)], "north_smith": ["smithy", Vector2i(5, 3)],
	"cook": ["inn", Vector2i(4, -3)],
}


static func _town_buildings(m, folk: Array) -> Dictionary:
	var doors := {}
	var keep_free := {}
	var kinds := {}
	for i in range(folk.size()):
		var who: String = str(folk[i])
		if not TOWN_BUILDINGS.has(who) or kinds.has(TOWN_BUILDINGS[who][0]):
			continue
		var kind: String = TOWN_BUILDINGS[who][0]
		kinds[kind] = true
		var at: Vector2i = m.spawn + TOWN_BUILDINGS[who][1]
		for t in Props.footprint(kind, at):
			m.set_tile(t, Tiles.WALL)
		m.add_prop(kind, at)
		var door: Vector2i = Props.door(kind, at)
		doors[i] = door
		keep_free[door] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			keep_free[door + d] = true
	return {"doors": doors, "keep_free": keep_free}


## The closest tile to `at` that is open floor and not in `taken`.
static func _nearest_free(m, at: Vector2i, taken: Dictionary) -> Vector2i:
	for r in range(1, 6):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var t := at + Vector2i(dx, dy)
				if m.get_tile(t) == Tiles.FLOOR and not taken.has(t):
					return t
	return at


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

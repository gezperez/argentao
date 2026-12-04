extends RefCounted
## Dungeon floor generator: rooms joined by corridors. The first room holds
## the stairs up (where the floor is entered); the last holds the stairs down
## or, on the last floor, the boss. tools/build_maps.gd links the stairs.

const GameMap = preload("res://sim/game_map.gd")
const Tiles = preload("res://sim/tiles.gd")
const WorldSpec = preload("res://sim/world_spec.gd")
const Props = preload("res://sim/props.gd")


## Builds floor `n` (from 1) of dungeon `dungeon_id`. The returned map's
## `spawn` is the stairs up; when it is not the last floor, the meta value
## "down" holds the stairs down.
static func generate(seed_value: int, dungeon_id: String, n: int, w: int = 48, h: int = 40, force_dress: bool = false):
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
	# A second way in (MAPS 11.2): stairs up in the room farthest from the
	# first, other than the last.
	if n == 1 and int(spec.get("entrances", 1)) == 2 and rooms.size() > 3:
		var far := 1
		for i in range(1, rooms.size() - 1):
			if (rooms[i].get_center() - m.spawn).length_squared() > (rooms[far].get_center() - m.spawn).length_squared():
				far = i
		var up2: Vector2i = rooms[far].get_center()
		m.set_tile(up2, Tiles.STAIRS_UP)
		m.set_meta("up2", up2)
		taken[up2] = true
	# A mini-boss alone in the room before the last.
	if here.has("guard") and rooms.size() > 2:
		var g: Vector2i = rooms[rooms.size() - 2].get_center()
		taken[g] = true
		m.spawns.append({"template": here["guard"], "pos": g})

	var kinds: Array = here["creatures"]
	for i in range(1, rooms.size() - 1):
		for k in range(rng.randi_range(1, 2)):
			_put(m, rng, rooms[i], taken, str(kinds[(i + k) % kinds.size()]))
	if last:
		m.spawns.append({"template": here["boss"], "pos": final_room.get_center()})
	_put(m, rng, final_room, taken, str(kinds[kinds.size() - 1]))
	_put(m, rng, final_room, taken, str(kinds[kinds.size() - 1]))
	# A mine chamber (PLAN 7.3b): rock faces of one metal along the edges of
	# a middle room, clear of its middle row and column (where corridors
	# come in) and of anyone standing there.
	if here.has("mines") and rooms.size() > 2:
		var rock: int = {"bronze": Tiles.BRONZE_ORE, "silver": Tiles.SILVER_ORE, "gold": Tiles.GOLD_ORE}[str(here["mines"])]
		var room: Rect2i = rooms[rooms.size() / 2]
		var c: Vector2i = room.get_center()
		var faces: Array[Vector2i] = []
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				var p := Vector2i(x, y)
				var edge: bool = x == room.position.x or y == room.position.y or x == room.end.x - 1 or y == room.end.y - 1
				if edge and x != c.x and y != c.y and not taken.has(p):
					faces.append(p)
		var placed := 0
		var open_floor: int = _reachable(m, m.spawn)
		while placed < 8 and not faces.is_empty():
			var p: Vector2i = faces.pop_at(rng.randi_range(0, faces.size() - 1))
			var was: int = m.get_tile(p)
			m.set_tile(p, rock)
			# Never seal anything off: every other floor tile stays reachable.
			if _reachable(m, m.spawn) != open_floor - 1:
				m.set_tile(p, was)
				continue
			open_floor -= 1
			placed += 1
		m.set_meta("mine", room)
	var theme: String = theme_of(dungeon_id, n)
	_shape(m, seed_value * 19 + n, rooms, taken, theme)
	if force_dress or DRESS_ALL or dungeon_id in DRESSED:
		_dress(m, seed_value * 17 + n, rooms, taken, theme, last)
	return m


## Whether every dungeon is dressed (step 6; the owner said yes, DECISIONS 43,
## docs/maps/dungeons-sample.png). `DRESSED` is kept for turning it off again.
const DRESS_ALL := true
const DRESSED: Array[String] = ["undercroft", "bog_warrens", "wreckers_cave", "coiled_temple"]
## Themes whose rooms hold pools (a marsh, tide pools, a sunken temple's).
const POOL_THEMES: Array[String] = ["marsh", "seacave", "sunken"]


## A floor's theme: its own, or its dungeon's.
static func theme_of(dungeon_id: String, n: int) -> String:
	var here: Dictionary = WorldSpec.DUNGEONS[dungeon_id]["floors"][n - 1]
	return str(here.get("theme", THEME_OF.get(dungeon_id, "cellar")))


## The shape a theme gives a floor, dressed or not: a sewer's water channels
## beside its tunnels (they take wall, never floor, so no path is cut); a
## marsh's pools in its rooms (each tile kept only if every floor tile can
## still be reached), with lily pads, and boardwalks where a tile runs
## between two pools.
static func _shape(m, seed_value: int, rooms: Array[Rect2i], taken: Dictionary, theme: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var near_room := {}
	for room in rooms:
		var g: Rect2i = room.grow(1)
		for y in range(g.position.y, g.end.y):
			for x in range(g.position.x, g.end.x):
				near_room[Vector2i(x, y)] = true
	if theme == "sewer":
		for y in range(1, m.height - 2):
			for x in range(1, m.width - 2):
				var p := Vector2i(x, y)
				if m.get_tile(p) != Tiles.FLOOR or near_room.has(p):
					continue
				var across: bool = m.get_tile(p + Vector2i(-1, 0)) == Tiles.FLOOR or m.get_tile(p + Vector2i(1, 0)) == Tiles.FLOOR
				var side: Vector2i = p + (Vector2i(0, 1) if across else Vector2i(1, 0))
				if m.get_tile(side) == Tiles.WALL and not near_room.has(side) and side.x < m.width - 1 and side.y < m.height - 1:
					m.set_tile(side, Tiles.WATER)
	if theme in POOL_THEMES:
		var open: int = _reachable(m, m.spawn)
		for i in range(1, rooms.size()):
			var room: Rect2i = rooms[i]
			if room.size.x < 6 or room.size.y < 5:
				continue
			var c: Vector2i = room.get_center() + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			var r: int = rng.randi_range(2, 3)
			for y in range(c.y - r, c.y + r + 1):
				for x in range(c.x - r, c.x + r + 1):
					var p := Vector2i(x, y)
					if not room.has_point(p) or taken.has(p) or m.get_tile(p) != Tiles.FLOOR or (p - c).length_squared() > r * r:
						continue
					m.set_tile(p, Tiles.WATER)
					if _reachable(m, m.spawn) != open - 1:
						m.set_tile(p, Tiles.FLOOR)
					else:
						open -= 1
						if theme == "marsh" and rng.randf() < 0.3:
							m.add_prop("lily_pad", p)
		for y in range(1, m.height - 1):
			for x in range(1, m.width - 1):
				var p := Vector2i(x, y)
				if m.get_tile(p) != Tiles.FLOOR or taken.has(p):
					continue
				var wet := func(d: Vector2i) -> bool: return m.get_tile(p + d) == Tiles.WATER
				if (wet.call(Vector2i(-1, 0)) and wet.call(Vector2i(1, 0))) or (wet.call(Vector2i(0, -1)) and wet.call(Vector2i(0, 1))):
					m.add_prop("boardwalk", p)


## Each dungeon's theme (docs/MAPS.md 3.4).
const THEME_OF := {
	"old_cellars": "cellar", "thornhold_cellars": "cellar", "saltmere_cellars": "cellar", "cinderfall_cellars": "cellar",
	"spider_hollow": "webs", "cinderfall_hollow": "webs", "thornhold_hollow": "roots", "rootdeep": "roots",
	"saltmere_hollow": "sea", "drowned_hold": "sea",
	"sunken_crypt": "crypt", "old_catacombs": "crypt", "sunken_tomb": "crypt",
	"highcrag_mines": "mine", "rime_caverns": "ice", "ember_deep": "fire", "obsidian_vault": "fire",
}
## How a theme is dressed. "wall": a light on the wall above a room's top
## row; "stand": a standing light in a big room's corners; "edge": things
## along a room's edges (block walking); "flat": things lying on the floor;
## "pillars": pillars in big rooms; "rails": rails along the corridors;
## "dim": lights only in the first room and the boss's. Lights stay in rooms
## (corridors are dark), shared out: about MAX_LIGHTS / rooms each, four in
## the boss's room.
const THEMES := {
	"cellar": {"wall": "torch_wall", "stand": "", "edge": ["barrel", "crate", "barrel"], "flat": ["bones"]},
	"webs": {"wall": "", "stand": "torch_stand", "edge": [], "flat": ["web", "web", "web", "bones"], "dim": true},
	"roots": {"wall": "", "stand": "torch_stand", "edge": [], "flat": ["fungi", "fungi", "web", "bones"], "dim": true},
	"sea": {"wall": "torch_wall", "stand": "", "edge": ["crate", "barrel"], "flat": ["bones"]},
	"crypt": {"wall": "torch_wall", "stand": "brazier", "edge": ["coffin", "urn", "urn"], "flat": ["bones"], "pillars": true},
	"mine": {"wall": "", "stand": "torch_stand", "edge": ["crate", "mine_cart", "barrel"], "flat": [], "rails": true},
	"ice": {"wall": "", "stand": "crystal", "edge": ["crystal"], "flat": [], "pillars": true},
	"fire": {"wall": "", "stand": "brazier", "edge": [], "flat": ["bones"], "pillars": true},
	# MAPS 11: the Undercroft's sewers, the Bog Warrens' marsh and hollow.
	"sewer": {"wall": "torch_wall", "stand": "", "edge": ["crate", "barrel"], "flat": ["grate", "nest", "bones"], "share": 1},
	"marsh": {"wall": "", "stand": "torch_stand", "edge": ["reeds", "reeds"], "flat": ["fungi", "bones"], "dim": true},
	"hollow": {"wall": "", "stand": "torch_stand", "edge": ["drying_rack", "reeds"], "flat": ["fungi", "web", "bones"], "dim": true, "hut": true},
	# MAPS 13: the Wreckers' Cave (tide pools, wreckage, the false lights) and
	# the Coiled Temple (pillars standing in shallow pools).
	"seacave": {"wall": "torch_wall", "stand": "lantern", "edge": ["crate", "barrel", "wreckage"], "flat": ["nets", "bones"]},
	"sunken": {"wall": "", "stand": "brazier", "edge": ["urn", "urn"], "flat": ["bones"], "pillars": true, "pillar": "serpent_pillar"},
}
## The kinds that give light (the view draws 24 at most, nearest first).
const LIGHTS: Array[String] = ["torch_wall", "torch_stand", "brazier", "crystal", "lantern"]
const MAX_LIGHTS := 20


## Dresses a floor by its theme. Its own dice, so rooms, stairs and
## creatures stay as they were. A blocking prop is kept only if every floor
## tile can still be reached; nothing stands on stairs or anyone's spot, or
## where a corridor enters a room (its middle row and column).
static func _dress(m, seed_value: int, rooms: Array[Rect2i], taken: Dictionary, theme: String, last: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var t: Dictionary = THEMES[theme]
	# Counts the lambdas below change (a lambda copies plain local numbers).
	var state := {"open": _reachable(m, m.spawn), "lights": 0, "room_lights": 0, "room_cap": 0}
	var share: int = int(t.get("share", clampi((MAX_LIGHTS - 4) / maxi(1, rooms.size() - 1), 1, 3)))
	var lit := func() -> bool:
		return int(state["lights"]) < MAX_LIGHTS and int(state["room_lights"]) < int(state["room_cap"])
	var count_light := func() -> void:
		state["lights"] = int(state["lights"]) + 1
		state["room_lights"] = int(state["room_lights"]) + 1
	var in_room := {}
	for room in rooms:
		for y in range(room.position.y, room.end.y):
			for x in range(room.position.x, room.end.x):
				in_room[Vector2i(x, y)] = true
	var free := func(p: Vector2i, room: Rect2i) -> bool:
		var c: Vector2i = room.get_center()
		return m.get_tile(p) == Tiles.FLOOR and not taken.has(p) and p.x != c.x and p.y != c.y and m.prop_on(p) == Vector2i(-1, -1)
	var block := func(kind: String, p: Vector2i) -> bool:
		if kind in LIGHTS and not lit.call():
			return false
		if not m.add_prop(kind, p):
			return false
		var size: int = Props.footprint(kind, p).size()
		if _reachable(m, m.spawn) != int(state["open"]) - size:
			m.remove_prop(p)
			return false
		state["open"] = int(state["open"]) - size
		if kind in LIGHTS:
			count_light.call()
		return true
	for i in range(rooms.size()):
		var room: Rect2i = rooms[i]
		var big: bool = room.size.x >= 7 and room.size.y >= 5
		var boss: bool = last and i == rooms.size() - 1
		var ends: bool = i == 0 or i == rooms.size() - 1
		state["room_lights"] = 0
		state["room_cap"] = 4 if boss else (0 if t.get("dim", false) and not ends else share)
		# A hut in the boss's room (the bog witch's), first, along its top with
		# its door open: tried along the row until a spot keeps every path.
		if t.get("hut", false) and boss and room.size.y >= 4:
			var xs: Array = range(room.position.x + 1, room.end.x - 1)
			xs.sort_custom(func(a, b): return absi(a - room.get_center().x) < absi(b - room.get_center().x))
			for x in xs:
				var at := Vector2i(x, room.position.y + 1)
				var door: Vector2i = Props.door("hut", at)
				var clear: bool = Props.footprint("hut", at).all(func(q): return room.has_point(q) and m.get_tile(q) == Tiles.FLOOR and not taken.has(q))
				if clear and m.get_tile(door) == Tiles.FLOOR and not taken.has(door) and block.call("hut", at):
					break
		# Wall lights on the wall just above the room's top row.
		if t["wall"] != "":
			for x in [room.position.x + 1, room.end.x - 2]:
				var wall := Vector2i(x, room.position.y - 1)
				if m.get_tile(wall) == Tiles.WALL and m.get_tile(wall + Vector2i(0, 1)) == Tiles.FLOOR \
						and lit.call() and m.add_prop(t["wall"], wall):
					count_light.call()
		# Standing lights in a big room's corners (all four in the boss's; in
		# a dim theme, the first and last rooms whatever their size).
		if t["stand"] != "" and (big or boss or (t.get("dim", false) and ends)):
			var corners: Array = [room.position + Vector2i(1, 1), Vector2i(room.end.x - 2, room.end.y - 2)]
			if boss:
				corners += [Vector2i(room.end.x - 2, room.position.y + 1), Vector2i(room.position.x + 1, room.end.y - 2)]
			for p in corners:
				if free.call(p, room):
					block.call(t["stand"], p)
		# Pillars in big rooms, a tile in from each side.
		if t.get("pillars", false) and big:
			for p in [room.position + Vector2i(2, 1), Vector2i(room.end.x - 3, room.position.y + 1), Vector2i(room.position.x + 2, room.end.y - 2), Vector2i(room.end.x - 3, room.end.y - 2)]:
				if free.call(p, room):
					block.call(str(t.get("pillar", "pillar")), p)
		# Things along the edges.
		if not t["edge"].is_empty():
			for k in range(rng.randi_range(1, 3)):
				var kind: String = t["edge"][rng.randi_range(0, t["edge"].size() - 1)]
				for attempt in range(12):
					var p: Vector2i = _edge_tile(rng, room)
					if free.call(p, room) and (Props.footprint(kind, p).all(func(q): return free.call(q, room))) and block.call(kind, p):
						break
		# Things on the floor.
		if not t["flat"].is_empty():
			for k in range(rng.randi_range(1, 3)):
				var p := Vector2i(rng.randi_range(room.position.x, room.end.x - 1), rng.randi_range(room.position.y, room.end.y - 1))
				if m.get_tile(p) == Tiles.FLOOR and not taken.has(p):
					m.add_prop(t["flat"][rng.randi_range(0, t["flat"].size() - 1)], p)
	# Rails along the corridors (mines).
	if t.get("rails", false):
		for y in range(m.height):
			for x in range(m.width):
				var p := Vector2i(x, y)
				if m.get_tile(p) == Tiles.FLOOR and not in_room.has(p) and not taken.has(p):
					m.add_prop("rails", p)


## A random tile on the inside edge of `room`.
static func _edge_tile(rng: RandomNumberGenerator, room: Rect2i) -> Vector2i:
	match rng.randi_range(0, 3):
		0:
			return Vector2i(rng.randi_range(room.position.x, room.end.x - 1), room.position.y)
		1:
			return Vector2i(rng.randi_range(room.position.x, room.end.x - 1), room.end.y - 1)
		2:
			return Vector2i(room.position.x, rng.randi_range(room.position.y, room.end.y - 1))
		_:
			return Vector2i(room.end.x - 1, rng.randi_range(room.position.y, room.end.y - 1))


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


## How many walkable tiles can be reached from `from`.
static func _reachable(m, from: Vector2i) -> int:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + d
			if not seen.has(n) and m.in_bounds(n) and not m.is_blocked(n):
				seen[n] = true
				queue.append(n)
	return seen.size()

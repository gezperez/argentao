extends RefCounted
## Lights, dressing and paths for the towns (docs/POLISH.md PO21). A last
## pass of tools/build_maps.gd, run on the finished maps of the towns listed
## in DRESSED, one town per commit; nothing else in the world changes, and
## the pass uses no random numbers but a hash of the tile, so a rebuild gives
## the same maps.
##
## Never on a spawn, a person's tile or the tile in front of one, a door or
## the way to it, a gate, an exit, a road, or the square's centre; and after
## every prop the walkable tiles are checked still to be one piece, so nothing
## is ever shut in or out. Paths are floor tiles only (dirt over grass).

const Tiles = preload("res://sim/tiles.gd")
const Props = preload("res://sim/props.gd")

## The towns dressed so far.
const DRESSED: Array[String] = ["valemoor", "thornhold", "thornhold_keep", "thornhold_harbour", "thornhold_lowtown", "black_isles", "elderwood", "gullhaven_isle", "mirefen", "saltmere", "southwood", "thornhold_fields", "cinderfall_fields", "saltmere_fields", "wreck_beach"]

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Torch posts along a road: every this many road tiles.
const ROAD_LIGHT_GAP := 8


static func apply(maps: Dictionary) -> void:
	for id in DRESSED:
		if maps.has(id):
			dress(maps[id])
	for id in maps:
		var m = maps[id]
		if m.kind == "area" and m.town == "" and m.biome != "sea" and m.biome != "city":
			trails(m)


## Dresses one town map. Returns what it did: {"lights", "dressing", "path_tiles"}.
static func dress(m) -> Dictionary:
	var ctx := {"held": _held(m), "free": _reach(m, m.spawn).size()}
	var report := {"lights": 0, "dressing": 0, "path_tiles": 0}
	var r: Rect2i = m.safe_rect
	var walled := _is_walled(m)
	# --- Lights
	var lights: Array = []
	if walled:
		for g in _gate_flanks(m, r):
			lights.append(["torch_stand", g])
	for at in m.props.keys():
		var kind: String = m.props[at]
		if Props.KINDS[kind].has("door") and r.has_point(at):
			var d: Vector2i = Props.door(kind, at)
			lights.append(["torch_stand", d + Vector2i(-2, 0)])
			lights.append(["torch_stand", d + Vector2i(2, 0)])
	# A brazier in each corner of the square: the first of a few offsets that
	# is free (the folk stand thick round the middle).
	for corner in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		for off in [Vector2i(4, 3), Vector2i(5, 3), Vector2i(4, 4), Vector2i(6, 3), Vector2i(5, 5), Vector2i(7, 4)]:
			var at: Vector2i = m.spawn + Vector2i(off.x * corner.x, off.y * corner.y)
			if _place(m, ctx, "brazier", at):
				report["lights"] += 1
				break
	for t in _road_light_sites(m, r):
		lights.append(["torch_stand", t])
	if walled:
		lights.append_array(_wall_lights(m, r))
		lights.append_array(_approach_lights(m, r))
	else:
		lights.append_array(_exit_lights(m))
	for l in lights:
		if _place(m, ctx, l[0], l[1]):
			report["lights"] += 1
	# --- Dressing: barrels and crates by the sides of buildings, a notice
	# board and flower beds in the square.
	for at in m.props.keys():
		var kind: String = m.props[at]
		if not Props.KINDS[kind].has("door") or not r.has_point(at):
			continue
		var b: Array = Props.KINDS[kind]["base"]
		var low: int = at.y + int(b[1]) + int(b[3]) - 1
		var left := Vector2i(at.x + int(b[0]) - 1, low)
		var right := Vector2i(at.x + int(b[0]) + int(b[2]), low)
		var pick: int = _hash(at) % 4
		if _place(m, ctx, ["barrel", "crate"][pick % 2], left):
			report["dressing"] += 1
		if pick >= 2 and _place(m, ctx, ["crate", "barrel"][pick % 2], right):
			report["dressing"] += 1
	for spec in [["notice_board", Vector2i(-3, 0)], ["flower_bush", Vector2i(3, 0)], ["flower_bush", Vector2i(-3, 1)], ["flower_bush", Vector2i(3, 1)]]:
		if _place(m, ctx, spec[0], m.spawn + spec[1]):
			report["dressing"] += 1
	# --- Paths: from the square to every gate and every person's door, and
	# from each gate on to the nearest way out into the wilds.
	for s in m.spawns:
		if r.has_point(s["pos"]) and Data_is_folk(s):
			var goal: Vector2i = _front(m, s["pos"])
			if goal.x >= 0:
				report["path_tiles"] += _path(m, m.spawn, goal)
	if walled:
		for g in _gate_tiles(m, r):
			report["path_tiles"] += _path(m, m.spawn, g)
			var out: Vector2i = _outside_of(r, g)
			var far: Vector2i = _nearest_exit(m, out)
			if far.x >= 0:
				report["path_tiles"] += _path(m, out, far)
	else:
		# A district: to every door, and to the way out on each side.
		for at in m.props.keys():
			var kind: String = m.props[at]
			if Props.KINDS[kind].has("door") and r.has_point(at):
				report["path_tiles"] += _path(m, m.spawn, Props.door(kind, at))
	return report


## Trails on a wild map (POLISH PO21): a worn dirt trail joining the ways out
## of the map, one run of exits on each edge and every entrance, each joined
## to a crossing near the middle, over grass only, so nothing is blocked. Returns the tiles turned.
static func trails(m) -> int:
	var nodes: Array[Vector2i] = []
	var edge := {}
	for at in m.exits:
		var e: Dictionary = m.exits[at]
		if e["kind"] == "gate" or e["kind"] == "city":
			var side: int = 0 if at.y == 0 else (1 if at.y == m.height - 1 else (2 if at.x == 0 else 3))
			if not edge.has(side):
				edge[side] = []
			edge[side].append(at)
		else:
			nodes.append(at)
	for side in edge:
		var run: Array = edge[side]
		run.sort_custom(func(a, b): return a.x + a.y < b.x + b.y)
		# The middle of the longest unbroken run of exit tiles on this edge.
		var start := 0
		var best_len := 0
		var best_mid: Vector2i = run[0]
		for i in range(1, run.size() + 1):
			if i == run.size() or (run[i] - run[i - 1]).length_squared() > 1:
				if i - start > best_len:
					best_len = i - start
					best_mid = run[(start + i - 1) / 2]
				start = i
		nodes.append(best_mid)
	if nodes.is_empty():
		return 0
	# Every way out joins a crossing near the middle of the map.
	var hub := Vector2i(m.width / 2, m.height / 2)
	for r in range(0, 48):
		var found := false
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := hub + Vector2i(dx, dy)
				if max(absi(dx), absi(dy)) == r and not m.is_blocked(t) and not m.exits.has(t) and m.get_tile(t) != Tiles.WATER:
					hub = t
					found = true
					break
			if found:
				break
		if found:
			break
	var turned := 0
	for n in nodes:
		turned += _trail(m, n, hub)
	return turned


## A wandering line of worn ground from `a` to `b`: grass only (anything
## else, and every prop and exit, is left as it is), so walking is never
## changed.
static func _trail(m, a: Vector2i, b: Vector2i) -> int:
	var delta: Vector2 = Vector2(b - a)
	var steps: int = int(maxf(absf(delta.x), absf(delta.y)))
	if steps <= 0:
		return 0
	var across := Vector2(-delta.y, delta.x).normalized()
	var phase: float = float(_hash(a) % 628) / 100.0
	var turned := 0
	var last := Vector2i(-1, -1)
	for i in range(steps + 1):
		var wobble: float = 2.2 * sin(float(i) * 0.11 + phase) + 1.2 * sin(float(i) * 0.31 + phase * 2.0)
		# Fade the wobble out at both ends so the trail meets the exit and the hub.
		wobble *= minf(1.0, minf(float(i), float(steps - i)) / 6.0)
		var p := Vector2i((Vector2(a) + delta * (float(i) / steps) + across * wobble).round())
		for q in [p, Vector2i(p.x, last.y) if last.x >= 0 and p.x != last.x and p.y != last.y else p]:
			if m.in_bounds(q) and m.get_tile(q) == Tiles.GRASS and not m.exits.has(q) and m.prop_on(q) == Vector2i(-1, -1):
				m.set_tile(q, Tiles.DIRT)
				turned += 1
		last = p
	return turned


## Spawns inside a town that are people (townsfolk and service folk), not
## creatures: the safe ground keeps creatures out, so anything in it is one.
static func Data_is_folk(_s: Dictionary) -> bool:
	return true


# --- What must stay free -------------------------------------------------

## Tiles nothing may be put on.
static func _held(m) -> Dictionary:
	var held := {}
	var spots: Array = []
	for s in m.spawns:
		spots.append(s["pos"])
	spots.append(m.spawn)
	spots.append_array(m.exits.keys())
	for p in spots:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				held[p + Vector2i(dx, dy)] = true
	for at in m.props:
		var kind: String = m.props[at]
		if Props.KINDS[kind].has("door"):
			var d: Vector2i = Props.door(kind, at)
			for dx in range(-1, 2):
				held[d + Vector2i(dx, 0)] = true
			held[d + Vector2i(0, 1)] = true
			held[d + Vector2i(0, 2)] = true
	return held


static func _is_walled(m) -> bool:
	var r: Rect2i = m.safe_rect
	var sides := [[], [], [], []]
	for x in range(r.position.x, r.end.x):
		sides[0].append(Vector2i(x, r.position.y))
		sides[1].append(Vector2i(x, r.end.y - 1))
	for y in range(r.position.y, r.end.y):
		sides[2].append(Vector2i(r.position.x, y))
		sides[3].append(Vector2i(r.end.x - 1, y))
	for side in sides:
		var wall := 0
		for t in side:
			wall += 1 if m.get_tile(t) == Tiles.WALL else 0
		if wall * 10 < side.size() * 7:
			return false
	return true


## The openings in the wall ring: walkable tiles on the safe rect's border.
static func _gate_tiles(m, r: Rect2i) -> Array:
	var out: Array = []
	for x in range(r.position.x, r.end.x):
		for y in [r.position.y, r.end.y - 1]:
			if not m.is_blocked(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in [r.position.x, r.end.x - 1]:
			if not m.is_blocked(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


## The tile outside the wall in front of a gate tile.
static func _outside_of(r: Rect2i, g: Vector2i) -> Vector2i:
	if g.y == r.position.y:
		return g + Vector2i(0, -1)
	if g.y == r.end.y - 1:
		return g + Vector2i(0, 1)
	if g.x == r.position.x:
		return g + Vector2i(-1, 0)
	return g + Vector2i(1, 0)


## Just inside the wall, beside each end of every gap in it.
static func _gate_flanks(m, r: Rect2i) -> Array:
	var out: Array = []
	var gates: Array = _gate_tiles(m, r)
	for g in gates:
		var along := Vector2i(1, 0) if (g.y == r.position.y or g.y == r.end.y - 1) else Vector2i(0, 1)
		var inward: Vector2i = g - _outside_of(r, g)
		for s in [-1, 1]:
			var beside: Vector2i = g + along * s
			if gates.has(beside) or m.get_tile(beside) != Tiles.WALL:
				continue
			out.append(beside + inward)
	return out


## Sites beside the road inside the town, one every ROAD_LIGHT_GAP road tiles.
static func _road_light_sites(m, r: Rect2i) -> Array:
	var out: Array = []
	var seen := 0
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			var p := Vector2i(x, y)
			if m.get_tile(p) != Tiles.ROAD:
				continue
			seen += 1
			if seen % ROAD_LIGHT_GAP != 0:
				continue
			for d in [Vector2i(0, -1), Vector2i(0, 1)]:
				if m.get_tile(p + d) != Tiles.ROAD:
					out.append(p + d * 2)
					break
	return out


## Torch posts along the inside face of the walls, one every WALL_LIGHT_GAP.
const WALL_LIGHT_GAP := 6


static func _wall_lights(m, r: Rect2i) -> Array:
	var out: Array = []
	for x in range(r.position.x + 3, r.end.x - 3, WALL_LIGHT_GAP):
		out.append(["torch_stand", Vector2i(x, r.position.y + 1)])
		out.append(["torch_stand", Vector2i(x, r.end.y - 2)])
	for y in range(r.position.y + 3, r.end.y - 3, WALL_LIGHT_GAP):
		out.append(["torch_stand", Vector2i(r.position.x + 1, y)])
		out.append(["torch_stand", Vector2i(r.end.x - 2, y)])
	return out


## Torch posts outside each gate, beside the way out, at 3 and 9 tiles.
static func _approach_lights(m, r: Rect2i) -> Array:
	var out: Array = []
	var gates: Array = _gate_tiles(m, r)
	for g in gates:
		var o: Vector2i = _outside_of(r, g)
		var way: Vector2i = o - g
		var along := Vector2i(1, 0) if way.x == 0 else Vector2i(0, 1)
		for sgn in [-1, 1]:
			if gates.has(g + along * sgn):
				continue
			for k in [3, 9]:
				out.append(["torch_stand", g + way * k + along * sgn * 2])
	return out


## A city district's ways out (its safe ground is the whole map): a torch
## post a little inside, beside each run of exit tiles on the map's edge.
static func _exit_lights(m) -> Array:
	var out: Array = []
	for e in m.exits:
		var inward := Vector2i.ZERO
		if e.x == 0:
			inward = Vector2i(1, 0)
		elif e.x == m.width - 1:
			inward = Vector2i(-1, 0)
		elif e.y == 0:
			inward = Vector2i(0, 1)
		elif e.y == m.height - 1:
			inward = Vector2i(0, -1)
		if inward == Vector2i.ZERO:
			continue
		var along := Vector2i(inward.y, inward.x)
		for sgn in [-1, 1]:
			if not m.exits.has(e + along * sgn):
				out.append(["torch_stand", e + inward * 2 + along * sgn * 2])
	return out


# --- Placing -------------------------------------------------------------

## Puts a one-tile prop at `at` when that tile is free ground and the walkable
## tiles stay one piece.
static func _place(m, ctx: Dictionary, kind: String, at: Vector2i) -> bool:
	if ctx["held"].has(at) or not m.in_bounds(at) or m.is_blocked(at) or m.prop_on(at) != Vector2i(-1, -1):
		return false
	var tile: int = m.get_tile(at)
	if tile != Tiles.GRASS and tile != Tiles.DIRT and tile != Tiles.FLOOR:
		return false
	if not m.add_prop(kind, at):
		return false
	if not Props.blocks_walk(kind):
		return true
	if _reach(m, m.spawn).size() != int(ctx["free"]) - 1:
		m.remove_prop(at)
		return false
	ctx["free"] = int(ctx["free"]) - 1
	return true


## The walkable tiles joined to `from`.
static func _reach(m, from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var i := 0
	while i < queue.size():
		var p: Vector2i = queue[i]
		i += 1
		for d in DIRS:
			var q: Vector2i = p + d
			if not seen.has(q) and not m.is_blocked(q):
				seen[q] = true
				queue.append(q)
	return seen


## The walkable tile beside a person that is nearest the square.
static func _front(m, at: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for d in DIRS:
		var t: Vector2i = at + d
		if not m.is_blocked(t) and (best.x < 0 or (t - m.spawn).length_squared() < (best - m.spawn).length_squared()):
			best = t
	return best


static func _nearest_exit(m, from: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for p in m.exits:
		if best.x < 0 or (p - from).length_squared() < (best - from).length_squared():
			best = p
	return best


## A scrambled number for a tile, for the grass costs of a path (the plain
## hash above has runs along a column).
static func _noise(p: Vector2i) -> int:
	var h: int = (p.x * 374761393 + p.y * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h ^ (h >> 16)) & 0x7fffffff


static func _hash(p: Vector2i) -> int:
	return absi((p.x * 73856093) ^ (p.y * 19349663)) >> 3


## A worn path from `a` to `b`: the cheapest way, over grass it turns to
## dirt; roads, floors and dirt already there cost less, so it follows them.
## Returns the tiles turned.
static func _path(m, a: Vector2i, b: Vector2i) -> int:
	if a == b or m.is_blocked(a) or m.is_blocked(b):
		return 0
	var cost := {a: 0}
	var from := {}
	var open: Array[Vector2i] = [a]
	while not open.is_empty():
		var bi := 0
		for i in range(1, open.size()):
			if int(cost[open[i]]) < int(cost[open[bi]]):
				bi = i
		var p: Vector2i = open[bi]
		open.remove_at(bi)
		if p == b:
			break
		for d in DIRS:
			var q: Vector2i = p + d
			if m.is_blocked(q) or (m.exits.has(q) and q != b):
				continue
			# Grass costs a little different at each tile, so equal ways are
			# not tied and a trail wanders instead of hugging an edge.
			var step := 1 if m.get_tile(q) != Tiles.GRASS else 3 + _noise(q) % 3
			var c: int = int(cost[p]) + step
			if not cost.has(q) or c < int(cost[q]):
				cost[q] = c
				from[q] = p
				if not open.has(q):
					open.append(q)
	if not from.has(b):
		return 0
	var turned := 0
	var at: Vector2i = b
	while at != a:
		if m.get_tile(at) == Tiles.GRASS and m.prop_on(at) == Vector2i(-1, -1):
			m.set_tile(at, Tiles.DIRT)
			turned += 1
		at = from[at]
	return turned

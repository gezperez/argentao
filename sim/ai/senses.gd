extends RefCounted
## Hot path (docs/SPEED.md S4): type bodies as Entity and locals by kind;
## typed property access is about 15% faster. (Godot sets the "untyped
## declaration" warning per project, not per file.)
## Senses (docs/AI.md 3.1, step A1): who and what is near, without walking
## the whole zone. Each zone keeps a grid of buckets, CELL tiles a side.
## Static and node-free; `w` is the world, always on the zone in use. Never
## preload sim/world.gd here.
##
## The grid is a cache, never saved, and always exact (docs/FIXES.md P7):
## it is filled from the zone once (first use, a load, or bodies added or
## removed outside the hooks), and then each body keeps its own bucket up
## to date as its `pos` or `alive` is written (Entity._regrid). A body that
## arrives in the zone is passed to touch(); new piles to piles_changed().

const Group = preload("res://sim/ai/group.gd")
## Bodies, typed in the hot paths (docs/SPEED.md S4).
const Entity = preload("res://sim/entity.gd")
const Memory = preload("res://sim/ai/memory.gd")
const Data = preload("res://sim/data.gd")

const CELL := 8          # tiles per bucket side
const PAD := 0           # extra tiles searched: none, the buckets are exact (P7)

const CHARS := 1       # player and adventurers
const SOLDIERS := 2    # kind "npc" with faction != "" (the caravan too, as in _fighters before)
const CREATURES := 4   # kind "npc", faction "", hostile
const FOLK := 8        # the rest: townsfolk, and fixed folk (faction "", not hostile)
const ALL := 15

## Kept equal to Profiles.HUNT_RADIUS and Profiles.ROAM_RADIUS
## (sim/ai/profiles.gd; test_senses checks).
const HUNT_RADIUS := 12
const ROAM_RADIUS := 22


## The bucket plane of `c`'s kind: 0 characters, 1 soldiers, 2 creatures,
## 3 the rest (as Entity._regrid files it).
static func kind_slot(c) -> int:
	if c.kind != "npc":
		return 0
	return 1 if c.faction != "" else (2 if c.hostile else 3)


## Which of the four kinds `c` is.
static func kind_of(w, c) -> int:
	if c.kind != "npc":
		return CHARS
	if c.faction != "":
		return SOLDIERS
	if c.hostile:
		return CREATURES
	return FOLK


## Holds a zone's grid record for its bodies' weak references (a body
## pointing at the record itself would make a cycle that is never freed).
class Holder extends RefCounted:
	var g: Dictionary


## The zone in use's grid, made and filled on first use. Filled again only
## when the zone's records were replaced (a load) or their count changed
## outside touch() (a spawn, someone leaving, a test). A new tick only
## clears the tick's marks.
static func grid(w, fill: bool = true) -> Dictionary:
	var z: Dictionary = w.zones[w.map.name]
	var g: Dictionary = z.get("grid", {})
	if g.is_empty():
		var cols: int = maxi(1, (w.map.width + CELL - 1) / CELL)
		var rows: int = maxi(1, (w.map.height + CELL - 1) / CELL)
		var cells: Array = []
		for i in cols * rows * 4:
			cells.append([])
		var piles: Array = []
		for i in cols * rows:
			piles.append([])
		var holder := Holder.new()
		g = {"cols": cols, "rows": rows, "cells": cells, "piles": piles, "piles_used": [],
			"tick": -1, "n": -1, "entities": null, "ground": null, "piles_n": -1, "piles_dirty": true,
			"arrived": {}, "needy": [], "needy_tick": -1, "holder": null,
			"asleep": z.get("asleep", {})}
		# The zone's set of sleepers (S3), shared: a character moving into a
		# new bucket wakes the creatures round it (Entity._regrid).
		z["asleep"] = g["asleep"]
		# The native grid mirrors this one (docs/ENGINE.md E3), when there is one.
		if w._space != null and w.native_grid:
			g["ns"] = w._space
			g["gid"] = w.next_grid_id()
			w._space.grid_reset(g["gid"], w.map.width, w.map.height)
		holder.g = g
		# The zone keeps the holder; the record does not (no cycle).
		z["grid_holder"] = holder
		z["grid"] = g
	if fill and (int(g["n"]) != w.entities.size() or not is_same(g["entities"], w.entities)):
		_fill(w, g)
	if int(g["tick"]) != w.tick:
		# Who came back or arrived stays marked until the tick ends; piles
		# are looked at afresh each tick.
		g["arrived"].clear()
		g["piles_dirty"] = true
		g["tick"] = w.tick
	return g


## The zone in use's grid, ready for its tick. Called once at the top of
## World._step_zone: fills only when needed (see grid()).
static func rebuild(w) -> void:
	grid(w)


## Files every body of the zone in use in its bucket, from scratch.
static func _fill(w, g: Dictionary) -> void:
	var cells: Array = g["cells"]
	for bucket in cells:
		bucket.clear()
	if g.has("ns"):
		g["ns"].grid_reset(g["gid"], w.map.width, w.map.height)
	var holder = w.zones[w.map.name]["grid_holder"]
	var ref: WeakRef = weakref(holder)
	g["entities"] = w.entities
	g["n"] = w.entities.size()
	g["needy_tick"] = -1
	for c in w.entities.values():
		c.cell = -1
		c._grid_ref = ref
		c._regrid()


## Effects a friend's spell may end (docs/AI.md H2).
const AILMENTS := ["paralysed", "rooted", "bleeding", "burning", "poisoned"]


static func _ails(c) -> bool:
	if c.effects.is_empty():
		return false
	for effect in AILMENTS:
		if c.effects.has(effect):
			return true
	return false


## Characters below half health or held, bleeding, burning or poisoned
## when first asked in the zone's tick: the only ones a healer's reflex
## need look at (docs/AI.md H1). Made from the character buckets alone,
## once per tick (P7). Check their state now before acting.
static func needy(w) -> Array:
	var g: Dictionary = grid(w)
	var needy: Array = g["needy"]
	if int(g["needy_tick"]) != w.tick:
		needy.clear()
		var cells: Array = g["cells"]
		for i in int(g["cols"]) * int(g["rows"]):
			for c in cells[i]:
				if c.alive and (c.hp * 2 < c.max_hp or _ails(c)):
					needy.append(c)
		g["needy_tick"] = w.tick
	return needy


static func _cell(g: Dictionary, at: Vector2i) -> int:
	var cx: int = clampi(at.x / CELL if at.x >= 0 else 0, 0, int(g["cols"]) - 1)
	var cy: int = clampi(at.y / CELL if at.y >= 0 else 0, 0, int(g["rows"]) - 1)
	return cy * int(g["cols"]) + cx


## `e` arrived in the zone in use, or moved further than a step, or came
## back to life (`arrived`: it was not among the living when the zone's
## tick began). Call it after the move, on the zone `e` is now in. Files a
## newcomer in this zone's grid (its moves keep it there from then on).
static func touch(w, e, arrived: bool) -> void:
	var z: Dictionary = w.zones[w.map.name]
	var g: Dictionary = z.get("grid", {})
	if g.is_empty():
		# No grid here yet (nobody has been here since a load): a character
		# or soldier arriving still wakes the same creatures a grid would,
		# so a loaded world wakes what the world it was saved from wakes.
		if e.kind != "npc" or e.faction != "":
			_wake_without_grid(w, z, e)
		return
	if arrived and int(g["tick"]) == w.tick:
		g["arrived"][e.id] = true
	var holder = z["grid_holder"]
	if e._grid_ref == null or e._grid_ref.get_ref() != holder:
		# Out of its old zone's grid first, then into this one.
		if e._grid_ref != null:
			var was = e._grid_ref.get_ref()
			if was != null and e.cell >= 0 and e.cell < was.g["cells"].size():
				was.g["cells"][e.cell].erase(e)
				if was.g.has("ns"):
					was.g["ns"].grid_file(was.g["gid"], e.id, -1, 0, 0)
		e.cell = -1
		e._grid_ref = weakref(holder)
		if is_same(g["entities"], w.entities) and w.entities.get(e.id) == e and int(g["n"]) == w.entities.size() - 1:
			# The one new body of this zone, filed by hand: no refill needed.
			g["n"] = w.entities.size()
	e._regrid()
	# A character or soldier arriving wakes the creatures round it (S3).
	if e.cell >= 0 and (e.kind != "npc" or e.faction != "") and not g["asleep"].is_empty():
		e._wake_round(g, e.cell)


## The sleepers Entity._wake_round would wake round `e`, found from the
## zone's bodies (no grid): creatures and beasts whose bucket is within two
## rings of `e`'s.
static func _wake_without_grid(w, z: Dictionary, e) -> void:
	var asleep: Dictionary = z.get("asleep", {})
	if asleep.is_empty():
		return
	var cols: int = maxi(1, (w.map.width + CELL - 1) / CELL)
	var rows: int = maxi(1, (w.map.height + CELL - 1) / CELL)
	var cx: int = clampi(e.pos.x / CELL if e.pos.x >= 0 else 0, 0, cols - 1)
	var cy: int = clampi(e.pos.y / CELL if e.pos.y >= 0 else 0, 0, rows - 1)
	for c in w.entities.values():
		if not asleep.has(c.id) or c.kind != "npc" or c.faction != "" or not c.alive:
			continue
		var x: int = clampi(c.pos.x / CELL if c.pos.x >= 0 else 0, 0, cols - 1)
		var y: int = clampi(c.pos.y / CELL if c.pos.y >= 0 else 0, 0, rows - 1)
		if absi(x - cx) <= Entity.WAKE_RINGS and absi(y - cy) <= Entity.WAKE_RINGS:
			asleep.erase(c.id)


## A pile appeared on a new tile of the zone in use.
static func piles_changed(w) -> void:
	var g: Dictionary = w.zones[w.map.name].get("grid", {})
	if not g.is_empty():
		g["piles_dirty"] = true


## Entities of `kinds` within `radius` tiles (by w.distance) of `at`,
## alive now. Appends to `out` (cleared first). kinds: bit flags above.
## `arrivals` false leaves out whoever came back to life or arrived since
## the zone's tick began (they were not there when it began). Sorted by
## nothing: callers pick with the tie rule.
static func near(w, at: Vector2i, radius: int, kinds: int, out: Array, arrivals: bool = true) -> void:
	out.clear()
	var g: Dictionary = grid(w)
	if g.has("ns"):
		var arrived_ids: Dictionary = g["arrived"]
		for id in g["ns"].grid_near(g["gid"], at.x, at.y, radius, kinds):
			var c = w.entities.get(id)
			if c != null and c.alive and (arrivals or not arrived_ids.has(id)):
				out.append(c)
		return
	var cells: Array = g["cells"]
	var cols: int = g["cols"]
	var rows: int = g["rows"]
	var plane: int = cols * rows
	var r: int = radius
	var x0: int = clampi(maxi(0, at.x - r) / CELL, 0, cols - 1)
	var x1: int = clampi(maxi(0, at.x + r) / CELL, 0, cols - 1)
	var y0: int = clampi(maxi(0, at.y - r) / CELL, 0, rows - 1)
	var y1: int = clampi(maxi(0, at.y + r) / CELL, 0, rows - 1)
	var arrived: Dictionary = g["arrived"]
	for slot in 4:
		if (kinds & (1 << slot)) == 0:
			continue
		for cy in range(y0, y1 + 1):
			for cx in range(x0, x1 + 1):
				for c: Entity in cells[slot * plane + cy * cols + cx]:
					if not arrivals and arrived.has(c.id):
						continue
					# In reach (w.distance written out). Alive and still of this
					# zone: one that left without a hook stays filed until a refill.
					if maxi(absi(c.pos.x - at.x), absi(c.pos.y - at.y)) <= radius and c.alive and w.entities.get(c.id) == c:
						out.append(c)


## Whether anyone `e` could pick as a target may be near (docs/AI.md A3):
## a character, or for a soldier another soldier, in `e`'s bucket or the
## rings of buckets round it. Enough rings to cover its aggro range: one
## ring up to CELL, two up to 2 * CELL. Reads bucket sizes, not distances, so it may say yes
## when nobody is in range (then the creature simply thinks as before);
## it never says no when someone is.
static func anyone_near(w, e: Entity) -> bool:
	var g: Dictionary = grid(w)
	if g.has("ns"):
		var ids: PackedInt32Array = g["ns"].grid_candidates(g["gid"], e.pos.x, e.pos.y, e.aggro_range + PAD, e.faction != "", e.id, 8)
		for id in ids:
			var c = w.entities.get(id)
			if c != null and c.alive:
				return true
		if ids.size() < 8:
			return false
	var cells: Array = g["cells"]
	var cols: int = g["cols"]
	var rows: int = g["rows"]
	var plane: int = cols * rows
	var rings: int = maxi(1, (int(e.aggro_range) + PAD + CELL - 1) / CELL)
	var soldier: bool = e.faction != ""
	var cx: int = clampi(e.pos.x / CELL if e.pos.x >= 0 else 0, 0, cols - 1)
	var cy: int = clampi(e.pos.y / CELL if e.pos.y >= 0 else 0, 0, rows - 1)
	for y in range(maxi(0, cy - rings), mini(rows - 1, cy + rings) + 1):
		for x in range(maxi(0, cx - rings), mini(cols - 1, cx + rings) + 1):
			var i: int = y * cols + x
			# Only bodies still alive and of this zone count: one that left
			# without a hook stays filed until a refill, and a world loaded
			# from a save has no such leftovers, so counting them would make
			# a loaded world think differently from the one it was saved from.
			for c in cells[i]:
				if c.alive and w.entities.get(c.id) == c:
					return true
			if soldier:
				for c in cells[plane + i]:
					if c != e and c.alive and w.entities.get(c.id) == c:
						return true
	return false


## Piles on the ground within `radius` of `at`: appends their tiles to `out`
## (cleared first).
static func piles_near(w, at: Vector2i, radius: int, out: Array) -> void:
	out.clear()
	var g: Dictionary = grid(w)
	if g["piles_dirty"] or int(g["piles_n"]) != w.ground.size() or not is_same(g["ground"], w.ground):
		var piles: Array = g["piles"]
		for i in g["piles_used"]:
			piles[i].clear()
		g["piles_used"].clear()
		for tile in w.ground:
			var i: int = _cell(g, tile)
			if piles[i].is_empty():
				g["piles_used"].append(i)
			piles[i].append(tile)
		g["piles_n"] = w.ground.size()
		g["ground"] = w.ground
		g["piles_dirty"] = false
	var cols: int = g["cols"]
	var rows: int = g["rows"]
	var x0: int = clampi(maxi(0, at.x - radius) / CELL, 0, cols - 1)
	var x1: int = clampi(maxi(0, at.x + radius) / CELL, 0, cols - 1)
	var y0: int = clampi(maxi(0, at.y - radius) / CELL, 0, rows - 1)
	var y1: int = clampi(maxi(0, at.y + radius) / CELL, 0, rows - 1)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			for tile in g["piles"][cy * cols + cx]:
				if w.ground.has(tile) and w.distance(tile, at) <= radius:
					out.append(tile)


## Inserts `c` into `list`, kept nearest to `at` first, then lower id.
static func insert_nearest(w, list: Array, c, at: Vector2i, d: int = -1) -> void:
	if d < 0:
		d = w.distance(c.pos, at)
	var i: int = list.size()
	while i > 0:
		var o = list[i - 1]
		var od: int = w.distance(o.pos, at)
		if od < d or (od == d and o.id < c.id):
			break
		i -= 1
	list.insert(i, c)


## Whether `a` comes before `b` by the tie rule, seen from `at`.
static func nearer(w, a, b, at: Vector2i) -> bool:
	var da: int = w.distance(a.pos, at)
	var db: int = w.distance(b.pos, at)
	return da < db or (da == db and a.id < b.id)


## The tile a looter goes for: any pile within 5 tiles; someone's death bag
## within 8, but only for the greedy; one still someone else's kill, never.
## Nearest first, then lower row, then lower column. (-1, -1) if none.
static func pile_for(w, e) -> Vector2i:
	var tiles: Array = []
	piles_near(w, e.pos, 8, tiles)
	var best := Vector2i(-1, -1)
	var best_d := 999
	for at in tiles:
		var bag: bool = w.ground[at].get("bag", false)
		if bag and e.greedy <= 0.5:
			continue
		if w.loot_owned_by_other(e, at):
			continue
		# A teammate's pile is never taken while the teammate is near,
		# whatever its timer says (docs/AI.md T2).
		var owner = w.entities.get(int(w.ground[at].get("owner", -1)))
		if owner != null and Group.mates(owner, e) and w.distance(owner.pos, at) <= Data.TEAM_XP_RANGE:
			continue
		var d: int = w.distance(at, e.pos)
		if d > (8 if bag else 5):
			continue
		if d < best_d or (d == best_d and (at.y < best.y or (at.y == best.y and at.x < best.x))):
			best = at
			best_d = d
	return best


## What an adventurer sees for one decision (the old Brain._scan, and the
## pile and health share). Fills and returns e.percept:
##   foes      nearest first: creatures targeting it within 8, characters
##             with threat on it within 8
##   enemies   nearest first: characters it could fight within 10
##   allies, hostiles  counts of characters within 10
##   ally_foe  the nearest creature within 8 targeting a friendly character
##   prey      the nearest fitting creature (level, home, safe ground, claims;
##             not stronger than what killed it here lately, F5)
##   pile      the tile to loot, or (-1, -1)
##   hp_share  its health share
static func look(w, e: Entity) -> Dictionary:
	if w.profile:
		w.prof["n:scans"] = int(w.prof.get("n:scans", 0)) + 1
	var foes: Array = []
	var ally_foe: Entity = null
	var prey: Entity = null
	# The best ones' distances, kept beside them (FIXES P6).
	var ally_foe_d := 0
	var prey_d := 0
	var enemies_near: Array = []
	var allies := 0
	var hostiles := 0
	var seen: Array = []
	var cands: Array = []
	var taken := {}
	# Where it died lately, nothing as strong as what killed it (F5).
	var top: int = mini(e.level + 2, Memory.level_cap(w, e))
	near(w, e.pos, HUNT_RADIUS, ALL, seen)
	for c: Entity in seen:
		if c == e:
			continue
		var d: int = w.distance(c.pos, e.pos)
		if w.is_character(c):
			# Other characters (P5): who struck it, who it could fight, friends.
			if c.ghost or c.hidden or d > 10:
				continue
			# What a friendly character is already going for is not prey
			# (below): two who decide at once would both walk to it, and one
			# turns back when the other's first blow claims it. Teammates
			# hunt together (docs/AI.md T1).
			if c.target_id >= 0 and c.alive and not Group.mates(c, e) and not w.enemies(c, e):
				taken[c.target_id] = true
			# A teammate is never a foe and always a friend (docs/AI.md T1):
			# counted before the costly tests (FIXES P6).
			if Group.mates(c, e):
				allies += 1
				continue
			var harms: bool = w._can_harm(e, c) and not w.peaceful(e, c)
			if harms and int(e.threat.get(c.id, 0)) > 0 and d <= 8:
				insert_nearest(w, foes, c, e.pos, d)
			elif harms:
				insert_nearest(w, enemies_near, c, e.pos, d)
			if w._can_harm(c, e):
				hostiles += 1
			elif not w.enemies(c, e):
				allies += 1
			continue
		if c.target_id == e.id:
			if d <= 8:
				insert_nearest(w, foes, c, e.pos, d)
			continue
		if c.target_id >= 0 and d <= 8 and (ally_foe == null or d < ally_foe_d or (d == ally_foe_d and c.id < ally_foe.id)):
			var victim: Entity = w.entities.get(c.target_id)
			if victim != null and victim != e and w.is_character(victim) and (not w.enemies(victim, e) or Group.mates(victim, e)) and w._can_harm(e, c):
				ally_foe = c
				ally_foe_d = d
		if c.hostile and c.faction == "" and c.level <= top and c.level >= e.level - 8:
			if w.distance(c.pos, e.home) <= ROAM_RADIUS and not w.map.is_safe(c.pos) and w._can_harm(e, c):
				cands.append(c)
	# The nearest fitting creature nobody friendly is going for.
	for c: Entity in cands:
		if c.id != e.target_id and taken.has(c.id):
			continue
		var d: int = w.distance(c.pos, e.pos)
		if prey == null or d < prey_d or (d == prey_d and c.id < prey.id):
			prey = c
			prey_d = d
	e.percept = {"foes": foes, "ally_foe": ally_foe, "prey": prey, "enemies": enemies_near, "allies": allies, "hostiles": hostiles,
		"pile": pile_for(w, e), "hp_share": float(e.hp) / float(maxi(1, e.max_hp))}
	return e.percept


## Creatures and soldiers fighting `e` now, within 8 tiles, nearest first.
static func foes_on(w, e) -> Array:
	var seen: Array = []
	near(w, e.pos, 8, SOLDIERS | CREATURES | FOLK, seen)
	var found: Array = []
	for c in seen:
		if c.target_id == e.id:
			insert_nearest(w, found, c, e.pos)
	return found

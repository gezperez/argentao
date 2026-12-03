extends RefCounted
## Living towns: townsfolk, flow fields, walking, queues, booking spots, adventurers' shops (docs/PEOPLE.md 5).
## Moved out of sim/world.gd (docs/SPLIT.md); no rule changed. Static and
## node-free; `w` is the world.

const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const Group = preload("res://sim/ai/group.gd")
const Steer = preload("res://sim/ai/steer.gd")


static func is_townsfolk(w, e) -> bool:
	return e.kind == "npc" and Data.NPCS.has(e.template) and Data.NPCS[e.template].get("townsfolk", false)


## The town's spots in the zone in use, worked out once from where its folk
## stand: {"merchant": tile, "banker": tile, "healer": tile} (the tile in
## front of each, toward the square), "fountain", and lists of "gate" and
## "bench" tiles. Empty when the zone has no town.
static func town_spots(w) -> Dictionary:
	var z: Dictionary = w.zones[w.map.name]
	if z.has("spots"):
		return z["spots"]
	var spots := {}
	if w.map.town != "":
		var ids: Array = w.entities.keys()
		ids.sort()
		for id in ids:
			var f = w.entities[id]
			if f.kind != "npc" or f.move_delay > 0 or not w.map.is_safe(f.pos):
				continue
			var kind := ""
			if f.vendor:
				kind = "merchant"
			elif f.banker:
				kind = "banker"
			elif Data.NPCS.get(f.template, {}).get("healer", false):
				kind = "healer"
			if kind == "" or spots.has(kind):
				continue
			var best := Vector2i(-1, -1)
			for d in w.DIRS:
				var t: Vector2i = f.pos + d
				if w.map.is_safe(t) and not w.map.is_blocked(t) and (best.x < 0 or w.distance(t, w.map.spawn) < w.distance(best, w.map.spawn)):
					best = t
			if best.x >= 0:
				spots[kind] = {"tile": best, "folk": f.id}
		spots["fountain"] = w.map.spawn
		var r: Rect2i = w.map.safe_rect
		var cx: int = r.position.x + r.size.x / 2
		var cy: int = r.position.y + r.size.y / 2
		var gates: Array = []
		for t in [Vector2i(cx, r.position.y + 1), Vector2i(cx, r.end.y - 2), Vector2i(r.position.x + 1, cy), Vector2i(r.end.x - 2, cy)]:
			if not w.map.is_blocked(t):
				gates.append(t)
		spots["gate"] = gates
		var benches: Array = []
		for t in [Vector2i(r.position.x + 2, r.position.y + 2), Vector2i(r.end.x - 3, r.position.y + 2),
				Vector2i(r.position.x + 2, r.end.y - 3), Vector2i(r.end.x - 3, r.end.y - 3),
				w.map.spawn + Vector2i(-3, 2), w.map.spawn + Vector2i(3, 2)]:
			# Never on a way out (a dock or the road to the training grounds).
			if w.map.is_safe(t) and not w.map.is_blocked(t) and not w.map.exits.has(t):
				benches.append(t)
		spots["bench"] = benches
	z["spots"] = spots
	return spots


## Steps to `goal` over the whole map, worked out once per goal and zone (a
## breadth-first distance field ignoring who stands where), so many walkers
## share one search (docs/PEOPLE.md 4.2).
static func flow(w, goal: Vector2i) -> PackedInt32Array:
	var z: Dictionary = w.zones[w.map.name]
	if not z.has("flows"):
		z["flows"] = {}
	if z["flows"].has(goal):
		return z["flows"][goal]
	if w._space != null:
		z["flows"][goal] = _native_flow(w, goal)
		return z["flows"][goal]
	var field := PackedInt32Array()
	field.resize(w.map.width * w.map.height)
	field.fill(-1)
	# A goal in town needs routes only in and around the town: walkers from
	# further off search their own way in (walk_to). Much cheaper to build.
	var bounds := Rect2i(0, 0, w.map.width, w.map.height)
	if w.map.town != "" and w.map.is_safe(goal):
		bounds = w.map.safe_rect.grow(6).intersection(bounds)
	# Folk who never move (merchant, banker...) are walls to walk around.
	var still := {}
	for id in w.entities:
		if w.entities[id].alive and w.entities[id].move_delay <= 0 and w.entities[id].kind == "npc":
			still[w.entities[id].pos] = true
	if w.map.in_bounds(goal):
		field[goal.y * w.map.width + goal.x] = 0
		var queue: Array[Vector2i] = [goal]
		var head := 0
		while head < queue.size():
			var p: Vector2i = queue[head]
			head += 1
			var next: int = field[p.y * w.map.width + p.x] + 1
			for d in w.DIRS:
				var n: Vector2i = p + d
				if not bounds.has_point(n) or w.map.is_blocked(n) or w.map.exits.has(n) or still.has(n) or field[n.y * w.map.width + n.x] >= 0:
					continue
				field[n.y * w.map.width + n.x] = next
				queue.append(n)
	z["flows"][goal] = field
	return field


## flow() on the C++ Space (docs/ENGINE.md E3): the same bounds and the same
## walls-to-walk-round, the breadth-first search itself native.
static func _native_flow(w, goal: Vector2i) -> PackedInt32Array:
	var bounds := Rect2i(0, 0, w.map.width, w.map.height)
	if w.map.town != "" and w.map.is_safe(goal):
		bounds = w.map.safe_rect.grow(6).intersection(bounds)
	var still := PackedInt32Array()
	for id in w.entities:
		var c = w.entities[id]
		if c.alive and c.move_delay <= 0 and c.kind == "npc" and w.map.in_bounds(c.pos):
			still.append(c.pos.y * w.map.width + c.pos.x)
	return w._space.flow(w._space_zone(), goal, bounds, still)


## How many steps from `p` to `goal` (-1: no way).
static func steps_to(w, p: Vector2i, goal: Vector2i) -> int:
	if not w.map.in_bounds(p):
		return -1
	return flow(w, goal)[p.y * w.map.width + p.x]


## Whether `other` steps aside for `e`: townsfolk, and adventurers of a
## friendly side not fighting or fleeing. You are always let past. Otherwise
## someone walking only gives way when it costs it no ground, and in a queue
## the later ones make way for the earlier.
static func yields(w, other, e) -> bool:
	if other == null or not other.alive or other == e or other.move_delay <= 0:
		return false
	# Teammates let each other past (docs/AI.md T1).
	if Group.mates(other, e):
		return true
	# A caravan's escort makes way for its wagon (FACTIONS 7).
	if e.template in ["caravan", "host_caravan"] and other.guard_post and other.faction == e.faction:
		return true
	var willing: bool = is_townsfolk(w, other) or (other.kind == "adventurer" and w.is_character(e) and not w.enemies(other, e) and not (other.activity in ["fight", "flee"]))
	# In the same queue the later one makes way for the earlier, whoever
	# that is: a townsman first in line behind a waiting adventurer would
	# otherwise wait for ever (and the adventurer with him).
	if willing and e.kind == "player":
		return true
	var queued: bool = other.booked >= 0 and e.booked >= 0 and other.errand == e.errand
	if queued and (willing or (other.kind == "adventurer" and is_townsfolk(w, e))):
		return e.booked < other.booked or (e.booked == other.booked and e.id < other.id)
	if not willing:
		return false
	var going: Vector2i = _walk_goal(w, other)
	if going.x < 0:
		return true
	return steps_to(w, e.pos, going) <= steps_to(w, other.pos, going)


## Where a walker is headed, or (-1, -1) when it is staying put.
static func _walk_goal(w, e) -> Vector2i:
	if e.wait_until > w.tick:
		return Vector2i(-1, -1)
	if e.booked >= 0 and town_spots(w).has(e.errand):
		var tile: Vector2i = town_spots(w)[e.errand]["tile"]
		# Waiting its turn a couple of tiles off: it is staying put.
		var q: Array = spot_queue(w, e.errand)
		if (q.is_empty() or q[0] != e.id) and w.distance(e.pos, tile) <= 2:
			return Vector2i(-1, -1)
		return tile
	if is_townsfolk(w, e) and e.errand != "":
		return e.goal
	return Vector2i(-1, -1)


## Swaps two neighbours' places: the one walking and the one in the way.
static func _swap(w, e, other) -> void:
	var a: Vector2i = e.pos
	var b: Vector2i = other.pos
	e.heading = b - a
	e.prev_pos = a
	other.prev_pos = b
	e.pos = b
	other.pos = a
	w.occupancy[b] = e.id
	w.occupancy[a] = other.id
	var step_ticks: int = int(round(e.move_delay * w._cooldown_scale(e, false)))
	e.move_at = w._after(e, e.move_at, step_ticks, true)
	# The one swapped with waits as long (set before its own turn, it would
	# have counted one tick less: _due keeps that).
	other.move_at = maxi(other.move_at, w._due(other, step_ticks))
	e.moved_tick = w.tick
	other.moved_tick = w.tick


## One step along the flow toward `goal`. Friendly walkers in the way swap
## places; blocked for a second, it steps around. True when it moved.
static func walk_to(w, e, goal: Vector2i) -> bool:
	if w.tick < e.move_at or e.pos == goal:
		return false
	var field: PackedInt32Array = flow(w, goal)
	var here: int = field[e.pos.y * w.map.width + e.pos.x] if w.map.in_bounds(e.pos) else -1
	if here < 0:
		# Outside the routes (far from town): steered like anywhere else
		# (docs/AI.md A2), searching as far as the goal is. The old capped
		# search (24 tiles) could never reach a goal further off, and its
		# blind step then stood the walker still for good; at the head of a
		# queue that froze the whole line.
		return Steer.toward(w, e, goal, w.distance(e.pos, goal) + 6, true)
	for d in w.DIRS:
		var n: Vector2i = e.pos + d
		if not w.map.in_bounds(n) or field[n.y * w.map.width + n.x] != here - 1:
			continue
		if not w.occupancy.has(n):
			if w.try_move(e, d):
				e.blocked_ticks = 0
				return true
			continue
		var other = w.entities.get(w.occupancy[n])
		if yields(w, other, e) and not w._blocked(e, "move"):
			_swap(w, e, other)
			e.blocked_ticks = 0
			return true
	e.blocked_ticks += 1
	# Stuck behind someone who will not move: a short way round them (the
	# search sees who stands where), else a free tile no further away.
	if e.blocked_ticks >= w.TICKS_PER_SECOND:
		var around: Vector2i = w.path_step(e, goal, 8)
		if around != Vector2i.ZERO and w.try_move(e, around):
			e.blocked_ticks = 0
			return true
		for d in w.DIRS:
			var n: Vector2i = e.pos + d
			if w.map.in_bounds(n) and field[n.y * w.map.width + n.x] >= 0 and field[n.y * w.map.width + n.x] <= here + 1 and w.is_walkable(n):
				if w.try_move(e, d):
					e.blocked_ticks = 0
					return true
	return false


## The queue at a spot (merchant, banker, healer): ids in the order they
## joined. Rebuilt from the walkers themselves, so it needs no saving.
static func spot_queue(w, kind: String) -> Array:
	var z: Dictionary = w.zones[w.map.name]
	if not z.has("queues"):
		z["queues"] = {}
		var waiting: Array = []
		for id in w.entities:
			var b = w.entities[id]
			if b.alive and b.booked >= 0 and b.errand != "":
				waiting.append(b)
		waiting.sort_custom(func(a, b): return a.booked < b.booked or (a.booked == b.booked and a.id < b.id))
		for b in waiting:
			if not z["queues"].has(b.errand):
				z["queues"][b.errand] = []
			z["queues"][b.errand].append(b.id)
	if not z["queues"].has(kind):
		z["queues"][kind] = []
	var q: Array = z["queues"][kind]
	# Drop whoever left the queue (died, gave up, went elsewhere).
	for i in range(q.size() - 1, -1, -1):
		var b = w.entities.get(q[i])
		if b == null or not b.alive or b.errand != kind or b.booked < 0:
			q.remove_at(i)
	return q


static func book(w, e, kind: String) -> void:
	e.errand = kind
	e.booked = w.tick
	var q: Array = spot_queue(w, kind)
	# Kept in the order a loaded world rebuilds it: by when, then by id
	# (rejoining takes a new place, not the old one).
	q.erase(e.id)
	var at: int = q.size()
	for i in range(q.size()):
		var o = w.entities.get(q[i])
		if o != null and (o.booked > e.booked or (o.booked == e.booked and o.id > e.id)):
			at = i
			break
	q.insert(at, e.id)


static func unbook(w, e) -> void:
	if e.booked >= 0 and e.errand != "":
		spot_queue(w, e.errand).erase(e.id)
	e.booked = -1


## Walks a queued errand: the first in line goes to the counter, the rest
## wait a couple of tiles off. True once it stands at the counter.
static func walk_queue(w, e) -> bool:
	var spot: Dictionary = town_spots(w).get(e.errand, {})
	if spot.is_empty():
		return false
	var tile: Vector2i = spot["tile"]
	if e.pos == tile:
		return true
	var q: Array = spot_queue(w, e.errand)
	if not q.is_empty() and q[0] == e.id:
		walk_to(w, e, tile)
	elif w.distance(e.pos, tile) > 2:
		walk_to(w, e, tile)
	return e.pos == tile


## An adventurer at the merchant's counter: sells what it picked up, buys
## potions and arrows back to what it carries out. Quiet: no "You..." lines.
static func adventurer_shop(w, e) -> void:
	var spot: Dictionary = town_spots(w).get("merchant", {})
	var folk = w.entities.get(spot.get("folk", -1))
	if folk == null or w.enemy_town(e):
		return
	e.heading = folk.pos - e.pos
	for item_id in e.inventory.keys():
		var item: Dictionary = Data.ITEMS.get(item_id, {})
		if item.is_empty() or item.get("no_sell", false) or item_id in ["red_potion", "blue_potion", "arrow"]:
			continue
		var n: int = int(e.inventory[item_id])
		e.gold += Combat.sell_price(e, item_id) * n
		e.inventory.erase(item_id)
	var want := {"red_potion": int(e.kit.get("red", 6)), "blue_potion": int(e.kit.get("blue", 0)), "arrow": int(e.kit.get("arrows", 0))}
	for item_id in want:
		if not Data.ITEMS.has(item_id) or not w.shop_list().has(item_id):
			continue
		var bundle: int = int(Data.ITEMS[item_id].get("bundle", 1))
		var price: int = Combat.buy_price(e, item_id) * bundle
		while int(e.inventory.get(item_id, 0)) < int(want[item_id]) and e.gold >= price:
			if not w.add_item(e, item_id, bundle):
				break
			e.gold -= price


## Gold above what it likes to carry goes to the bank.
static func adventurer_bank(w, e) -> void:
	var keep: int = 9000 if e.rich else 800
	if e.gold > keep:
		e.bank_gold += e.gold - keep
		e.gold = keep

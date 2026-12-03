extends RefCounted
## Faction events (docs/FACTIONS.md 7), Phase H1: a world clock starts one
## event about every 20-30 minutes of play, one at a time. H1 has the
## Border; the Relic and the Caravan come in H2. Static and node-free.

const Data = preload("res://sim/data.gd")
const Towns = preload("res://sim/towns.gd")
const Steer = preload("res://sim/ai/steer.gd")
const Dice = preload("res://sim/dice.gd")

const EVERY_MIN := 20 * 60 * 20
const EVERY_MAX := 30 * 60 * 20
## The Border: a 6x6 zone in the Marches, held 180 s in total within 20 min.
const BORDER_ZONE := "the_marches"
const BORDER_SIZE := 6
const BORDER_HOLD := 180
const BORDER_TICKS := 20 * 60 * 20
const BORDER_POINTS := 150
const BORDER_REPUTATION := 50
const SQUAD := 4
## Adventurers this level or more may answer an event in their zone.
const ANSWER_LEVEL := 20


## Called once a second by the world.
static func tick(w) -> void:
	if w.next_event < 0:
		w.next_event = w.tick + Dice.between(w.rng, EVERY_MIN, EVERY_MAX)
	if w.event.is_empty():
		if w.tick >= w.next_event:
			var kinds: Array = ["border", "relic", "caravan"]
			if not start(w, kinds[Dice.between(w.rng, 0, kinds.size() - 1)]):
				w.next_event = w.tick + EVERY_MIN
		return
	match str(w.event["kind"]):
		"border":
			_border_second(w)
		"relic":
			_relic_second(w)
		"caravan":
			_caravan_second(w)


## Starts an event now (the clock does it; tests call it directly).
static func start(w, kind: String) -> bool:
	if not w.event.is_empty():
		return false
	if kind == "relic":
		return start_relic(w)
	if kind == "caravan":
		return start_caravan(w)
	if kind == "border":
		if not w.zones.has(BORDER_ZONE):
			return false
		var current: String = w.map.name
		w._use_zone(BORDER_ZONE)
		var rect: Rect2i = _border_rect(w)
		var squad: Array = []
		# The enemy squad: soldiers of the side against yours (both sides
		# when you have none), posted on the zone.
		var group: String = w.side_group(w.player.side) if w.player != null else ""
		var templates: Array = ["ember_soldier"] if group == "concord" else (["concord_soldier"] if group == "host" else ["concord_soldier", "ember_soldier"])
		var centre: Vector2i = rect.position + rect.size / 2
		for i in range(SQUAD):
			var at: Vector2i = w._free_near(centre + Vector2i(rect.size.x / 2 + 2 + i % 2, i / 2 * 2 - 1))
			if at.x < 0:
				continue
			var s = w.spawn_npc(templates[i % templates.size()], at)
			s.home = centre
			s.guard_post = true
			squad.append(s.id)
		w._use_zone(current)
		w.event = {"kind": "border", "zone": BORDER_ZONE, "rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
			"ends": w.tick + BORDER_TICKS, "progress": {"concord": 0, "host": 0}, "contrib": {}, "squad": squad}
		_announce(w, "The Border: a crossing in the Marches is up for the taking. Hold it for three minutes.")
		return true
	return false


static func rect_of(w) -> Rect2i:
	var r: Array = w.event.get("rect", [0, 0, 0, 0])
	return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))


## Open ground near the middle of the Marches, out of any town.
static func _border_rect(w) -> Rect2i:
	var centre := Vector2i(w.map.width / 2, w.map.height / 2)
	for r in range(0, 30):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var rect := Rect2i(centre + Vector2i(dx, dy), Vector2i(BORDER_SIZE, BORDER_SIZE))
				if _open(w, rect):
					return rect
	return Rect2i(centre, Vector2i(BORDER_SIZE, BORDER_SIZE))


static func _open(w, rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var t := Vector2i(x, y)
			if w.map.is_blocked(t) or w.map.is_safe(t) or w.map.exits.has(t):
				return false
	return true


## Who holds the zone this second: only one side inside makes progress;
## both inside, it freezes.
static func _border_second(w) -> void:
	var ev: Dictionary = w.event
	var z: Dictionary = w.zones[str(ev["zone"])]
	var rect: Rect2i = rect_of(w)
	var present := {}
	var inside: Array = []
	for id in z["entities"]:
		var e = z["entities"][id]
		if not e.alive or e.ghost or not rect.has_point(e.pos):
			continue
		var g: String = w._group_of(e)
		# The Border is one army against the other: an Unsworn ("renegade")
		# cannot take part and counts for nobody (DECISIONS 48).
		if g != "concord" and g != "host":
			continue
		present[g] = true
		if w.is_character(e):
			inside.append(e)
	if present.size() == 1:
		var g: String = present.keys()[0]
		ev["progress"][g] = int(ev["progress"][g]) + 1
		for e in inside:
			if w._group_of(e) == g:
				ev["contrib"][str(e.id)] = int(ev["contrib"].get(str(e.id), 0)) + 1
		if int(ev["progress"][g]) >= BORDER_HOLD:
			_end_border(w, g)
			return
	if w.tick >= int(ev["ends"]):
		_end_border(w, "")


static func _end_border(w, winner: String) -> void:
	var ev: Dictionary = w.event
	var z: Dictionary = w.zones[str(ev["zone"])]
	if winner == "":
		_announce(w, "The Border: nobody held the crossing. The armies fall back.")
	else:
		_announce(w, "The Border: %s holds the crossing!" % ("the Concord" if winner == "concord" else "the Host"))
		# Only taking part pays: whoever of the winning side stood in the zone.
		for key in ev["contrib"]:
			var e = z["entities"].get(int(key))
			if e == null and w.player != null and w.player.id == int(key):
				e = w.player
			if e == null or w._group_of(e) != winner:
				continue
			var share: float = minf(1.0, float(ev["contrib"][key]) / float(BORDER_HOLD / 2))
			reward(w, e, BORDER_POINTS, int(ceil(BORDER_REPUTATION * share)))
	# The squad goes home.
	_end(w)


static func reward(w, e, points: int, rep: int) -> void:
	var wallet: String = w.side_group(e.side)
	if wallet == "":
		return
	e.points[wallet] = int(e.points.get(wallet, 0)) + points
	change_reputation(w, e, rep)
	w._tell(e, "+%d faction points and +%d reputation." % [points, rep])


## Reputation with one's own side (FACTIONS 8): only events raise it, at
## most 100 an event; hurting one's own side lowers it.
static func change_reputation(w, e, amount: int) -> void:
	var g: String = w.side_group(e.side)
	if g == "":
		return
	var before: int = int(e.reputation.get(g, 0))
	var after: int = maxi(0, before + clampi(amount, -1000, 100))
	e.reputation[g] = after
	if before < Data.LEGEND_REPUTATION and after >= Data.LEGEND_REPUTATION:
		w._tell(e, "You are now a Legend of the %s." % ("Concord" if g == "concord" else "Host"))
	elif before >= Data.LEGEND_REPUTATION and after < Data.LEGEND_REPUTATION:
		w._tell(e, "You are no longer a Legend of your side.")


static func _announce(w, text: String) -> void:
	w._emit("event", {"text": text, "global": true})


## Whether an adventurer answers the event in its zone (loyal ones more).
static func answers(w, e) -> bool:
	if w.event.is_empty() or zone_of(w) != w.map.name or e.level < ANSWER_LEVEL:
		return false
	if w._group_of(e) == "":
		return false
	# Decided once per event and adventurer, by loyalty, the same each time.
	var roll: int = absi(hash("%d|%d" % [e.id, int(w.event["ends"])])) % 100
	return roll < int(30 + e.loyal * 60)


# --- Phase H2: the Relic and the Caravan --------------------------------------

const RELIC_TICKS := 40 * 60 * 20
const RELIC_DIG_HITS := 8
const RELIC_POINTS := 200
const RELIC_REPUTATION := 60
const RELIC_SQUAD := 3
## Where each side brings the Relic: just outside one of its towns.
const RELIC_HOMES := {"concord": "thornhold", "host": "cinderfall"}
## Areas the Relic may be buried in: open country of the Mainland.
const RELIC_AREAS: Array[String] = ["gull_coast", "barrow_hills", "sunken_fields", "greyrock_pass", "rimewood",
	"frozen_shore", "the_marches", "ashen_dunes"]
const CARAVAN_TICKS := 25 * 60 * 20
const CARAVAN_POINTS := 150
const CARAVAN_REPUTATION := 40
const ESCORT := 3
const AMBUSH := 4
## Being within this many tiles of the caravan counts as taking part.
const CARAVAN_NEAR := 8


## Every zone an event has a part in now (its zone, a Relic carrier's, a
## squad's): none of them runs in outline (docs/SPEED.md S7).
static func zones_of(w) -> Array:
	var out: Array = []
	if w.event.is_empty():
		return out
	for z in [zone_of(w), str(w.event.get("zone", "")), str(w.event.get("carrier_zone", "")), str(w.event.get("squad_zone", ""))]:
		if z != "" and not out.has(z):
			out.append(z)
	return out


## The zone an event is happening in right now.
static func zone_of(w) -> String:
	if w.event.is_empty():
		return ""
	match str(w.event["kind"]):
		"relic":
			var c = carrier(w)
			return c.zone if c != null and c.kind == "player" else str(w.event["zone"])
		"caravan":
			return str(w.event["zone"])
	return str(w.event.get("zone", ""))


## Where an adventurer answering the event heads in its zone.
static func point(w) -> Vector2i:
	match str(w.event.get("kind", "")):
		"border":
			var r: Rect2i = rect_of(w)
			return r.position + r.size / 2
		"relic":
			var c = carrier(w)
			if c != null:
				return c.pos
			return Vector2i(int(w.event["at"][0]), int(w.event["at"][1]))
		"caravan":
			var cv = caravan(w)
			if cv != null:
				return cv.pos
	return Vector2i(-1, -1)


## Whom an adventurer answering the event should strike, if anyone: the
## Relic's carrier of the other side, or the enemy's caravan.
static func target_for(w, e):
	match str(w.event.get("kind", "")):
		"relic":
			var c = carrier(w)
			if c != null and c != e and w._can_harm(e, c) and w.enemies(e, c):
				return c
		"caravan":
			var cv = caravan(w)
			if cv != null and w.enemies(e, cv):
				return cv
	return null


static func carrier(w):
	if w.event.is_empty() or str(w.event["kind"]) != "relic" or int(w.event["carrier"]) < 0:
		return null
	var id: int = int(w.event["carrier"])
	if w.player != null and w.player.id == id:
		return w.player
	var z: String = str(w.event["carrier_zone"])
	return w.zones[z]["entities"].get(id) if w.zones.has(z) else null


static func caravan(w):
	if w.event.is_empty() or str(w.event["kind"]) != "caravan":
		return null
	var z: String = str(w.event["zone"])
	return w.zones[z]["entities"].get(int(w.event["caravan"])) if w.zones.has(z) else null


static func start_relic(w) -> bool:
	var areas: Array = []
	for a in RELIC_AREAS:
		if w.zones.has(a):
			areas.append(a)
	if areas.is_empty():
		return false
	var zone: String = areas[Dice.between(w.rng, 0, areas.size() - 1)]
	var current: String = w.map.name
	w._use_zone(zone)
	var at: Vector2i = w._field_tile(w.rng)
	var title: String = w.map.title
	w._use_zone(current)
	w.event = {"kind": "relic", "zone": zone, "at": [at.x, at.y], "hits": RELIC_DIG_HITS, "carrier": -1, "carrier_zone": "",
		"ends": w.tick + RELIC_TICKS, "squad": [], "squad_zone": ""}
	var home: String = RELIC_HOMES.get(w.side_group(w.player.side), "thornhold") if w.player != null else "thornhold"
	_announce(w, "The Relic: something old lies buried in %s. Dig it up and carry it to %s." % [title, w.zones[home]["map"].town if w.zones.has(home) else "your town"])
	return true


## Digging at the Relic's mark with F (FACTIONS 7). True when it was a dig.
static func try_dig(w, e) -> bool:
	if w.event.is_empty() or str(w.event["kind"]) != "relic" or int(w.event["carrier"]) >= 0:
		return false
	if w.map.name != str(w.event["zone"]) or not w.is_character(e):
		return false
	var at := Vector2i(int(w.event["at"][0]), int(w.event["at"][1]))
	if e.pos != at and e.pos + e.heading != at:
		return false
	e.attack_at = w._due(e, w.GATHER_DELAY)
	w.event["hits"] = int(w.event["hits"]) - 1
	if int(w.event["hits"]) > 0:
		w._tell(e, "You dig... (%d more)" % int(w.event["hits"]))
		return true
	e.carrying = "relic"
	w.event["carrier"] = e.id
	w.event["carrier_zone"] = w.map.name
	var home: String = RELIC_HOMES.get(w.side_group(e.side), "")
	w._tell(e, "You have the Relic! Carry it to just outside %s. You cannot enter towns or go underground with it." % (w.zones[home]["map"].town if w.zones.has(home) else "a town of your side"))
	_announce(w, "The Relic has been dug up by %s." % e.display_name)
	# The other side sends a squad after the carrier.
	var templates: Array = ["ember_soldier"] if w.side_group(e.side) == "concord" else ["concord_soldier"]
	var squad: Array = []
	for i in range(RELIC_SQUAD):
		var spot: Vector2i = w._free_near(e.pos + Vector2i(6 - i * 6, 7))
		if spot.x < 0:
			continue
		var s = w.spawn_npc(templates[0], spot)
		s.threat[e.id] = 1000000
		s.target_id = e.id
		squad.append(s.id)
	w.event["squad"] = squad
	w.event["squad_zone"] = w.map.name
	return true


## The carrier fell: the Relic lies where it fell, one hit to pick it up.
static func drop_relic(w, e) -> void:
	e.carrying = ""
	if w.event.is_empty() or str(w.event["kind"]) != "relic":
		return
	w.event["carrier"] = -1
	w.event["zone"] = w.map.name
	w.event["at"] = [e.pos.x, e.pos.y]
	w.event["hits"] = 1
	_announce(w, "The Relic's carrier has fallen in %s; the Relic lies on the ground." % w.map.title)


## Where a side brings the Relic: the tile just outside its town's south gate.
## A walled city (Thornhold, docs/MAPS.md 8) is town from wall to wall: there
## it is where its city gate lets out onto the land round it.
static func relic_drop(w, group: String) -> Dictionary:
	var zone: String = RELIC_HOMES.get(group, "")
	if not w.zones.has(zone):
		return {}
	var m = w.zones[zone]["map"]
	for at in m.exits:
		if str(m.exits[at].get("kind", "")) == "city" and w.zones.has(str(m.exits[at]["to"])):
			return {"zone": str(m.exits[at]["to"]), "at": m.exits[at]["at"]}
	var r: Rect2i = m.safe_rect
	return {"zone": zone, "at": Vector2i(r.position.x + r.size.x / 2, r.end.y + 1)}


static func _relic_second(w) -> void:
	var ev: Dictionary = w.event
	var c = carrier(w)
	if c != null:
		var cz: String = c.zone if c.kind == "player" else str(ev["carrier_zone"])
		ev["carrier_zone"] = cz
		# The hunting squad follows the carrier from area to area.
		if str(ev["squad_zone"]) != cz and w.zones.has(cz):
			var moved: Array = []
			for id in ev["squad"]:
				var s = w.zones[str(ev["squad_zone"])]["entities"].get(int(id)) if w.zones.has(str(ev["squad_zone"])) else null
				if s != null and s.alive:
					w.move_to_zone(s, cz, c.pos + Vector2i(0, 8))
					moved.append(s.id)
			ev["squad"] = moved
			ev["squad_zone"] = cz
		for id in ev["squad"]:
			var s = w.zones[cz]["entities"].get(int(id))
			if s != null and s.alive:
				s.threat[c.id] = 1000000
		var drop: Dictionary = relic_drop(w, w.side_group(c.side))
		if not drop.is_empty() and cz == drop["zone"] and w.distance(c.pos, drop["at"]) <= 1:
			_announce(w, "The Relic is safe with %s!" % ("the Concord" if w.side_group(c.side) == "concord" else "the Host"))
			c.carrying = ""
			reward(w, c, RELIC_POINTS, RELIC_REPUTATION)
			_end(w)
			return
	if w.tick >= int(ev["ends"]):
		if c != null:
			c.carrying = ""
		_announce(w, "The Relic: it is lost again, for now.")
		_end(w)


## Removes what an event brought (squads, the caravan) and sets the next one.
static func _end(w) -> void:
	var ev: Dictionary = w.event
	var gone: Array = []
	gone.append_array(ev.get("squad", []))
	gone.append_array(ev.get("escort", []))
	gone.append_array(ev.get("ambush", []))
	if ev.has("caravan"):
		gone.append(ev["caravan"])
	for id in gone:
		# Where it is (S7c: a sleeping zone wakes to let it go).
		var z: String = w.zone_of(int(id))
		if not w.zones.has(z):
			continue
		var ents: Dictionary = w.bodies_of(z)
		var s = ents.get(int(id))
		if s != null and s.kind == "npc":
			if w.zones[z]["occupancy"].get(s.pos, -1) == s.id:
				w.zones[z]["occupancy"].erase(s.pos)
			w._watch(w.zones[z], s, -1)
			ents.erase(s.id)
			w.where.erase(s.id)
	w.event = {}
	w.next_event = w.tick + Dice.between(w.rng, EVERY_MIN, EVERY_MAX)


## The Caravan's two roads (FACTIONS 7): each side's supplies to a town of
## its own, guarded by its soldiers and waylaid by the other side's.
const CARAVAN_ROUTES := {
	# Thornhold is walled (docs/MAPS.md 8): the wagon crosses the moor to the
	# city gate into the High Square ("gate_into").
	"concord": {"from": "saltmere", "to": "thornhold_moor", "gate_into": "thornhold", "wagon": "caravan", "escort": "concord_soldier", "ambush": "ember_soldier",
		"words": "Concord supplies leave Saltmere for Thornhold"},
	"host": {"from": "cinderfall", "to": "cinder_coast", "wagon": "host_caravan", "escort": "ember_soldier", "ambush": "concord_soldier",
		"words": "the Host's supplies leave Cinderfall for the fort of Ashgate"},
}


static func _other(side: String) -> String:
	return "host" if side == "concord" else "concord"


static func start_caravan(w, side: String = "") -> bool:
	var sides: Array = []
	for s2 in CARAVAN_ROUTES:
		if w.zones.has(CARAVAN_ROUTES[s2]["from"]) and w.zones.has(CARAVAN_ROUTES[s2]["to"]):
			sides.append(s2)
	if sides.is_empty():
		return false
	if side == "" or not sides.has(side):
		side = sides[Dice.between(w.rng, 0, sides.size() - 1)]
	var route: Dictionary = CARAVAN_ROUTES[side]
	var current: String = w.map.name
	w._use_zone(route["from"])
	var exit_at: Vector2i = _caravan_exit(w, route["to"])
	var gate: Vector2i = _gate_toward(w, exit_at)
	var at: Vector2i = w._free_near(gate)
	var cv = w.spawn_npc(route["wagon"], at)
	cv.home = at
	var escort: Array = []
	for i in range(ESCORT):
		var s = w.spawn_npc(route["escort"], w._free_near(at + Vector2i(i - 1, 1)))
		s.guard_post = true
		s.home = cv.pos
		escort.append(s.id)
	# Ambushers wait halfway along the road to the edge.
	var mid: Vector2i = (gate + exit_at) / 2
	var ambush: Array = []
	for i in range(AMBUSH):
		var spot: Vector2i = w._free_near(mid + Vector2i(i * 2 - 3, 0))
		if spot.x < 0:
			continue
		var a = w.spawn_npc(route["ambush"], spot)
		a.guard_post = true
		a.home = spot
		ambush.append(a.id)
	w._use_zone(current)
	w.event = {"kind": "caravan", "side": side, "zone": route["from"], "caravan": cv.id, "escort": escort, "ambush": ambush,
		"ends": w.tick + CARAVAN_TICKS, "contrib": {}}
	_announce(w, "The Caravan: %s. Escort them, or ambush them on the road." % route["words"])
	return true


## The crossing from the zone in use to `to` nearest its centre.
static func _caravan_exit(w, to: String) -> Vector2i:
	var best := Vector2i(-1, -1)
	for at in w.map.exits:
		if str(w.map.exits[at]["to"]) == to and (best.x < 0 or w.distance(at, w.map.spawn) < w.distance(best, w.map.spawn)):
			best = at
	return best


## The town gate of the zone in use that faces `toward` (inside the wall).
static func _gate_toward(w, toward: Vector2i) -> Vector2i:
	var r: Rect2i = w.map.safe_rect
	var cx: int = r.position.x + r.size.x / 2
	var cy: int = r.position.y + r.size.y / 2
	var d: Vector2i = toward - Vector2i(cx, cy)
	if absi(d.y) >= absi(d.x):
		return Vector2i(cx, r.position.y + 1) if d.y < 0 else Vector2i(cx, r.end.y - 2)
	return Vector2i(r.position.x + 1, cy) if d.x < 0 else Vector2i(r.end.x - 2, cy)


static func _caravan_second(w) -> void:
	var ev: Dictionary = w.event
	var side: String = str(ev.get("side", "concord"))
	var route: Dictionary = CARAVAN_ROUTES[side]
	var cv = caravan(w)
	if cv == null or not cv.alive:
		_end_caravan(w, _other(side))
		return
	var zone: String = str(ev["zone"])
	var current: String = w.map.name
	w._use_zone(zone)
	# Who takes part: characters near it, by side.
	for id in w.entities:
		var e = w.entities[id]
		if w.is_character(e) and e.alive and w.distance(e.pos, cv.pos) <= CARAVAN_NEAR and w._group_of(e) != "":
			ev["contrib"][str(e.id)] = int(ev["contrib"].get(str(e.id), 0)) + 1
	# It rolls on, slower the more it is hurt.
	var share: float = float(cv.hp) / float(maxi(1, cv.max_hp))
	if Dice.unit(w.rng) < 0.4 + 0.6 * share:
		cv.move_at = 0
		if zone == route["from"]:
			var exit_at: Vector2i = _caravan_exit(w, route["to"])
			if Towns.steps_to(w, cv.pos, exit_at) >= 0 and Towns.steps_to(w, cv.pos, exit_at) <= 1:
				var to: Vector2i = w.map.exits[exit_at]["at"]
				var moved: Array = [cv]
				for id in ev["escort"]:
					var s = w.entities.get(int(id))
					if s != null and s.alive:
						moved.append(s)
				for m in moved:
					w.move_to_zone(m, route["to"], to)
				ev["zone"] = route["to"]
				# The gate it makes for is settled on arrival, facing the way in.
				w._use_zone(route["to"])
				var g: Vector2i = _gate_toward(w, to)
				# A walled city's gate is its exit on this side.
				if route.has("gate_into"):
					g = _caravan_exit(w, route["gate_into"])
					ev["walled"] = true
				ev["gate"] = [g.x, g.y]
				w._use_zone(current)
				return
			_escort_makes_way(w, cv, exit_at, ev)
			Towns.walk_to(w, cv, exit_at)
		else:
			# To a walled city's gate: there, it has arrived.
			if ev.get("walled", false):
				var city_gate := Vector2i(int(ev["gate"][0]), int(ev["gate"][1]))
				if w.distance(cv.pos, city_gate) <= 1:
					w._use_zone(current)
					_end_caravan(w, side)
					return
				_escort_makes_way(w, cv, city_gate, ev)
				Towns.walk_to(w, cv, city_gate)
				for id in ev["escort"]:
					var s = w.entities.get(int(id))
					if s != null:
						s.home = cv.pos
				w._use_zone(current)
				if w.tick >= int(ev["ends"]):
					_end_caravan(w, "")
				return
			# Into the town by the gate facing the way it came: the road to
			# the gate first (routes over the whole area), then in.
			var r: Rect2i = w.map.safe_rect
			var gate: Vector2i = Vector2i(int(ev["gate"][0]), int(ev["gate"][1])) if ev.has("gate") else _gate_toward(w, cv.pos)
			var outward: Vector2i = gate - (r.position + r.size / 2)
			var step_out := Vector2i(signi(outward.x), signi(outward.y)) if absi(outward.x) != absi(outward.y) else Vector2i(0, signi(outward.y))
			var outside: Vector2i = gate + step_out * 4
			if w.distance(cv.pos, gate) <= 1:
				w._use_zone(current)
				_end_caravan(w, side)
				return
			# Make for the spot outside the gate while further than it, then in.
			var way_to: Vector2i = outside if w.distance(cv.pos, gate) > w.distance(outside, gate) else gate
			_escort_makes_way(w, cv, way_to, ev)
			Towns.walk_to(w, cv, way_to)
	for id in ev["escort"]:
		var s = w.entities.get(int(id))
		if s != null:
			s.home = cv.pos
	w._use_zone(current)
	if w.tick >= int(ev["ends"]):
		_end_caravan(w, "")


## The escort goes ahead of a blocked wagon (TWEAKS R6: nobody swaps places):
## an escort beside the wagon and nearer the goal takes a step toward the goal
## itself, clearing the tile; the wagon follows on its next try.
static func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func _escort_makes_way(w, cv, goal: Vector2i, ev: Dictionary) -> void:
	if cv.blocked_ticks < 2:
		return
	for id in ev["escort"]:
		var s = w.entities.get(int(id))
		if s == null or not s.alive or w.distance(s.pos, cv.pos) > 1 or _manhattan(s.pos, goal) >= _manhattan(cv.pos, goal):
			continue
		s.move_at = 0
		if Steer.toward(w, s, goal, w.distance(s.pos, goal) + 6, true):
			return


static func _end_caravan(w, winner: String) -> void:
	var ev: Dictionary = w.event
	var side: String = str(ev.get("side", "concord"))
	var cv = caravan(w)
	var share: float = float(cv.hp) / float(maxi(1, cv.max_hp)) if cv != null and cv.alive else 0.0
	if winner == side:
		var route: Dictionary = CARAVAN_ROUTES[side]
		_announce(w, "The Caravan reaches %s." % w.zones[str(route.get("gate_into", route["to"]))]["map"].town)
	elif winner != "":
		_announce(w, "The Caravan has been plundered on the road!")
	else:
		_announce(w, "The Caravan turns back; the road is quiet again.")
	if winner != "":
		var scale: float = share if winner == side else 1.0
		for key in ev["contrib"]:
			var e = _find(w, int(key))
			if e == null or w._group_of(e) != winner:
				continue
			reward(w, e, int(round(CARAVAN_POINTS * scale)), int(ceil(CARAVAN_REPUTATION * scale)))
	_end(w)


static func _find(w, id: int):
	if w.player != null and w.player.id == id:
		return w.player
	return w.body_by_id(id)

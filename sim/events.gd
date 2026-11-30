extends RefCounted
## Faction events (docs/FACTIONS.md 7), Phase H1: a world clock starts one
## event about every 20-30 minutes of play, one at a time. H1 has the
## Border; the Relic and the Caravan come in H2. Static and node-free.

const Data = preload("res://sim/data.gd")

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
		w.next_event = w.tick + w.rng.randi_range(EVERY_MIN, EVERY_MAX)
	if w.event.is_empty():
		if w.tick >= w.next_event:
			start(w, "border")
		return
	match str(w.event["kind"]):
		"border":
			_border_second(w)


## Starts an event now (the clock does it; tests call it directly).
static func start(w, kind: String) -> bool:
	if not w.event.is_empty():
		return false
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
		if g == "":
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
	for id in ev["squad"]:
		var s = z["entities"].get(int(id))
		if s != null:
			if z["occupancy"].get(s.pos, -1) == s.id:
				z["occupancy"].erase(s.pos)
			z["entities"].erase(s.id)
	w.event = {}
	w.next_event = w.tick + w.rng.randi_range(EVERY_MIN, EVERY_MAX)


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
	if w.event.is_empty() or str(w.event["zone"]) != w.map.name or e.level < ANSWER_LEVEL:
		return false
	if w._group_of(e) == "":
		return false
	# Decided once per event and adventurer, by loyalty, the same each time.
	var roll: int = absi(hash("%d|%d" % [e.id, int(w.event["ends"])])) % 100
	return roll < int(30 + e.loyal * 60)

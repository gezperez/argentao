extends RefCounted
## An adventurer's mind lives in sim/ai/ (docs/AI.md A4): the reasoner
## scores the tables of sim/ai/profiles.gd and runs sim/ai/actions/. Kept
## here: the townsfolk's routine and SPEAK_EVERY (World.speak reads it).
## Static and node-free; `w` is the world, `e` the agent, always in the zone
## in use.

const Data = preload("res://sim/data.gd")
const Reasoner = preload("res://sim/ai/reasoner.gd")

## Ticks between two things one adventurer says.
const SPEAK_EVERY := 20 * 20


static func think(w, e) -> void:
	Reasoner.think(w, e)


# --- townsfolk (P3) ----------------------------------------------------------

## A townsperson's routine: pick an errand, walk there, stay a while, next.
static func townsfolk(w, e) -> void:
	if e.errand == "":
		_next_errand(w, e)
		return
	if e.wait_until > 0:
		if w.tick >= e.wait_until:
			w.unbook(e)
			e.wait_until = 0
			e.errand = ""
			e.errands_done += 1
		return
	var arrived := false
	if e.booked >= 0:
		arrived = w.walk_queue(e)
	else:
		w.walk_to(e, e.goal)
		# A bench or the fountain taken by someone else: next to it will do.
		arrived = e.pos == e.goal or (w.distance(e.pos, e.goal) <= 1 and w.occupancy.has(e.goal))
	if arrived:
		var stay: Array = Data.ERRANDS[e.errand]["stay"]
		e.wait_until = w.tick + w.rng.randi_range(int(stay[0]), int(stay[1])) * 20
		e.activity = "wait"
		if w.rng.randf() < 0.15:
			w.speak(e, "town")
	elif e.blocked_ticks > 10 * 20:
		# Given up on it: something else instead.
		w.unbook(e)
		e.errand = ""
		e.blocked_ticks = 0


static func _next_errand(w, e) -> void:
	var spots: Dictionary = w.town_spots()
	if spots.is_empty():
		return
	var weights := {}
	for kind in Data.ERRANDS:
		var spot = spots.get(kind)
		if spot == null or (typeof(spot) == TYPE_ARRAY and spot.is_empty()):
			continue
		weights[kind] = int(Data.ERRANDS[kind]["weight"])
	if weights.is_empty():
		return
	var total := 0
	for k in weights:
		total += int(weights[k])
	var roll: int = w.rng.randi_range(1, total)
	var kind := ""
	for k in weights:
		roll -= int(weights[k])
		if roll <= 0:
			kind = k
			break
	e.activity = "walk"
	e.blocked_ticks = 0
	var spot = spots[kind]
	if typeof(spot) == TYPE_DICTIONARY:
		w.book(e, kind)
		e.goal = spot["tile"]
	elif typeof(spot) == TYPE_ARRAY:
		e.errand = kind
		e.goal = spot[w.rng.randi_range(0, spot.size() - 1)]
	else:
		e.errand = kind
		# Around the fountain, not on top of each other.
		e.goal = spot + w.DIRS[w.rng.randi_range(0, 3)] * w.rng.randi_range(1, 2)
		if w.map.is_blocked(e.goal) or not w.map.is_safe(e.goal):
			e.goal = spot

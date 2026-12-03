extends RefCounted
## A townsperson's day (docs/AI.md A6; the old Brain.townsfolk): pick an
## errand, walk there, stay a while, then the next. The steps of that list
## are read from the errand fields World already saves (errand, wait_until),
## not kept in e.mind: townsfolk are saved without a mind, and a loaded town
## must go on exactly as it would have.
##   no errand               pick (and nothing more this tick)
##   waiting (wait_until)    stay, then the errand is done
##   otherwise               walk there; arrived, the stay starts

const Data = preload("res://sim/data.gd")
const R = preload("res://sim/ai/act.gd")
const Towns = preload("res://sim/towns.gd")
const Dice = preload("res://sim/dice.gd")

const ACTIVITY := "walk"
## Blocked this long on the way, it gives the errand up.
const GIVE_UP_TICKS := 10 * 20


static func tick(w, e, t) -> int:
	if e.errand == "":
		_pick(w, e)
		return R.RUNNING
	if e.wait_until > 0:
		if w.tick >= e.wait_until:
			Towns.unbook(w, e)
			e.wait_until = 0
			e.errand = ""
			e.errands_done += 1
		return R.RUNNING
	var arrived := false
	if e.booked >= 0:
		arrived = Towns.walk_queue(w, e)
	else:
		Towns.walk_to(w, e, e.goal)
		# A bench or the fountain taken by someone else: next to it will do.
		arrived = e.pos == e.goal or (w.distance(e.pos, e.goal) <= 1 and w.occupancy.has(e.goal))
	if arrived:
		var stay: Array = Data.ERRANDS[e.errand]["stay"]
		e.wait_until = w.tick + Dice.between(w.rng, int(stay[0]), int(stay[1])) * 20
		e.activity = "wait"
		if Dice.unit(w.rng) < 0.15:
			w.speak(e, "town")
	elif e.blocked_ticks > GIVE_UP_TICKS:
		# Given up on it: something else instead.
		Towns.unbook(w, e)
		e.errand = ""
		e.blocked_ticks = 0
	return R.RUNNING


## The next errand, by weight among the town's spots, dice and all (the
## old Brain._next_errand).
static func _pick(w, e) -> void:
	var spots: Dictionary = Towns.town_spots(w)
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
	var roll: int = Dice.between(w.rng, 1, total)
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
		Towns.book(w, e, kind)
		e.goal = spot["tile"]
	elif typeof(spot) == TYPE_ARRAY:
		e.errand = kind
		e.goal = spot[Dice.between(w.rng, 0, spot.size() - 1)]
	else:
		e.errand = kind
		# Around the fountain, not on top of each other.
		e.goal = spot + w.DIRS[Dice.between(w.rng, 0, 3)] * Dice.between(w.rng, 1, 2)
		if w.map.is_blocked(e.goal) or not w.map.is_safe(e.goal):
			e.goal = spot

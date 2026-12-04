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
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "walk"
## Blocked this long on the way, it gives the errand up.
const GIVE_UP_TICKS := 10 * 20


static func tick(w, e, t) -> int:
	if not Recorder.on or Recorder.acting or not Recorder.act_wanted(e):
		return _tick(w, e)
	# Recorded for the C++ port (docs/ENGINE.md E6f): the town's answers come back as reactions.
	var dice_before: int = w.rng.state
	var before: String = Recorder.act_body(w, e)
	Recorder.act_start()
	var result: int = _tick(w, e)
	Recorder.act_line("errand", w, dice_before, before, e, result)
	return result


static func _walk_value(e, ok: bool) -> String:
	return "%d/%d/%d/%d/%d/%d" % [1 if ok else 0, e.pos.x, e.pos.y, e.heading.x, e.heading.y, e.blocked_ticks]


static func _tick(w, e) -> int:
	if e.errand == "":
		_pick(w, e)
		return R.RUNNING
	if e.wait_until > 0:
		if w.tick >= e.wait_until:
			Towns.unbook(w, e)
			if Recorder.acting:
				Recorder.act_call(w, "unbook", [], "", w.rng.state)
			e.wait_until = 0
			e.errand = ""
			e.errands_done += 1
		return R.RUNNING
	var arrived := false
	if e.booked >= 0:
		var b: int = w.rng.state
		arrived = Towns.walk_queue(w, e)
		if Recorder.acting:
			Recorder.act_call(w, "qwalk", [], _walk_value(e, arrived), b)
	else:
		var b: int = w.rng.state
		Towns.walk_to(w, e, e.goal)
		if Recorder.acting:
			Recorder.act_call(w, "swalk", [e.goal.x, e.goal.y], _walk_value(e, false), b)
		# A bench or the fountain taken by someone else: next to it will do.
		arrived = e.pos == e.goal
		if not arrived and w.distance(e.pos, e.goal) <= 1:
			arrived = w.occupancy.has(e.goal)
			if Recorder.acting:
				Recorder.act_ask(w, "occupied", [e.goal.x, e.goal.y], "1" if arrived else "0")
	if arrived:
		var stay: Array = Data.ERRANDS[e.errand]["stay"]
		e.wait_until = w.tick + Dice.between(w.rng, int(stay[0]), int(stay[1])) * 20
		e.activity = "wait"
		if Dice.unit(w.rng) < 0.15:
			var b: int = w.rng.state
			w.speak(e, "town")
			if Recorder.acting:
				Recorder.act_call(w, "say", ["town"], "", b)
	elif e.blocked_ticks > GIVE_UP_TICKS:
		# Given up on it: something else instead.
		Towns.unbook(w, e)
		if Recorder.acting:
			Recorder.act_call(w, "unbook", [], "", w.rng.state)
		e.errand = ""
		e.blocked_ticks = 0
	return R.RUNNING


## The next errand, by weight among the town's spots, dice and all (the
## old Brain._next_errand).
static func _pick(w, e) -> void:
	var spots: Dictionary = Towns.town_spots(w)
	if Recorder.acting:
		var listed := PackedStringArray()
		for kind in Data.ERRANDS:
			var sp = spots.get(kind)
			if sp == null or (typeof(sp) == TYPE_ARRAY and sp.is_empty()):
				continue
			if typeof(sp) == TYPE_DICTIONARY:
				listed.append("%s/D/%d/%d" % [kind, sp["tile"].x, sp["tile"].y])
			elif typeof(sp) == TYPE_ARRAY:
				var cells := PackedStringArray()
				for c in sp:
					cells.append("%d/%d" % [c.x, c.y])
				listed.append("%s/A/%d/%s" % [kind, sp.size(), "/".join(cells)])
			else:
				listed.append("%s/P/%d/%d" % [kind, sp.x, sp.y])
		Recorder.act_ask(w, "town_spots", [], "-" if listed.is_empty() else "+".join(listed))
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
		if Recorder.acting:
			Recorder.act_call(w, "book", [kind], "", w.rng.state)
		e.goal = spot["tile"]
	elif typeof(spot) == TYPE_ARRAY:
		e.errand = kind
		e.goal = spot[Dice.between(w.rng, 0, spot.size() - 1)]
	else:
		e.errand = kind
		# Around the fountain, not on top of each other.
		e.goal = spot + w.DIRS[Dice.between(w.rng, 0, 3)] * Dice.between(w.rng, 1, 2)
		var fine: bool = not (w.map.is_blocked(e.goal) or not w.map.is_safe(e.goal))
		if Recorder.acting:
			Recorder.act_ask(w, "goal_ok", [e.goal.x, e.goal.y], "1" if fine else "0")
		if not fine:
			e.goal = spot

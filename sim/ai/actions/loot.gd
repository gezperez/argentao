extends RefCounted
## To the pile at e.loot_at and pick it up (the old Brain._loot).

const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "loot"


static func tick(w, e, m: Dictionary) -> int:
	if not w.ground.has(e.loot_at):
		return R.DONE
	if e.pos == e.loot_at:
		var was_bag: bool = w.ground[e.loot_at].get("bag", false)
		if w.try_pickup(e) and was_bag:
			w.speak(e, "loot_bag")
		return R.DONE
	R.step_toward(w, e, e.loot_at, true)
	return R.RUNNING

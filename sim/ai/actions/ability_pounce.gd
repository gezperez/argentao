extends RefCounted
## A pounce (World._pounce): spends the turn when it pounced.

const Recorder = preload("res://sim/recorder.gd")


static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	var ok: bool
	if Recorder.turning:
		Recorder.turn_mark(w, e, t)
		var before: int = w.rng.state
		ok = w._pounce(e, t, sp)
		Recorder.turn_react("pounce", [e.id, 1 if ok else 0], before, w.rng.state)
		if not ok:
			Recorder.turn_unmark()
	else:
		ok = w._pounce(e, t, sp)
	if ok:
		e.ability_ready[ability] = w.tick + int(sp["cooldown"])
		return true
	return false

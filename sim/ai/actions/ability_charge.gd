extends RefCounted
## A charge (World._charge): spends the turn when it charged.

static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	if w._charge(e, t, sp):
		e.ability_ready[ability] = w.tick + int(sp["cooldown"])
		return true
	return false

extends RefCounted
## A pounce (World._pounce): spends the turn when it pounced.

static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	if w._pounce(e, t, sp):
		e.ability_ready[ability] = w.tick + int(sp["cooldown"])
		return true
	return false

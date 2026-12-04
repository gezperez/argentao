extends RefCounted
## Fury: under half health, once a life. Never spends the turn.

const Recorder = preload("res://sim/recorder.gd")


static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	if e.hp * 2 < e.max_hp and not w.has_effect(e, "fury"):
		if Recorder.turning:
			var before: int = w.rng.state
			w.apply_effect(e, "fury", int(sp["ticks"]))
			Recorder.turn_react("apply", [e.id, "fury", int(sp["ticks"])], before, w.rng.state)
		else:
			w.apply_effect(e, "fury", int(sp["ticks"]))
		# Once per life.
		e.ability_ready[ability] = 1 << 40
		w._emit("ability", {"mine": w.player != null and e.target_id == w.player.id, "mine_id": e.target_id, "pos": e.pos, "ability": ability, "text": "The %s flies into a fury!" % e.display_name})
	return false

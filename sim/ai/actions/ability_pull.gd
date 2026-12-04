extends RefCounted
## A pull (a siren's song): draws a target in range and sight toward it.

const Recorder = preload("res://sim/recorder.gd")


static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	if w.distance(e.pos, t.pos) > 1 and w.distance(e.pos, t.pos) <= int(sp["range"]) and Recorder.turn_los(w.has_los(e.pos, t.pos)):
		if Recorder.turning:
			Recorder.turn_mark(w, e, t)
			var before: int = w.rng.state
			w._pull(t, e.pos, int(sp["pull"]))
			Recorder.turn_react("pull", [t.id, e.pos.x, e.pos.y, int(sp["pull"])], before, w.rng.state)
			before = w.rng.state
			w.apply_effect(t, sp["effect"], int(sp["ticks"]), 0, e)
			Recorder.turn_react("apply", [t.id, sp["effect"], int(sp["ticks"]), 0, e.id], before, w.rng.state)
		else:
			w._pull(t, e.pos, int(sp["pull"]))
			w.apply_effect(t, sp["effect"], int(sp["ticks"]), 0, e)
		e.ability_ready[ability] = w.tick + int(sp["cooldown"])
		w._emit("ability", {"mine": w.player != null and e.target_id == w.player.id, "mine_id": e.target_id, "pos": e.pos, "ability": ability, "text": "The %s sings, and you walk toward her..." % e.display_name})
		return true
	return false

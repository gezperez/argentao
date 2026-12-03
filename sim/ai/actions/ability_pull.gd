extends RefCounted
## A pull (a siren's song): draws a target in range and sight toward it.

static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	if w.distance(e.pos, t.pos) > 1 and w.distance(e.pos, t.pos) <= int(sp["range"]) and w.has_los(e.pos, t.pos):
		w._pull(t, e.pos, int(sp["pull"]))
		w.apply_effect(t, sp["effect"], int(sp["ticks"]), 0, e)
		e.ability_ready[ability] = w.tick + int(sp["cooldown"])
		w._emit("ability", {"mine": w.player != null and e.target_id == w.player.id, "mine_id": e.target_id, "pos": e.pos, "ability": ability, "text": "The %s sings, and you walk toward her..." % e.display_name})
		return true
	return false

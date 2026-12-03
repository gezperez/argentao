extends RefCounted
## Fury: under half health, once a life. Never spends the turn.

static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	if e.hp * 2 < e.max_hp and not w.has_effect(e, "fury"):
		w.apply_effect(e, "fury", int(sp["ticks"]))
		# Once per life.
		e.ability_ready[ability] = 1 << 40
		w._emit("ability", {"mine": w.player != null and e.target_id == w.player.id, "mine_id": e.target_id, "pos": e.pos, "ability": ability, "text": "The %s flies into a fury!" % e.display_name})
	return false

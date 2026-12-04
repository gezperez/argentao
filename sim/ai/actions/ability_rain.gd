extends RefCounted
## A strike from the sky: marks the ground round a target in range and
## sight; it falls later (ability_hold.gd).

const Recorder = preload("res://sim/recorder.gd")


static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	if w.distance(e.pos, t.pos) <= int(sp["range"]) and Recorder.turn_los(w.has_los(e.pos, t.pos)):
		e.rain = {"ability": ability, "at": w.tick + int(sp["warn"]), "centre": t.pos}
		e.ability_ready[ability] = w.tick + int(sp["cooldown"])
		w._emit("ability", {"mine": w.player != null and e.target_id == w.player.id, "mine_id": e.target_id, "pos": e.pos, "ability": ability, "centre": t.pos, "radius": int(sp["radius"]),
			"text": "The %s calls down %s!" % [e.display_name, str(sp["name"]).to_lower()]})
		return true
	return false

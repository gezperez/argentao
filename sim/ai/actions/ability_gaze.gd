extends RefCounted
## A gaze: fixes its eyes on a target in range and sight; it lands later
## (ability_hold.gd).

const Recorder = preload("res://sim/recorder.gd")


static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	var far: int = w.distance(e.pos, t.pos)
	if far <= int(sp["range"]) and Recorder.turn_los(w.has_los(e.pos, t.pos)):
		e.gaze = {"ability": ability, "at": w.tick + int(sp["warn"])}
		e.ability_ready[ability] = w.tick + int(sp["cooldown"])
		w._emit("ability", {"mine": w.player != null and e.target_id == w.player.id, "mine_id": e.target_id, "pos": e.pos, "ability": ability, "text": "The %s fixes its eyes on you!" % e.display_name})
		return true
	return false

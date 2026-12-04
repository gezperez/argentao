extends RefCounted
## A rally: its family near gets the effect. Never spends the turn.

const Recorder = preload("res://sim/recorder.gd")
const Senses = preload("res://sim/ai/senses.gd")


static func use(w, e, t, ability: String, sp: Dictionary) -> bool:
	var rallied := 0
	var crew: Array = []
	Senses.near(w, e.pos, int(sp["range"]), Senses.SOLDIERS | Senses.CREATURES | Senses.FOLK, crew)
	crew.sort_custom(func(a, b): return a.id < b.id)
	var allies: Array = []
	for ally in crew:
		if ally != e and ally.family == e.family:
			allies.append(ally.id)
	Recorder.turn_rally(allies)
	for ally in crew:
		if ally != e and ally.family == e.family:
			var before: int = w.rng.state
			w.apply_effect(ally, sp["effect"], int(sp["ticks"]))
			Recorder.turn_react("apply", [ally.id, sp["effect"], int(sp["ticks"])], before, w.rng.state)
			rallied += 1
	if rallied > 0:
		e.ability_ready[ability] = w.tick + int(sp["cooldown"])
		w._emit("ability", {"mine": w.player != null and e.target_id == w.player.id, "mine_id": e.target_id, "pos": e.pos, "ability": ability, "text": "The %s rallies the crew!" % e.display_name})
	return false

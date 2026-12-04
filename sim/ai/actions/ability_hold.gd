extends RefCounted
## A strike from the sky or a gaze being gathered (the top of the old
## World._use_abilities): hold it, then let it land. Always spends the turn.

const Recorder = preload("res://sim/recorder.gd")
const Data = preload("res://sim/data.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "ability"


static func tick(w, e, t) -> int:
	if not e.rain.is_empty():
		if w.tick < int(e.rain["at"]):
			return R.RUNNING
		var before: int = w.rng.state
		w._rain_falls(e)
		Recorder.turn_react("rain_falls", [e.id], before, w.rng.state)
		return R.RUNNING
	if w.tick < int(e.gaze["at"]):
		return R.RUNNING
	var sp: Dictionary = Data.CREATURE_SPELLS[e.gaze["ability"]]
	e.gaze = {}
	if t.alive and w.distance(e.pos, t.pos) <= int(sp["range"]) and Recorder.turn_los(w.has_los(e.pos, t.pos)):
		var before: int = w.rng.state
		w.apply_effect(t, sp["effect"], int(sp["ticks"]), 0, e)
		Recorder.turn_react("apply", [t.id, sp["effect"], int(sp["ticks"]), 0, e.id], before, w.rng.state)
	return R.RUNNING

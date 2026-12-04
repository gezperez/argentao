extends RefCounted
## To the pile at e.loot_at and pick it up (the old Brain._loot).

const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "loot"


static func tick(w, e, m: Dictionary) -> int:
	if Recorder.acting:
		Recorder.act_ask(w, "loot_ground", [], "-" if not w.ground.has(e.loot_at) else ("b" if w.ground[e.loot_at].get("bag", false) else "p"))
	if not w.ground.has(e.loot_at):
		return R.DONE
	if e.pos == e.loot_at:
		var was_bag: bool = w.ground[e.loot_at].get("bag", false)
		var b: int = w.rng.state
		var got: bool = w.try_pickup(e)
		if Recorder.acting:
			Recorder.act_call(w, "pickup", [], "1" if got else "0", b)
		if got and was_bag:
			b = w.rng.state
			w.speak(e, "loot_bag")
			if Recorder.acting:
				Recorder.act_call(w, "say", ["loot_bag"], "", b)
		return R.DONE
	R.step_toward(w, e, e.loot_at, true)
	return R.RUNNING

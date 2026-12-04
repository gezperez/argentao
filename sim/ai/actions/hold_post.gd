extends RefCounted
## A soldier posted somewhere (an event's squad) goes back to its post.

const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "post"


static func tick(w, e, t) -> int:
	if Recorder.turning:
		Recorder.turn_mark(w, e, t)
		var before: int = w.rng.state
		Steer.toward(w, e, e.home, 20, true)
		Recorder.turn_react("steer", [e.id, e.home.x, e.home.y, 20, 1], before, w.rng.state)
		return R.RUNNING
	Steer.toward(w, e, e.home, 20, true)
	return R.RUNNING

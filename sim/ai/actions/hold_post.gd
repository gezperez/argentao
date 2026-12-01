extends RefCounted
## A soldier posted somewhere (an event's squad) goes back to its post.

const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "post"


static func tick(w, e, t) -> int:
	Steer.toward(w, e, e.home, 20, true)
	return R.RUNNING

extends RefCounted
## Nothing to do: a townsperson in a place with no town stands still.

const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "idle"


static func tick(w, e, t) -> int:
	return R.RUNNING

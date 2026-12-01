extends RefCounted
## Stands still (meditating, if it sat down).

const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "rest"


static func tick(w, e, m: Dictionary) -> int:
	return R.RUNNING

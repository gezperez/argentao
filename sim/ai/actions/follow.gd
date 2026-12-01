extends RefCounted
## After its party's leader; DONE when there is none (the old "follow" arm
## of Brain._act).

const Inputs = preload("res://sim/ai/inputs.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "follow"


static func tick(w, e, m: Dictionary) -> int:
	var leader = Inputs.leader(w, e)
	if leader == null:
		return R.DONE
	R.step_toward(w, e, leader.pos)
	return R.RUNNING

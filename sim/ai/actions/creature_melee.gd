extends RefCounted
## A blow at the target beside it, when it holds one of the target's melee
## tokens; without one it waits. Either way the turn is spent.

const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "melee"


static func tick(w, e, t) -> int:
	var d: Vector2i = t.pos - e.pos
	e.flank_until = -1
	e.heading = d
	# Hold one of the target's melee tokens to strike; without one, wait a
	# moment (it may well pick someone else at its next decision).
	if w._take_token(e, t, "melee"):
		w.try_attack(e)
	return R.RUNNING

extends RefCounted
## To its place behind the team's leader (docs/AI.md T1). DONE when it has
## no place (not a follower any more).

const Group = preload("res://sim/ai/group.gd")
const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "follow"
## How far a search for the way to its place may look.
const SEARCH := 20


static func tick(w, e, m: Dictionary) -> int:
	var at: Vector2i = Group.slot(w, e)
	if at.x < 0:
		return R.DONE
	if e.pos != at:
		Steer.toward(w, e, at, SEARCH, true)
	return R.RUNNING

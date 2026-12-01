extends RefCounted
## Back to its hunting ground (the old Brain._return).

const Profiles = preload("res://sim/ai/profiles.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "return"


static func tick(w, e, m: Dictionary) -> int:
	# Home out of reach (walled off, crowded): it makes camp where it is.
	# Three failed searches in a row (about 7 seconds) make it give up.
	if w.distance(e.pos, e.home) <= Profiles.ROAM_RADIUS / 2 or e.path_fails >= 3:
		if e.path_fails >= 3:
			e.home = e.pos
		e.path_fails = 0
		e.blocked_ticks = 0
		return R.DONE
	R.step_toward(w, e, e.home, true)
	return R.RUNNING

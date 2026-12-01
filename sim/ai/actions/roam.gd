extends RefCounted
## Now and then a step in a random direction, never beyond ROAM_RADIUS of
## home (the old Brain._roam).

const Profiles = preload("res://sim/ai/profiles.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "roam"


static func tick(w, e, m: Dictionary) -> int:
	if w.tick < e.move_at or w.rng.randf() > 0.05:
		return R.RUNNING
	var dir = w.DIRS[w.rng.randi_range(0, 3)]
	if w.distance(e.pos + dir, e.home) <= Profiles.ROAM_RADIUS:
		w.try_move(e, dir)
	return R.RUNNING

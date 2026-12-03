extends RefCounted
## Now and then a step in a random direction, never beyond ROAM_RADIUS of
## home (the old Brain._roam).

const Profiles = preload("res://sim/ai/profiles.gd")
const R = preload("res://sim/ai/act.gd")
const Dice = preload("res://sim/dice.gd")

const ACTIVITY := "roam"


static func tick(w, e, m: Dictionary) -> int:
	# 5% a tick, over the ticks this zone step covers (docs/SPEED.md S5).
	if w.tick < e.move_at or Dice.unit(w.rng) > w.per_step(0.05):
		return R.RUNNING
	var dir = w.DIRS[Dice.between(w.rng, 0, 3)]
	if w.distance(e.pos + dir, e.home) <= Profiles.ROAM_RADIUS:
		w.try_move(e, dir)
	return R.RUNNING

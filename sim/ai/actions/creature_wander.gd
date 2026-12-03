extends RefCounted
## Now and then a step near home: beasts and soldiers, ready to move, 3% a
## tick (the old _ai's rule, dice and all; A3's once-a-second rule is only
## for dormant ones).

const R = preload("res://sim/ai/act.gd")
const Dice = preload("res://sim/dice.gd")

const ACTIVITY := "wander"


static func tick(w, e, t) -> int:
	if (e.hostile or e.faction != "") and w.tick >= e.move_at and Dice.unit(w.rng) < w.per_step(0.03):
		var wander: Vector2i = w.DIRS[Dice.between(w.rng, 0, 3)]
		if w.distance(e.pos + wander, e.home) <= w.WANDER_RADIUS:
			w.try_move(e, wander)
	return R.RUNNING

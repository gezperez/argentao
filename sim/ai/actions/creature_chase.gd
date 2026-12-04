extends RefCounted
## After the target. A moment's wait at a diagonal before stepping round
## (without it a creature mirrors every sidestep and nobody gets past it),
## started only when it could move.

const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "chase"


static func tick(w, e, t) -> int:
	if w.tick < e.move_at:
		return R.RUNNING
	var d: Vector2i = t.pos - e.pos
	if absi(d.x) == 1 and absi(d.y) == 1:
		if e.flank_until < 0:
			e.flank_until = w.tick + e.move_delay
		if w.tick < e.flank_until:
			return R.RUNNING
	e.flank_until = -1
	if Recorder.turning:
		Recorder.turn_mark(w, e, t)
		var before: int = w.rng.state
		Steer.toward(w, e, t.pos, e.aggro_range + 4)
		Recorder.turn_react("steer", [e.id, t.pos.x, t.pos.y, e.aggro_range + 4, 0], before, w.rng.state)
		return R.RUNNING
	Steer.toward(w, e, t.pos, e.aggro_range + 4)
	return R.RUNNING

extends RefCounted
## Now and then a step in a random direction, never beyond ROAM_RADIUS of
## home (the old Brain._roam).

const Profiles = preload("res://sim/ai/profiles.gd")
const R = preload("res://sim/ai/act.gd")
const Dice = preload("res://sim/dice.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "roam"


static func tick(w, e, m: Dictionary) -> int:
	# 5% a tick, over the ticks this zone step covers (docs/SPEED.md S5).
	if w.tick < e.move_at:
		return R.RUNNING
	var roll: float = Dice.unit(w.rng)
	var step: float = w.per_step(0.05)
	if Recorder.acting:
		Recorder.act_ask(w, "per_step", [], str(Recorder._bits(step)))
	if roll > step:
		return R.RUNNING
	var dir = w.DIRS[Dice.between(w.rng, 0, 3)]
	if w.distance(e.pos + dir, e.home) <= Profiles.ROAM_RADIUS:
		var b: int = w.rng.state
		var ok: bool = w.try_move(e, dir)
		if Recorder.acting:
			Recorder.act_call(w, "move", [e.id, dir.x, dir.y], "%d/%d/%d/%d/%d" % [1 if ok else 0, e.pos.x, e.pos.y, e.heading.x, e.heading.y], b)
	return R.RUNNING

extends RefCounted
## Archers and casters strike from where they stand: only a cast with a
## ranged token spends the turn; otherwise SKIP, and it moves this tick.

const Data = preload("res://sim/data.gd")
const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "cast"


static func tick(w, e, t) -> int:
	var ranged_id: String = Data.NPCS[e.template].get("casts", "")
	var d: Vector2i = t.pos - e.pos
	if not w._take_token(e, t, "ranged"):
		return R.SKIP
	var before: int = w.rng.state
	var cast_ok: bool = w.try_cast(e, ranged_id, t.pos)
	Recorder.turn_react("cast", [e.id, ranged_id, t.pos.x, t.pos.y, 1 if cast_ok else 0], before, w.rng.state)
	if cast_ok:
		e.heading = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		e.move_at = maxi(e.move_at, w._due(e, e.move_delay))
		return R.RUNNING
	return R.SKIP

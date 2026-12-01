extends RefCounted
## Archers and casters strike from where they stand: only a cast with a
## ranged token spends the turn; otherwise SKIP, and it moves this tick.

const Data = preload("res://sim/data.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "cast"


static func tick(w, e, t) -> int:
	var ranged_id: String = Data.NPCS[e.template].get("casts", "")
	var d: Vector2i = t.pos - e.pos
	if w._take_token(e, t, "ranged") and w.try_cast(e, ranged_id, t.pos):
		e.heading = Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		e.move_at = maxi(e.move_at, w._due(e, e.move_delay))
		return R.RUNNING
	return R.SKIP

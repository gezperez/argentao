extends RefCounted
## Told to wait (docs/FIXES.md F3): back to the tile where it was told
## (e.mind["hold_at"]), and stands there. DONE when there is no such tile.

const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "hold"
## How far a search for the way back may look.
const SEARCH := 20


static func tick(w, e, m: Dictionary) -> int:
	var at = m.get("hold_at")
	if at == null:
		return R.DONE
	var spot := Vector2i(int(at[0]), int(at[1]))
	if w.distance(e.pos, spot) > 1:
		Steer.toward(w, e, spot, SEARCH, true)
	return R.RUNNING

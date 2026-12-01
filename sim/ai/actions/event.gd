extends RefCounted
## Taking part in a faction event (Phase H, the old Brain._event): the
## enemy's carrier or caravan in reach is handed over to fight; otherwise
## it goes where it happens (into the Border's crossing, to the Relic's
## mark, beside the caravan).

const Events = preload("res://sim/events.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "event"


static func tick(w, e, m: Dictionary) -> int:
	var t = Events.target_for(w, e)
	if t != null and w.distance(e.pos, t.pos) <= Profiles.HUNT_RADIUS:
		e.target_id = t.id
		m["next"] = "fight"
		return R.HANDOVER
	if str(w.event.get("kind", "")) == "border":
		var r: Rect2i = Events.rect_of(w)
		if not r.has_point(e.pos):
			R.step_toward(w, e, r.position + r.size / 2, true)
		return R.RUNNING
	var goal: Vector2i = Events.point(w)
	if goal.x >= 0 and w.distance(e.pos, goal) > 2:
		R.step_toward(w, e, goal)
	return R.RUNNING

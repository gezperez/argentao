extends RefCounted
## The trip (the old Brain._town): queue at the merchant, trade, bank the
## surplus, then hand over to return_home. A task list in A4b.

const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "town"


static func tick(w, e, m: Dictionary) -> int:
	if e.errand == "":
		m["next"] = "return_home"
		return R.HANDOVER
	if e.wait_until > 0:
		if w.tick < e.wait_until:
			return R.RUNNING
		e.wait_until = 0
		w.unbook(e)
		e.errands_done += 1
		if e.errand == "merchant" and e.gold > (9000 if e.rich else 800) and w.town_spots().has("banker"):
			w.book(e, "banker")
			return R.RUNNING
		e.errand = ""
		m["next"] = "return_home"
		return R.HANDOVER
	if w.walk_queue(e):
		var spot: Dictionary = w.town_spots()[e.errand]
		var folk = w.entities.get(spot["folk"])
		if folk != null:
			e.heading = folk.pos - e.pos
		if e.errand == "merchant":
			w.adventurer_shop(e)
			w.speak(e, "shop")
		elif e.errand == "banker":
			w.adventurer_bank(e)
		e.wait_until = w.tick + 2 * 20
	return R.RUNNING

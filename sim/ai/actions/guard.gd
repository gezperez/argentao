extends RefCounted
## After the player died (T4): to the bag and stand by it for a minute,
## fighting what comes (defend and keep_fighting rank above this), then to
## the nearest safe ground of the zone to wait. The team's "guard" record
## (Group.leader_died) ends when the player is up again here.

const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "guard"


static func tick(w, e, m: Dictionary) -> int:
	var g = w.groups.get(e.group)
	if g == null or not g.has("guard"):
		return R.DONE
	var guard: Dictionary = g["guard"]
	var spot := Vector2i(int(guard["at"][0]), int(guard["at"][1]))
	if w.tick >= int(guard["until"]):
		spot = Vector2i(int(guard["safe"][0]), int(guard["safe"][1]))
	if w.distance(e.pos, spot) > 2:
		Steer.toward(w, e, spot, mini(w.distance(e.pos, spot) + 6, 40), false)
	return R.RUNNING

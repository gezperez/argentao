extends RefCounted
## Logging out (P4, PEOPLE 7.6; the old Brain._logging_out), called by the
## reasoner's pre-check, not by an option. Its session is over: never
## mid-fight; in town it goes at once; near a town it walks in first; in the
## field it stands still for ten seconds (attacked, it fights and starts
## again). True while it is busy leaving; it sets e.activity to "leaving" or
## "logout" itself.

const Sessions = preload("res://sim/sessions.gd")
const Senses = preload("res://sim/ai/senses.gd")
const Group = preload("res://sim/ai/group.gd")
const Towns = preload("res://sim/towns.gd")


static func run(w, e) -> bool:
	if not Senses.foes_on(w, e).is_empty():
		e.logout_at = -1
		return false
	var t = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if t != null and t.alive and e.activity == "fight" and w.distance(e.pos, t.pos) <= 6:
		return false
	if e.activity == "town" and e.errand != "":
		return false
	e.target_id = -1
	# Its session is over: it leaves its team, saying so (docs/AI.md T1).
	if e.group >= 0:
		Group.leave(w, e, "session")
	if w.map.is_safe(e.pos) or (e.logout_at >= 0 and w.tick >= e.logout_at):
		w.log_out(e)
		return true
	if e.logout_at < 0 and w.map.town != "" and not w.enemy_town(e):
		var steps: int = Towns.steps_to(w, e.pos, w.map.spawn)
		if steps >= 0 and steps <= 25:
			e.activity = "leaving"
			Towns.walk_to(w, e, w.map.spawn)
			return true
	if e.logout_at < 0:
		e.logout_at = w.tick + Sessions.LOGOUT_TICKS
	e.activity = "logout"
	return true

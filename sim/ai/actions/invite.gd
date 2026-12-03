extends RefCounted
## Asking someone to team up (docs/AI.md T3), once: e.mind["invitee"] was
## set when the option won. Another adventurer answers at once by the same
## rule you meet (Group.willing); the player gets an invitation to accept
## with Y, when free to see it.

const Data = preload("res://sim/data.gd")
const Group = preload("res://sim/ai/group.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "invite"


static func tick(w, e, m: Dictionary) -> int:
	var them = w.entities.get(int(m.get("invitee", -1)))
	m.erase("invitee")
	if them == null or not them.alive or e.group >= 0:
		return R.FAILED
	if them.kind == "player":
		# Only when the player is free to see it: no question open, five
		# calm seconds, room in its team, no other invitation waiting.
		if not w.question(them).is_empty() or w.tick - them.last_fight < Group.INVITE_CALM or not them.invite.is_empty():
			return _try_soon(w, m, them)
		var g = w.groups.get(them.group)
		if g != null and g["members"].size() >= Data.TEAM_MAX:
			return _try_soon(w, m, them)
		w.speak(e, "team_ask")
		them.invite = {"from": e.id, "until": w.tick + Group.INVITE_TICKS}
		return R.DONE
	w.speak(e, "team_ask")
	var answer: Dictionary = Group.willing(w, e, them)
	if float(answer["score"]) < Data.TEAM_ACCEPT:
		w.speak(them, "team_no_" + str(answer["reason"]))
		return R.DONE
	if them.group >= 0:
		Group.join(w, them.group, e)
	else:
		Group.form(w, e, them)
	w.speak(them, "team_yes")
	return R.DONE


## The player could not see an invitation now (docs/FIXES.md F6): not
## counted as asked; it may try again in 20 seconds (400 ticks).
static func _try_soon(w, m: Dictionary, them) -> int:
	m["asked_at"] = w.tick - Group.ASK_EVERY_TICKS + 400
	if not m.has("asked"):
		m["asked"] = {}
	m["asked"][str(them.id)] = w.tick - Group.ASK_AGAIN_TICKS + 400
	return R.FAILED

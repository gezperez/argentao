extends RefCounted
## Asking someone to team up (docs/AI.md T3), once: e.mind["invitee"] was
## set when the option won. Another adventurer answers at once by the same
## rule you meet (Group.willing); the player gets an invitation to accept
## with Y, when free to see it.

const Data = preload("res://sim/data.gd")
const Group = preload("res://sim/ai/group.gd")
const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "invite"


static func tick(w, e, m: Dictionary) -> int:
	var them = w.entities.get(int(m.get("invitee", -1)))
	m.erase("invitee")
	if Recorder.acting:
		var g0 = w.groups.get(them.group) if them != null else null
		Recorder.act_ask(w, "invitee", [], "-" if them == null else "%s/%d/%d/%d/%d/%d/%d" % [them.kind, 1 if them.alive else 0, them.last_fight,
			1 if them.kind == "player" and not w.question(them).is_empty() else 0, 1 if not them.invite.is_empty() else 0,
			them.group, -1 if g0 == null else g0["members"].size()])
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
		_say(w, e, "team_ask")
		them.invite = {"from": e.id, "until": w.tick + Group.INVITE_TICKS}
		if Recorder.acting:
			Recorder.act_call(w, "set_invite", [them.id, e.id, w.tick + Group.INVITE_TICKS], "", w.rng.state)
		return R.DONE
	_say(w, e, "team_ask")
	var answer: Dictionary = Group.willing(w, e, them)
	if Recorder.acting:
		Recorder.act_ask(w, "willing", [], "%d/%s" % [Recorder._bits(float(answer["score"])), str(answer["reason"])])
	if float(answer["score"]) < Data.TEAM_ACCEPT:
		_say(w, them, "team_no_" + str(answer["reason"]))
		return R.DONE
	var b: int = w.rng.state
	if them.group >= 0:
		Group.join(w, them.group, e)
		if Recorder.acting:
			Recorder.act_call(w, "join", [them.group, e.id], "", b)
	else:
		var gid: int = Group.form(w, e, them)
		if Recorder.acting:
			Recorder.act_call(w, "form", [e.id, them.id], str(gid), b)
	_say(w, them, "team_yes")
	return R.DONE


static func _say(w, who, situation: String) -> void:
	var b: int = w.rng.state
	w.speak(who, situation)
	if Recorder.acting:
		Recorder.act_call(w, "say", [who.id, situation], "", b)


static func _try_soon(w, m: Dictionary, them) -> int:
	m["asked_at"] = w.tick - Group.ASK_EVERY_TICKS + 400
	if not m.has("asked"):
		m["asked"] = {}
	m["asked"][str(them.id)] = w.tick - Group.ASK_AGAIN_TICKS + 400
	return R.FAILED

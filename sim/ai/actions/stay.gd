extends RefCounted
## A follower near its leader with nothing else to do stands still
## (docs/FIXES.md F2): roaming would walk it off and team_follow back.
## DONE when it has no leader here or the leader is three tiles or more
## away, so it decides again next tick and team_follow wins.

const Group = preload("res://sim/ai/group.gd")
const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "stay"


static func tick(w, e, m: Dictionary) -> int:
	var leader = Group.leader_of(w, e)
	if Recorder.acting:
		Recorder.act_ask(w, "leader", [], "-" if leader == null or w.zone_of(leader.id) != w.map.name else "%d/%d/%d" % [leader.pos.x, leader.pos.y, leader.moved_tick])
	if leader == null or w.zone_of(leader.id) != w.map.name or w.distance(e.pos, leader.pos) >= 3:
		return R.DONE
	return R.RUNNING

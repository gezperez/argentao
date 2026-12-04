extends RefCounted
## After the team's leader (docs/FIXES.md F2). There are no places: three
## tiles or more away it walks straight toward the leader (never onto it);
## within two it does not move. It keeps going while the leader is on the
## move (moved in the last 10 ticks), so a follower trailing a walking
## leader does not decide again at every step; then DONE. DONE too with no
## leader here. (File name and ACTIVITY kept from T1: saves and the
## profile need no change.)

const Group = preload("res://sim/ai/group.gd")
const Steer = preload("res://sim/ai/steer.gd")
const R = preload("res://sim/ai/act.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "follow"
## How far a search for the way to the leader may look.
const SEARCH := 20
## Within this many tiles of the leader it stands still.
const NEAR := 2
## The leader counts as on the move this long after its last step.
const MOVING_TICKS := 10


static func tick(w, e, m: Dictionary) -> int:
	var leader = Group.leader_of(w, e)
	if Recorder.acting:
		Recorder.act_ask(w, "leader", [], "-" if leader == null or w.zone_of(leader.id) != w.map.name else "%d/%d/%d" % [leader.pos.x, leader.pos.y, leader.moved_tick])
	if leader == null or w.zone_of(leader.id) != w.map.name:
		return R.DONE
	if w.distance(e.pos, leader.pos) > NEAR:
		Steer.toward(w, e, leader.pos, SEARCH, false)
		return R.RUNNING
	return R.RUNNING if w.tick - leader.moved_tick < MOVING_TICKS else R.DONE

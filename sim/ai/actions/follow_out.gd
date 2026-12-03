extends RefCounted
## After a leader who went into another zone (docs/AI.md T1): to the
## nearest exit there, or the first one on the way when the leader is
## further on, then across. Adventurers cannot sail: a leader reached only
## by sea is not followed (FAILED). The plan writes this as a task list; it
## is one step repeated, so it is an action.

const Group = preload("res://sim/ai/group.gd")
const Steer = preload("res://sim/ai/steer.gd")
const Quests = preload("res://sim/quests.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "cross"


static func tick(w, e, m: Dictionary) -> int:
	var leader = Group.leader_of(w, e)
	if leader == null:
		return R.DONE
	var there: String = w.zone_of(leader.id)
	if there == "" or there == w.map.name:
		return R.DONE
	var exit := Vector2i(-1, -1)
	for at in w.map.exits:
		if str(w.map.exits[at].get("kind", "gate")) == "dock":
			continue
		if str(w.map.exits[at]["to"]) == there and (exit.x < 0 or _closer(w, e, at, exit)):
			exit = at
	if exit.x < 0:
		exit = Quests.way_toward(w, there, e.pos)
		if exit.x < 0 or not w.map.exits.has(exit) or str(w.map.exits[exit].get("kind", "gate")) == "dock":
			return R.FAILED
	# Beside the exit, across; exit tiles themselves are never stepped on.
	if w.distance(e.pos, exit) <= 1:
		var info: Dictionary = w.map.exits[exit]
		w.move_to_zone(e, str(info["to"]), info["at"])
		return R.DONE
	Steer.toward(w, e, exit, mini(w.distance(e.pos, exit) + 6, 60), false)
	return R.RUNNING


static func _closer(w, e, a: Vector2i, b: Vector2i) -> bool:
	var da: int = w.distance(e.pos, a)
	var db: int = w.distance(e.pos, b)
	return da < db or (da == db and (a.y < b.y or (a.y == b.y and a.x < b.x)))

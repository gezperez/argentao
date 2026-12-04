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
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "cross"


static func tick(w, e, m: Dictionary) -> int:
	var leader = Group.leader_of(w, e)
	var there: String = w.zone_of(leader.id) if leader != null else ""
	if Recorder.acting:
		Recorder.act_ask(w, "leader_zone", [], "-" if leader == null else "%s+%s" % [there, w.map.name])
	if leader == null:
		return R.DONE
	if there == "" or there == w.map.name:
		return R.DONE
	var exit := Vector2i(-1, -1)
	var listed := PackedStringArray()
	for at in w.map.exits:
		if str(w.map.exits[at].get("kind", "gate")) == "dock":
			continue
		if str(w.map.exits[at]["to"]) == there:
			listed.append("%d/%d" % [at.x, at.y])
		if str(w.map.exits[at]["to"]) == there and (exit.x < 0 or _closer(w, e, at, exit)):
			exit = at
	if Recorder.acting:
		Recorder.act_ask(w, "exits_to", [there], "-" if listed.is_empty() else "+".join(listed))
	if exit.x < 0:
		exit = Quests.way_toward(w, there, e.pos)
		var fine: bool = not (exit.x < 0 or not w.map.exits.has(exit) or str(w.map.exits[exit].get("kind", "gate")) == "dock")
		if Recorder.acting:
			Recorder.act_ask(w, "way_toward", [there], "%d/%d/%d" % [exit.x, exit.y, 1 if fine else 0])
		if not fine:
			return R.FAILED
	# Beside the exit, across; exit tiles themselves are never stepped on.
	if w.distance(e.pos, exit) <= 1:
		var info: Dictionary = w.map.exits[exit]
		var b: int = w.rng.state
		w.move_to_zone(e, str(info["to"]), info["at"])
		if Recorder.acting:
			Recorder.act_call(w, "move_zone", [exit.x, exit.y], "%d/%d" % [e.pos.x, e.pos.y], b)
		return R.DONE
	Steer.toward(w, e, exit, mini(w.distance(e.pos, exit) + 6, 60), false)
	return R.RUNNING


static func _closer(w, e, a: Vector2i, b: Vector2i) -> bool:
	var da: int = w.distance(e.pos, a)
	var db: int = w.distance(e.pos, b)
	return da < db or (da == db and (a.y < b.y or (a.y == b.y and a.x < b.x)))

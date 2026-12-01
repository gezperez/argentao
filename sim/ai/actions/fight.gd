extends RefCounted
## Close in and strike, or keep at range and shoot or cast (the old
## Brain._fight and _attack_spell). DONE when the target is gone. Out of
## sight it searches where it last saw it (AI A4b, memory).

const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Steer = preload("res://sim/ai/steer.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const R = preload("res://sim/ai/act.gd")
const Group = preload("res://sim/ai/group.gd")
const Memory = preload("res://sim/ai/memory.gd")

const ACTIVITY := "fight"


static func tick(w, e, m: Dictionary) -> int:
	var t = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if t == null or not t.alive:
		m.erase("last_seen")
		return R.DONE
	var d: Vector2i = t.pos - e.pos
	var far: int = w.distance(e.pos, t.pos)
	var beside: bool = absi(d.x) + absi(d.y) == 1
	# Memory (AI A4b): where it last saw its target. Out of sight and reach,
	# it goes there, and gives the target up on arriving or after a while.
	var seen: bool = beside or w.has_los(e.pos, t.pos)
	if seen:
		m["last_seen"] = [t.pos.x, t.pos.y, w.tick, t.id]
	else:
		var ls = m.get("last_seen")
		if ls != null and int(ls[3]) == t.id:
			var spot := Vector2i(int(ls[0]), int(ls[1]))
			if e.pos == spot or w.tick - int(ls[2]) > Memory.SEARCH_TICKS:
				m.erase("last_seen")
				e.target_id = -1
				return R.FAILED
			R.step_toward(w, e, spot, true)
			return R.RUNNING
	# A back member in a team (T4) keeps a front teammate between itself and
	# the target: archers and casters stand further off than the nearest
	# front one; a back blade waits until a front one is beside the target.
	var front_d: int = Group.front_distance(w, e, t)
	if Combat.is_ranged(e):
		if front_d >= 0 and far <= front_d and e.move_cd == 0 and Steer.keep_range(w, e, t.pos, front_d + 1, 7):
			return R.RUNNING
		# Step back from what reaches it; cornered, shoot point-blank.
		if far < 2 and e.move_cd == 0 and Steer.away(w, e, t.pos):
			return R.RUNNING
		if far <= 7 and seen:
			w.try_shoot(e, t.pos)
		else:
			R.step_toward(w, e, t.pos)
		return R.RUNNING
	var spell: String = attack_spell(w, e)
	if spell != "" and e.mana >= int(Data.SPELLS[spell]["mana"]):
		if front_d >= 0 and far <= front_d and e.move_cd == 0 and Steer.keep_range(w, e, t.pos, front_d + 1, int(Data.SPELLS[spell]["range"])):
			return R.RUNNING
		if far < Profiles.KEEP_AWAY - 1 and e.move_cd == 0 and Steer.away(w, e, t.pos):
			return R.RUNNING
		if far <= int(Data.SPELLS[spell]["range"]) and seen:
			w.try_cast(e, spell, t.pos)
		else:
			R.step_toward(w, e, t.pos)
		return R.RUNNING
	if beside:
		e.heading = d
		w.try_attack(e)
	elif front_d > 1 and far - 1 <= front_d:
		# Not ahead of the front: it waits for a front teammate to close.
		pass
	else:
		R.step_toward(w, e, t.pos)
	return R.RUNNING


## The strongest attack spell it may cast.
static func attack_spell(w, e) -> String:
	var best := ""
	for id in w.spells_of(e):
		var sp: Dictionary = Data.SPELLS[id]
		if sp.has("range") and e.level >= int(sp.get("level", 1)):
			if best == "" or int(sp["max"]) > int(Data.SPELLS[best]["max"]):
				best = id
	return best

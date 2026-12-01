extends RefCounted
## Close in and strike, or keep at range and shoot or cast (the old
## Brain._fight and _attack_spell). DONE when the target is gone.

const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Steer = preload("res://sim/ai/steer.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const R = preload("res://sim/ai/act.gd")

const ACTIVITY := "fight"


static func tick(w, e, m: Dictionary) -> int:
	var t = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if t == null or not t.alive:
		return R.DONE
	var d: Vector2i = t.pos - e.pos
	var far: int = w.distance(e.pos, t.pos)
	if Combat.is_ranged(e):
		# Step back from what reaches it; cornered, shoot point-blank.
		if far < 2 and e.move_cd == 0 and Steer.away(w, e, t.pos):
			return R.RUNNING
		if far <= 7 and w.has_los(e.pos, t.pos):
			w.try_shoot(e, t.pos)
		else:
			R.step_toward(w, e, t.pos)
		return R.RUNNING
	var spell: String = attack_spell(w, e)
	if spell != "" and e.mana >= int(Data.SPELLS[spell]["mana"]):
		if far < Profiles.KEEP_AWAY - 1 and e.move_cd == 0 and Steer.away(w, e, t.pos):
			return R.RUNNING
		if far <= int(Data.SPELLS[spell]["range"]) and w.has_los(e.pos, t.pos):
			w.try_cast(e, spell, t.pos)
		else:
			R.step_toward(w, e, t.pos)
		return R.RUNNING
	if absi(d.x) + absi(d.y) == 1:
		e.heading = d
		w.try_attack(e)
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

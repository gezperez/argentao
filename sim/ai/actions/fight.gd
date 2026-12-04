extends RefCounted
## Hot path (docs/SPEED.md S4): type bodies as Entity and locals by kind;
## typed property access is about 15% faster. (Godot sets the "untyped
## declaration" warning per project, not per file.)
## Close in and strike, or keep at range and shoot or cast (the old
## Brain._fight and _attack_spell). DONE when the target is gone. Out of
## sight it searches where it last saw it (AI A4b, memory).

const Data = preload("res://sim/data.gd")
## Bodies, typed in the hot paths (docs/SPEED.md S4).
const Entity = preload("res://sim/entity.gd")
const Combat = preload("res://sim/combat.gd")
const Steer = preload("res://sim/ai/steer.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const R = preload("res://sim/ai/act.gd")
const Group = preload("res://sim/ai/group.gd")
const Memory = preload("res://sim/ai/memory.gd")
const Recorder = preload("res://sim/recorder.gd")

const ACTIVITY := "fight"
## How often a fighter not beside its target looks whether it is in sight.
const SIGHT_EVERY := 4


static func tick(w, e: Entity, m: Dictionary) -> int:
	var rec: bool = Recorder.acting
	var t: Entity = w.entities.get(e.target_id) if e.target_id >= 0 else null
	if rec:
		Recorder.act_ask(w, "fight_target", [], "-" if t == null or not t.alive else "%d/%d/%d" % [t.id, t.pos.x, t.pos.y])
	if t == null or not t.alive:
		m.erase("last_seen")
		return R.DONE
	var d: Vector2i = t.pos - e.pos
	var far: int = w.distance(e.pos, t.pos)
	var beside: bool = absi(d.x) + absi(d.y) == 1
	# Memory (AI A4b): where it last saw its target. Out of sight and reach,
	# it goes there, and gives the target up at once on arriving or after a
	# while. Sight is looked at every 4 ticks, or at once for a new target
	# (FIXES P4).
	var seen: bool = beside
	var looked: bool = beside
	if not beside:
		if (w.ztick + e.id) % SIGHT_EVERY == 0 or e.fight_seen_id != t.id:
			e.fight_seen = w.has_los(e.pos, t.pos)
			if rec:
				Recorder.act_ask(w, "los", [], "1" if e.fight_seen else "0")
			e.fight_seen_id = t.id
			looked = true
		seen = e.fight_seen
	# Only a real look notes where the target is: between looks it does not
	# see through a wall the target has just stepped behind.
	if seen and looked:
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
	if rec:
		Recorder.act_ask(w, "front_d", [], str(front_d))
	var ranged: bool = Combat.is_ranged(e)
	if rec:
		Recorder.act_ask(w, "ranged", [], "1" if ranged else "0")
	if ranged:
		if front_d >= 0 and far <= front_d and w.tick >= e.move_at and Steer.keep_range(w, e, t.pos, front_d + 1, 7):
			return R.RUNNING
		# Step back from what reaches it; cornered, shoot point-blank.
		if far < 2 and w.tick >= e.move_at and Steer.away(w, e, t.pos):
			return R.RUNNING
		if far <= 7 and seen:
			var b: int = w.rng.state
			var ok: bool = w.try_shoot(e, t.pos)
			if rec:
				Recorder.act_call(w, "shoot", [t.pos.x, t.pos.y], "%d/%d/%d" % [1 if ok else 0, e.heading.x, e.heading.y], b)
		else:
			R.step_toward(w, e, t.pos)
		return R.RUNNING
	var spell: String = _remembered_spell(w, e)
	var cost := 0
	var reach := 0
	var range_ := 0
	if spell != "":
		cost = Combat.spell_cost(e, Data.SPELLS[spell])
		range_ = int(Data.SPELLS[spell].get("range", 0))
		reach = Combat.reach(e, range_)
	if rec:
		Recorder.act_ask(w, "spell", [], "-" if spell == "" else "%s/%d/%d/%d" % [spell, cost, range_, reach])
	if spell != "" and e.mana >= cost:
		if front_d >= 0 and far <= front_d and w.tick >= e.move_at and Steer.keep_range(w, e, t.pos, front_d + 1, range_):
			return R.RUNNING
		if far < Profiles.KEEP_AWAY - 1 and w.tick >= e.move_at and Steer.away(w, e, t.pos):
			return R.RUNNING
		if far <= reach and seen:
			var opener: String = _opener(w, e, t, far)
			if rec:
				Recorder.act_ask(w, "opener", [], opener if opener != "" else "-")
			var b: int = w.rng.state
			var ok: bool = false
			if opener != "":
				ok = w.try_cast(e, opener, t.pos)
				if rec:
					Recorder.act_call(w, "cast", [opener, t.pos.x, t.pos.y], "%d/%d/%d" % [1 if ok else 0, e.heading.x, e.heading.y], b)
			if opener == "" or not ok:
				b = w.rng.state
				ok = w.try_cast(e, spell, t.pos)
				if rec:
					Recorder.act_call(w, "cast", [spell, t.pos.x, t.pos.y], "%d/%d/%d" % [1 if ok else 0, e.heading.x, e.heading.y], b)
		else:
			R.step_toward(w, e, t.pos)
		return R.RUNNING
	if beside:
		e.heading = d
		var b: int = w.rng.state
		w.try_attack(e)
		if rec:
			Recorder.act_call(w, "attack", [], "1/%d/%d" % [e.heading.x, e.heading.y], b)
	elif front_d > 1 and far - 1 <= front_d:
		# Not ahead of the front: it waits for a front teammate to close.
		pass
	else:
		R.step_toward(w, e, t.pos)
	return R.RUNNING


## A spell to open with, when it knows one: a ward on itself when the fight
## starts (SPELLS S2), an area spell when three foes or more stand within
## its radius of the target (S2), Snare on a target running away, Bind on a
## character that could cast now (S1). "" otherwise.
static func _opener(w, e, t, far: int) -> String:
	for id in w.spells_of(e):
		var sp: Dictionary = Data.SPELLS[id]
		var kind: String = str(sp.get("kind", ""))
		if not (kind in ["ward", "aura"]) or sp.has("sta") or not _can_cast(w, e, id, far):
			continue
		# Not again while what it gives still runs.
		var gives: String = str(sp.get("effect", sp["effects"][0][0] if sp.has("effects") else ""))
		if gives != "" and e.effects.has(gives):
			continue
		if sp.has("next_blow") and not e.next_blow.is_empty():
			continue
		return id
	for id in w.spells_of(e):
		var sp: Dictionary = Data.SPELLS[id]
		if sp.get("kind", "") == "bolt" and sp.get("own_cooldown", false) and _can_cast(w, e, id, far):
			return id
	for id in w.spells_of(e):
		var sp: Dictionary = Data.SPELLS[id]
		if sp.get("kind", "") == "area" and _can_cast(w, e, id, far) and _foes_near(w, e, t.pos, int(sp["radius"])) >= 3:
			return id
	if t.activity == "flee" and not t.effects.has("rooted") and _can_cast(w, e, "snare", far):
		return "snare"
	if (t.kind == "player" or t.kind == "adventurer") and t.max_mana > 0 and w.tick >= t.cast_at \
			and not t.effects.has("paralysed") and not t.effects.has("steadied") and _can_cast(w, e, "bind", far):
		return "bind"
	return ""


## Whether it knows `id`, meets its gate, can pay, reaches (for a spell with
## a range) and is off the shared cooldown.
static func _can_cast(w, e, id: String, far: int) -> bool:
	var sp: Dictionary = Data.SPELLS[id]
	var ready: bool = w.tick >= int(e.spell_ready.get(id, 0)) if sp.get("own_cooldown", false) else w.tick >= e.cast_at
	return w.knows(e, id) and Combat.meets_gate(e, id) and e.mana >= Combat.spell_cost(e, sp) \
		and (not sp.has("range") or far <= Combat.reach(e, int(sp["range"]))) and ready


## How many it would turn on stand within `radius` of `at`.
static func _foes_near(w, e, at: Vector2i, radius: int) -> int:
	var n := 0
	for id in w.entities:
		var c = w.entities[id]
		if c != e and c.alive and w.distance(c.pos, at) <= radius and w._can_harm(e, c) and not w.friend(e, c):
			n += 1
	return n


## Its attack spell, worked out only for those with mana and only when its
## level or learned spells changed (FIXES P4): attack_spell builds a list
## every call.
static func _remembered_spell(w, e) -> String:
	if e.max_mana <= 0:
		return ""
	# Its Magic too: gates are Magic since SPELLS S0.
	var key: int = e.level * 100 + e.learned.size() + int(e.skills.get("magic", 0)) * 10000
	if key != e.fight_spell_key:
		e.fight_spell = attack_spell(w, e)
		e.fight_spell_key = key
	return e.fight_spell


## The strongest attack spell it may cast.
static func attack_spell(w, e) -> String:
	var best := ""
	for id in w.spells_of(e):
		var sp: Dictionary = Data.SPELLS[id]
		# Bolts on a cooldown of their own (Cataclysm) are openers, not the
		# spell it keeps casting (SPELLS S5).
		if sp.get("kind", "") == "bolt" and not sp.get("own_cooldown", false) and Combat.meets_gate(e, id):
			if best == "" or int(sp["max"]) > int(Data.SPELLS[best]["max"]):
				best = id
	return best

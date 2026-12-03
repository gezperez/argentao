extends RefCounted
## An adventurer's reflexes (docs/AI.md A4): every tick, before any decision
## and in the middle of a fight. Potions first, then one spell (H1-H3).
## Never preload sim/world.gd here.

const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")
const Senses = preload("res://sim/ai/senses.gd")
const Profiles = preload("res://sim/ai/profiles.gd")
const Group = preload("res://sim/ai/group.gd")
const Dice = preload("res://sim/dice.gd")

## How often a caster looks for a friend to heal or cure (FIXES P5).
const FRIEND_EVERY := 4


## Potions with the same item cooldown as yours.
static func drink(w, e) -> void:
	if w.tick < e.item_at:
		return
	if e.hp < e.max_hp * Profiles.DRINK_AT and int(e.inventory.get("red_potion", 0)) > 0:
		w.use_item(e, "red_potion")
		if int(e.inventory.get("red_potion", 0)) == 0:
			w.speak(e, "out_of_potions")
	elif e.max_mana > 0 and e.mana < e.max_mana * Profiles.MANA_DRINK_AT and int(e.inventory.get("blue_potion", 0)) > 0:
		w.use_item(e, "blue_potion")


# --- spells as reflexes (docs/AI.md H1-H3) -----------------------------------

## Like drinking a potion, every tick and in the middle of a fight: at most
## one cast a tick, itself first, then a friend. Dice only when a friend in
## need was found (the loyalty roll).
static func spells(w, e) -> void:
	if e.max_mana > 0:
		if w.tick < e.cast_at:
			return
		if _mana_self(w, e):
			return
		if _revive_reflex(w, e):
			return
		# A friend in need is looked for every 4 ticks (FIXES P5); itself, at
		# once.
		if (w.ztick + e.id) % FRIEND_EVERY == 0:
			_mana_friend(w, e)
	elif not Data.CLASSES[e.class_id]["spells"].is_empty():
		_technique_reflex(w, e)


## Revive (SPELLS S3): a teammate's ghost within reach, the player's
## included, raised as soon as no creature is on the caster.
static func _revive_reflex(w, e) -> bool:
	if e.group < 0 or not _can(w, e, "revive"):
		return false
	for id in w.entities:
		var c = w.entities[id]
		if c.alive and c.target_id == e.id and c.kind == "npc":
			return false
	for id in w.entities:
		var g = w.entities[id]
		if g.ghost and g != e and Group.mates(e, g) and w.distance(e.pos, g.pos) <= int(Data.SPELLS["revive"].get("reach", 6)):
			return w.try_cast(e, "revive", g.pos)
	return false


## The strongest plain heal (no cures) it knows, may cast and can pay for.
static func _best_heal(w, e) -> String:
	var best := ""
	for id in Data.CLASSES[e.class_id]["spells"] + e.learned:
		var sp: Dictionary = Data.SPELLS[id]
		if sp.has("heal_min") and not sp.has("cures") and Combat.meets_gate(e, id) and e.mana >= Combat.spell_cost(e, sp):
			if best == "" or int(sp["heal_max"]) > int(Data.SPELLS[best]["heal_max"]):
				best = id
	return best


## Whether it knows `id`, may cast it and can pay for it now.
static func _can(w, e, id: String) -> bool:
	var sp: Dictionary = Data.SPELLS[id]
	return w.knows(e, id) and Combat.meets_gate(e, id) and e.mana >= Combat.spell_cost(e, sp)


## The cure `t` needs from `e`, or "": Release when held with a foe on it;
## Purify when bleeding or burning under 60% health; Cure Poison (or
## Purify) when poisoned under 70%.
static func _cure_for(w, e, t) -> String:
	var share: float = float(t.hp) / float(maxi(1, t.max_hp))
	if (t.effects.has("paralysed") or t.effects.has("rooted")) and _can(w, e, "release") and not Senses.foes_on(w, t).is_empty():
		return "release"
	if (t.effects.has("bleeding") or t.effects.has("burning")) and share < 0.6 and _can(w, e, "purify"):
		return "purify"
	if t.effects.has("poisoned") and share < 0.7:
		if _can(w, e, "cure_poison"):
			return "cure_poison"
		if _can(w, e, "purify"):
			return "purify"
	return ""


static func _mana_self(w, e) -> bool:
	# Healthy and with nothing on it: nothing to do (the common case).
	if e.hp >= e.max_hp * Profiles.REST_BELOW and e.effects.is_empty():
		return false
	if e.hp < e.max_hp * Profiles.REST_BELOW:
		var heal: String = _best_heal(w, e)
		if heal != "" and w.try_cast(e, heal, e.pos):
			return true
	var cure: String = _cure_for(w, e, e)
	return cure != "" and w.try_cast(e, cure, e.pos)


## The nearest friend in reach and sight below half health (a heal) or in
## need of a cure; with the loyalty roll, the spell lands on it.
static func _mana_friend(w, e) -> void:
	# A mender in a team heals its teammates first (T4): the lowest under
	# 60% in reach and sight, no loyalty roll.
	if e.group >= 0 and Group.role(e) == "mender":
		var heal_t: String = _best_heal(w, e)
		if heal_t != "":
			var ward = Group.ward_of(w, e, 6)
			if ward != null and w.try_cast(e, heal_t, ward.pos):
				return
	# Nobody in need within reach (the common case): nothing to work out.
	var anyone := false
	for f in Senses.needy(w):
		if f != e and w.distance(f.pos, e.pos) <= 6:
			anyone = true
			break
	if not anyone:
		return
	var heal: String = _best_heal(w, e)
	if heal == "" and not (_can(w, e, "release") or _can(w, e, "purify") or _can(w, e, "cure_poison")):
		return
	var best = null
	var spell := ""
	# Only those hurt or ailing when the tick began can need it.
	for f in Senses.needy(w):
		if f == e or w.distance(f.pos, e.pos) > 6 or not w.entities.has(f.id) or not w.friend(e, f) \
				or (best != null and not Senses.nearer(w, f, best, e.pos)):
			continue
		var want := ""
		if heal != "" and f.hp < f.max_hp / 2:
			want = heal
		else:
			want = _cure_for(w, e, f)
		if want != "" and w.has_los(e.pos, f.pos):
			best = f
			spell = want
	if best != null and Dice.unit(w.rng) < 0.3 + 0.7 * e.loyal:
		w.try_cast(e, spell, best.pos)


## A warrior's techniques (H3), no dice: Break Free when held with a foe on
## it, or poisoned, bleeding or burning under half health with health to
## spare for the price; Frenzy in a fight with health over 70% and stamina
## over 60%, against a target with more than half its health.
static func _technique_reflex(w, e) -> void:
	if e.effects.is_empty() and e.activity != "fight":
		return
	if not e.effects.is_empty() and _ready(w, e, "break_free"):
		var held: bool = e.effects.has("paralysed") or e.effects.has("rooted")
		var hurt: bool = e.effects.has("poisoned") or e.effects.has("bleeding") or e.effects.has("burning")
		var price: int = maxi(1, e.max_hp * int(Data.SPELLS["break_free"]["hp_pct"]) / 100)
		if (held and not Senses.foes_on(w, e).is_empty()) or (hurt and e.hp < e.max_hp / 2 and e.hp > price * 2):
			if w.try_cast(e, "break_free", e.pos):
				return
	# SPELLS S4: Second Wind under half health; War Cry, Eclipse Fist or
	# Piercing Shot when a fight starts; Pin on a creature running away.
	if e.hp * 2 < e.max_hp and _ready(w, e, "second_wind") and e.sta >= int(Data.SPELLS["second_wind"]["sta"]):
		if w.try_cast(e, "second_wind", e.pos):
			return
	if e.activity == "fight":
		var foe = w.entities.get(e.target_id) if e.target_id >= 0 else null
		if foe != null and foe.alive and foe.kind == "npc" and foe.activity == "flee" and _ready(w, e, "pin"):
			if w.try_cast(e, "pin", foe.pos):
				return
		for id in ["war_cry", "eclipse_fist", "piercing_shot"]:
			if _ready(w, e, id) and not e.effects.has("war_cry") and e.next_blow.is_empty() and e.hp * 10 > e.max_hp * 6:
				if w.try_cast(e, id, e.pos):
					return
	if e.activity == "fight" and _ready(w, e, "frenzy") and not e.effects.has("frenzy") \
			and e.hp * 10 > e.max_hp * 7 and e.sta * 10 > e.max_sta * 6:
		var t = w.entities.get(e.target_id) if e.target_id >= 0 else null
		if t != null and t.alive and t.hp * 2 > t.max_hp:
			w.try_cast(e, "frenzy", e.pos)


static func _ready(w, e, id: String) -> bool:
	return w.knows(e, id) and Combat.meets_gate(e, id) and w.tick >= int(e.spell_ready.get(id, 0))

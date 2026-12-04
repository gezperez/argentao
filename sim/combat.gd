extends RefCounted
## Combat, item and progression rules. Pure functions over entities.
##
## Players: attack and evasion power come from skill, agility, class and
## level; damage comes mostly from the weapon, scaled by strength and class;
## armor absorbs a random amount within its range. Creatures use the fixed
## numbers in their template.

const Data = preload("res://sim/data.gd")
const Dice = preload("res://sim/dice.gd")
const Recorder = preload("res://sim/recorder.gd")

const SKILL_CAP := 100
## Rolled when a character fights with bare hands.
const FIST_MIN := 1
const FIST_MAX := 3


## Sum of one bonus across everything the entity has equipped.
static func bonus(e, key: String) -> int:
	var total := 0
	for slot in e.equipment:
		total += int(Data.ITEMS[e.equipment[slot]].get(key, 0))
	return total


static func attr(e, key: String) -> int:
	return int(e.attrs.get(key, Data.BASE_ATTRIBUTE)) + int(e.worn_applied.get(key, 0))


## What the worn pieces add to each attribute (rings and amulets, "attrs":
## docs/ITEMS.md I6).
static func worn_attrs(e) -> Dictionary:
	var out := {}
	for slot in e.equipment:
		var bonus: Dictionary = Data.ITEMS.get(e.equipment[slot], {}).get("attrs", {})
		for key in bonus:
			out[key] = int(out.get(key, 0)) + int(bonus[key])
	return out


## Brings a character's worn attribute bonuses up to date after its gear
## changed. Most attributes are read live (attr); these numbers were worked
## out from constitution and intelligence once, when the character was made,
## and grew every level: maximum health and its gain per level, maximum mana
## and its gain per level, maximum stamina. They move by the difference, as
## if the piece had always been worn (so a piece taken off at a higher level
## takes back exactly what it gave). Health, mana and stamina are never
## raised by this, only held under the new maximums.
static func refresh_worn(e) -> void:
	if not is_char(e):
		return
	var now: Dictionary = worn_attrs(e)
	var was: Dictionary = e.worn_applied
	e.worn_applied = now
	var c: Dictionary = Data.CLASSES.get(e.class_id, {})
	if c.is_empty():
		return
	var con0: int = int(e.attrs.get("constitution", Data.BASE_ATTRIBUTE))
	var int0: int = int(e.attrs.get("intelligence", Data.BASE_ATTRIBUTE))
	var con1: int = con0 + int(was.get("constitution", 0))
	var con2: int = con0 + int(now.get("constitution", 0))
	var int1: int = int0 + int(was.get("intelligence", 0))
	var int2: int = int0 + int(now.get("intelligence", 0))
	var levels: int = maxi(0, int(e.level) - 1)
	if con1 != con2:
		var gain: int = _hp_gain(c, con2) - _hp_gain(c, con1)
		e.hp_gain += gain
		e.max_hp += _hp_base(c, con2) - _hp_base(c, con1) + gain * levels
		e.max_sta += (con2 - con1) * 2
	if int1 != int2 and int(c["mana"]) > 0:
		var mgain: int = _mana_gain(c, int2) - _mana_gain(c, int1)
		e.mana_gain += mgain
		e.max_mana += _mana_base(c, int2) - _mana_base(c, int1) + mgain * levels
	e.hp = mini(e.hp, e.max_hp)
	e.mana = mini(e.mana, e.max_mana)
	e.sta = mini(e.sta, e.max_sta)


## The class's numbers at a given constitution or intelligence, as
## World._new_character works them out.
static func _hp_base(c: Dictionary, con: int) -> int:
	return maxi(20, int(c["hp"]) + (con - Data.BASE_ATTRIBUTE) * 4)


static func _hp_gain(c: Dictionary, con: int) -> int:
	return maxi(2, int(c["hp_gain"]) + (con - Data.BASE_ATTRIBUTE) / 2)


static func _mana_base(c: Dictionary, wit: int) -> int:
	return maxi(10, int(c["mana"]) + (wit - Data.BASE_ATTRIBUTE) * 5)


static func _mana_gain(c: Dictionary, wit: int) -> int:
	return maxi(1, int(c["mana_gain"]) + (wit - Data.BASE_ATTRIBUTE) / 2)


## A class's magic group (docs/SPELLS.md S0): "half_fighter", "half_caster",
## "caster", or "" with no mana.
static func magic_group(class_id: String) -> String:
	return str(Data.CLASSES.get(class_id, {}).get("magic_group", ""))


## The classes that may learn a spell, from its "who": "common" (every class
## with a magic group), a group (casters also learn the half-casters'), or a
## list of class ids. The scroll of the spell follows it (ITEMS I7).
static func spell_classes(spell_id: String) -> Array:
	return classes_for_who(Data.SPELLS[spell_id].get("who", []))


static func classes_for_who(who) -> Array:
	if typeof(who) == TYPE_ARRAY:
		return who
	var groups: Array = []
	match str(who):
		"common":
			groups = ["half_fighter", "half_caster", "caster"]
		"half_fighters":
			groups = ["half_fighter"]
		"half_casters":
			groups = ["half_caster", "caster"]
		"casters":
			groups = ["caster"]
	var out: Array = []
	for c in Data.CLASSES:
		if magic_group(c) in groups:
			out.append(c)
	return out


## What a spell costs `e` in mana: a share of its maximum ("mana_pct"), or a
## flat amount.
static func spell_cost(e, spell: Dictionary) -> int:
	if spell.has("mana_pct"):
		return maxi(1, int(e.max_mana) * int(spell["mana_pct"]) / 100)
	return int(spell.get("mana", 0))


## Whether `e` meets a spell's gate: the Magic skill for mana spells, the
## level for warrior spells. A spell known from before the Magic gates stays
## castable ("grandfathered", set on load).
static func meets_gate(e, spell_id: String) -> bool:
	var spell: Dictionary = Data.SPELLS[spell_id]
	if spell.has("magic"):
		# Some ask a level as well (Blessed Edge, SPELLS S5).
		return e.grandfathered.has(spell_id) or (int(e.skills.get("magic", 0)) >= int(spell["magic"]) and int(e.level) >= int(spell.get("level", 1)))
	return int(e.level) >= int(spell.get("level", 1))


## The gate as words: "Magic 20" or "level 8".
static func gate_text(spell: Dictionary) -> String:
	if spell.has("magic") and spell.has("level"):
		return "Magic %d and level %d" % [int(spell["magic"]), int(spell["level"])]
	if spell.has("magic"):
		return "Magic %d" % int(spell["magic"])
	return "level %d" % int(spell.get("level", 1))


## A player or an adventurer: a character with a class, skills and gear. The
## combat rules treat them alike (docs/PEOPLE.md 1.5).
static func is_char(e) -> bool:
	return e.kind == "player" or e.kind == "adventurer"


static func class_mod(e, key: String) -> float:
	if not is_char(e):
		return 1.0
	return float(Data.CLASSES[e.class_id]["mods"][key])


## Characters grow a little more accurate and harder to hit with every level.
static func _level_edge(e) -> float:
	return Data.LEVEL_POWER * maxi(int(e.level) - 1, 0)


## Up to plus or minus LEVEL_GAP_CAP on the chance to land a blow, by how many
## levels the attacker is above (or below) the defender.
static func level_gap(attacker, defender) -> float:
	var gap: int = int(attacker.level) - int(defender.level)
	return clampf(gap * Data.LEVEL_GAP_PER_LEVEL, -Data.LEVEL_GAP_CAP, Data.LEVEL_GAP_CAP)


static func _skill_power(e, skill_key: String, mod: float) -> float:
	var skill: int = int(e.skills.get(skill_key, 0))
	var tier: int = 0 if skill < 31 else (1 if skill < 61 else (2 if skill < 91 else 3))
	return (skill + tier * attr(e, "agility")) * mod


## Fighting with no weapon, or with knuckles. Only characters fight this way.
static func is_unarmed(e) -> bool:
	if not is_char(e):
		return false
	if not e.equipment.has("weapon"):
		return true
	return bool(Data.ITEMS[e.equipment["weapon"]].get("knuckles", false))


## How well the class fights unarmed: it scales both attack power and damage.
static func unarmed_mod(e) -> float:
	return float(Data.CLASSES[e.class_id]["mods"].get("unarmed", Data.UNARMED_MOD_DEFAULT))


## The bare-fist roll. A class with a "fist" entry hits harder as it levels;
## everyone else has the plain FIST range.
static func fist_range(e) -> Vector2i:
	if not is_char(e) or not Data.CLASSES[e.class_id].has("fist"):
		return Vector2i(FIST_MIN, FIST_MAX)
	var f: Array = Data.CLASSES[e.class_id]["fist"]
	return Vector2i(int(f[0] + f[2] * int(e.level)), int(f[1] + f[3] * int(e.level)))


## How hard the entity is to parry: weapon skill (Brawling when unarmed), more
## agility the more skilled.
static func attack_power(e) -> float:
	if not is_char(e):
		return float(e.skills.get("melee", 0))
	if is_unarmed(e):
		return _skill_power(e, "brawling", unarmed_mod(e)) + _level_edge(e) + bonus(e, "melee")
	return _skill_power(e, "melee", class_mod(e, "attack")) + _level_edge(e) + bonus(e, "melee")


## The same idea for a bow, from the Archery skill and the class's way with bows.
static func ranged_power(e) -> float:
	if not is_char(e):
		return float(e.skills.get("melee", 0))
	return _skill_power(e, "archery", class_mod(e, "attack")) * class_mod(e, "ranged") + _level_edge(e)


static func is_ranged(e) -> bool:
	return e.equipment.has("weapon") and Data.ITEMS[e.equipment["weapon"]].get("ranged", false)


static func shot_chance(attacker, defender) -> float:
	return clampf(0.5 + (ranged_power(attacker) - evasion_power(defender)) * 0.004 + level_gap(attacker, defender), 0.1, 0.9) * _sight(attacker)


## Blinded (SPELLS S2): hit chance, melee and ranged, is halved.
static func _sight(attacker) -> float:
	return 0.5 if attacker.effects.has("blinded") else 1.0


## How far `e` reaches with a spell or a bow of range `r`: half as far,
## rounded down but at least one, while blinded (SPELLS S2).
static func reach(e, r: int) -> int:
	return maxi(1, r / 2) if e.effects.has("blinded") else r


## Returns the damage of one arrow, or -1 on a miss. The arrow's own roll is
## added to the bow's before the usual weapon multiplier.
static func roll_shot(rng: RandomNumberGenerator, attacker, defender, ammo_id: String, pierce := false) -> int:
	if Recorder.on:
		var before: int = rng.state
		var result: int = _roll_shot(rng, attacker, defender, ammo_id, pierce)
		Recorder.blow("shot", before, rng, attacker, defender, shot_chance(attacker, defender), result, "|%s|%d" % [ammo_id, 1 if pierce else 0])
		return result
	return _roll_shot(rng, attacker, defender, ammo_id, pierce)


static func _roll_shot(rng: RandomNumberGenerator, attacker, defender, ammo_id: String, pierce: bool) -> int:
	if Dice.unit(rng) > shot_chance(attacker, defender):
		return -1
	var w: Vector2i = weapon_range(attacker)
	var ammo: Dictionary = Data.ITEMS[ammo_id]
	var roll: int = Dice.between(rng, w.x, w.y) + Dice.between(rng, int(ammo.get("min_hit", 0)), int(ammo.get("max_hit", 0)))
	var raw: int = _melee_damage(attacker, roll, w.y, Dice.between(rng, attacker.min_hit, attacker.max_hit))
	return maxi(1, int(raw * class_mod(attacker, "ranged")) - (0 if pierce else absorb(rng, defender)))


## Magic that lands on a player: the Resistance skill removes up to half of
## it, then warded gear removes its percentage. Being hit trains the skill.
static func resist(rng: RandomNumberGenerator, defender, raw: int) -> int:
	try_raise(rng, defender, "resistance")
	# Blessed (SPELLS S5): its power more magic resistance while it lasts.
	var blessed: int = int(defender.effect_power.get("blessed", 0)) if defender.effects.has("blessed") else 0
	var kept: float = (1.0 - resist_share(defender)) * (1.0 - minf(bonus(defender, "magic_resist") + blessed, 75.0) / 100.0)
	return maxi(1, int(raw * kept))


## The share of spell damage the Resistance skill removes, before gear. It
## grows mainly with the skill and slightly with level.
static func resist_share(e) -> float:
	var skill: int = mini(int(e.skills.get("resistance", 0)), SKILL_CAP)
	var share: float = skill * Data.RESIST_PER_SKILL + maxi(0, int(e.level) - 1) * Data.RESIST_PER_LEVEL
	return minf(share, Data.RESIST_CAP)


## How hard the entity is to hit. A shield adds half the wearer's shield skill.
static func evasion_power(e) -> float:
	var tactics: int = int(e.skills.get("evasion", 0))
	if not is_char(e):
		return float(tactics)
	var power: float = (tactics + tactics / 33.0 * attr(e, "agility")) * class_mod(e, "evasion") + _level_edge(e)
	return power + bonus(e, "evasion")


## Chance that a blow lands: 50%, moved by attack power against evasion power
## and by the level gap, never below 10% or above 90%.
static func hit_chance(attacker, defender) -> float:
	return clampf(0.5 + (attack_power(attacker) - evasion_power(defender)) * 0.004 + level_gap(attacker, defender), 0.1, 0.9) * _sight(attacker)


## Chance that a blow which would land is stopped on the shield. It grows with
## the Shields skill and, a little, with level; the class's aptitude and the
## race's factor (Data.RACES "block", TWEAKS R2) scale it; the cap comes last.
static func block_chance(defender) -> float:
	if not is_char(defender) or not defender.equipment.has("shield"):
		return 0.0
	var skill: int = mini(int(defender.skills.get("defense", 0)), SKILL_CAP)
	var chance: float = Data.BLOCK_BASE + skill * Data.BLOCK_PER_SKILL + maxi(0, int(defender.level) - 1) * Data.BLOCK_PER_LEVEL
	var race: float = float(Data.RACES.get(defender.race_id, {}).get("block", 1.0))
	return minf(chance * class_mod(defender, "shield") * race, Data.BLOCK_CAP)


## The weapon in hand as (min, max). Unarmed, it is the fist roll plus any
## knuckles worn.
static func weapon_range(e) -> Vector2i:
	if is_unarmed(e):
		var fists: Vector2i = fist_range(e)
		if e.equipment.has("weapon"):
			var worn: Dictionary = Data.ITEMS[e.equipment["weapon"]]
			fists += Vector2i(int(worn.get("min_hit", 0)), int(worn.get("max_hit", 0)))
		return fists
	if not e.equipment.has("weapon"):
		return Vector2i(FIST_MIN, FIST_MAX)
	var item: Dictionary = Data.ITEMS[e.equipment["weapon"]]
	return Vector2i(int(item.get("min_hit", FIST_MIN)), int(item.get("max_hit", FIST_MAX)))


static func _melee_damage(e, weapon_roll: int, weapon_max: int, own_roll: int) -> int:
	var might: float = (weapon_max / 5.0) * maxi(0, attr(e, "strength") - 15)
	var mod: float = unarmed_mod(e) if is_unarmed(e) else class_mod(e, "damage")
	# War Cry (SPELLS S4): a fifth harder while it lasts.
	if e.effects.has("war_cry"):
		mod *= Data.WAR_CRY_DAMAGE
	return int((3 * weapon_roll + might + own_roll) * mod)


## Lowest and highest damage of one blow before the target's armor.
static func damage_range(e) -> Vector2i:
	if not is_char(e):
		return Vector2i(int(e.min_hit), int(e.max_hit))
	var w: Vector2i = weapon_range(e)
	var horse: int = mount_bonus(e, "hit")
	return Vector2i(_melee_damage(e, w.x, w.y, int(e.min_hit)) + horse, _melee_damage(e, w.y, w.y, int(e.max_hit)) + horse)


## A horse's bonus while mounted (PLAN 7.10): half with Riding 0, all of it
## with Riding 100.
static func mount_bonus(e, key: String) -> int:
	if not is_char(e) or e.mounted == "" or not Data.ITEMS.has(e.mounted):
		return 0
	var riding: int = mini(int(e.skills.get("riding", 0)), SKILL_CAP)
	return int(round(float(Data.ITEMS[e.mounted].get(key, 0)) * (0.5 + riding * 0.005)))


static func attack_min(e) -> int:
	return damage_range(e).x


static func attack_max(e) -> int:
	return damage_range(e).y


static func roll_damage(rng: RandomNumberGenerator, e) -> int:
	if not is_char(e):
		return Dice.between(rng, e.min_hit, e.max_hit)
	var w: Vector2i = weapon_range(e)
	return _melee_damage(e, Dice.between(rng, w.x, w.y), w.y, Dice.between(rng, e.min_hit, e.max_hit)) + mount_bonus(e, "hit")


static func _slot_def(e, slot: String) -> Vector2i:
	if not e.equipment.has(slot):
		return Vector2i.ZERO
	var item: Dictionary = Data.ITEMS[e.equipment[slot]]
	return Vector2i(int(item.get("min_def", 0)), int(item.get("max_def", 0)))


## What a blow to the body can lose to armor plus shield, as (min, max).
static func body_defense(e) -> Vector2i:
	if not is_char(e):
		return Vector2i(int(e.armor), int(e.armor))
	var horse: int = mount_bonus(e, "def")
	return _slot_def(e, "armor") + _slot_def(e, "shield") + Vector2i(horse, horse)


static func head_defense(e) -> Vector2i:
	if not is_char(e):
		return Vector2i(int(e.armor), int(e.armor))
	return _slot_def(e, "helmet")


## Rolls where the blow lands (one in six hits the head) and what is absorbed.
static func absorb(rng: RandomNumberGenerator, defender) -> int:
	# Warded (SPELLS S2, Second Skin): its power more on every blow.
	var ward: int = int(defender.effect_power.get("warded", 0)) if defender.effects.has("warded") else 0
	if not is_char(defender):
		return int(defender.armor) + ward
	var part: Vector2i = head_defense(defender) if Dice.between(rng, 1, 6) == 1 else body_defense(defender)
	return Dice.between(rng, part.x, part.y) + ward


## The family of creature the weapon in hand is made to fight, or "".
static func bane(e) -> String:
	if not e.equipment.has("weapon"):
		return ""
	return str(Data.ITEMS[e.equipment["weapon"]].get("bane", ""))


## Chance that a blow with a stabbing weapon lands a deep wound. Classes
## trained for it are far better at it; others manage it now and then.
static func stab_chance(e) -> float:
	if not is_char(e) or not e.equipment.has("weapon") or not Data.ITEMS[e.equipment["weapon"]].get("stab", false):
		return 0.0
	# Stabbing is a skill now (PLAN 7.9): base, skill, a little per level,
	# times the class's aptitude, capped.
	var skill: int = mini(int(e.skills.get("stabbing", 0)), SKILL_CAP)
	var chance: float = Data.STAB_BASE + skill * Data.STAB_PER_SKILL + maxi(0, int(e.level) - 1) * Data.STAB_PER_LEVEL
	return minf(chance * float(Data.STAB_APTITUDE.get(e.class_id, 0.6)), Data.STAB_CAP)


## Chance that one try at hiding works.
static func hide_chance(e) -> float:
	var skill: int = mini(int(e.skills.get("hiding", 0)), SKILL_CAP)
	return clampf(Data.HIDE_BASE + skill * Data.HIDE_PER_SKILL + float(Data.HIDE_APTITUDE.get(e.class_id, 0.0)), 0.05, Data.HIDE_CAP)


## Mana a second of meditation brings back.
static func meditation_gain(e) -> int:
	var skill: int = mini(int(e.skills.get("meditation", 0)), SKILL_CAP)
	return maxi(1, int(round(e.max_mana * (Data.MEDITATE_BASE + skill * Data.MEDITATE_PER_SKILL))))


## Extra health (or stamina) each regeneration step out of a fight.
static func survival_gain(e, most: int) -> int:
	var skill: int = mini(int(e.skills.get("survival", 0)), SKILL_CAP)
	return int(round(most * (Data.SURVIVAL_BASE + skill * Data.SURVIVAL_PER_SKILL)))


## Chance that an unarmed hit leaves the creature paralysed: only for classes
## trained in it, only while unarmed. It grows mainly with Brawling and
## slightly with level.
static func paralyse_chance(e) -> float:
	if not is_char(e) or not Data.CLASSES[e.class_id].get("paralyse", false) or not is_unarmed(e):
		return 0.0
	var skill: int = mini(int(e.skills.get("brawling", 0)), SKILL_CAP)
	var chance: float = Data.PARALYSE_BASE + skill * Data.PARALYSE_PER_SKILL + maxi(0, int(e.level) - 1) * Data.PARALYSE_PER_LEVEL
	return minf(chance, Data.PARALYSE_CAP)


## Returns the damage dealt, or -1 on a miss.
static func roll_melee(rng: RandomNumberGenerator, attacker, defender) -> int:
	if Recorder.on:
		var before: int = rng.state
		var result: int = _roll_melee(rng, attacker, defender)
		Recorder.blow("melee", before, rng, attacker, defender, hit_chance(attacker, defender), result)
		return result
	return _roll_melee(rng, attacker, defender)


static func _roll_melee(rng: RandomNumberGenerator, attacker, defender) -> int:
	if Dice.unit(rng) > hit_chance(attacker, defender):
		return -1
	var raw: int = roll_damage(rng, attacker)
	if defender.family != "" and bane(attacker) == defender.family:
		raw = int(raw * Data.BANE_MULTIPLIER)
	return maxi(1, raw - absorb(rng, defender))


## Experience for a kill: always the creature's full worth, whatever the
## character's level. Progress slows because each level needs more experience
## than the last (see xp_for_level), not because creatures pay less.
static func kill_xp(_killer, creature) -> int:
	return int(creature.xp_reward)


## Spells grow three percent per caster level, plus any staff bonus.
static func spell_scale(e) -> float:
	return (1.0 + 0.03 * int(e.level)) * (1.0 + bonus(e, "spell_bonus") / 100.0)


static func spell_range(e, spell: Dictionary, low: String, high: String) -> Vector2i:
	var k: float = spell_scale(e)
	return Vector2i(int(int(spell[low]) * k), int(int(spell[high]) * k))


## Prices move one percent per point of charisma away from the base.
## How far along the reputation benefits are, 0 to 1 (FACTIONS 8).
static func reputation_share(e) -> float:
	if not is_char(e):
		return 0.0
	var g: String = "concord" if e.side == "concord" else ("host" if e.side in ["unsworn", "host"] else "")
	var rep: int = int(e.reputation.get(g, 0))
	if rep < Data.REPUTATION_FROM:
		return 0.0
	return clampf(float(rep - Data.REPUTATION_FROM) / float(Data.REPUTATION_FULL - Data.REPUTATION_FROM), 0.0, 1.0)


static func buy_price(e, item_id: String) -> int:
	var factor: float = 1.0 - (attr(e, "charisma") - Data.BASE_ATTRIBUTE) * 0.01
	factor *= 1.0 - 0.08 * reputation_share(e)
	return maxi(1, int(round(int(Data.ITEMS[item_id]["price"]) * factor)))


static func sell_price(e, item_id: String) -> int:
	var factor: float = 0.5 + (attr(e, "charisma") - Data.BASE_ATTRIBUTE) * 0.01
	return maxi(1, int(int(Data.ITEMS[item_id]["price"]) * clampf(factor, 0.2, 0.8) * (1.0 + 0.2 * reputation_share(e))))


## A character may use a piece of gear when its class lists the piece's
## family for that slot (Data.CLASSES[...]["gear"], docs/ITEMS.md 3.3).
static func can_use(e, item_id: String) -> bool:
	if not is_char(e):
		return true
	var item: Dictionary = Data.ITEMS[item_id]
	if not item.has("slot"):
		return true
	var allowed: Array = Data.CLASSES.get(e.class_id, {}).get("gear", {}).get(str(item["slot"]), [])
	return allowed.has(item.get("family", ""))


## Faction gear is worn only in its army, at the rank it asks.
static func army_allows(e, item_id: String) -> bool:
	var item: Dictionary = Data.ITEMS[item_id]
	if not item.has("army"):
		return true
	return e.get("army") == item["army"] and int(e.get("rank")) >= int(item["rank"])


## The highest a character's skill can be trained at its level. It climbs
## evenly from the skill's starting value to 100 at Data.MAX_LEVEL; for a
## skill that starts at 0 that is 100 / MAX_LEVEL points a level. A skill
## already above its cap is kept, it only stops rising.
static func skill_cap(e, skill: String) -> int:
	if not is_char(e):
		return SKILL_CAP
	var base: int = clampi(int(e.skill_base.get(skill, 0)), 0, SKILL_CAP)
	var reach: float = float(mini(int(e.level), Data.MAX_LEVEL)) / float(Data.MAX_LEVEL)
	return base + int(floor((SKILL_CAP - base) * reach))


## Practice points needed to raise a skill from `value` to the next point.
static func practice_needed(value: int) -> int:
	return int(round(Data.PRACTICE_FIRST_POINT * pow(Data.PRACTICE_GROWTH, value)))


## Skills grow by practice. Each use earns practice points, more for a success
## than a failure; enough of them buys the next point, and the price rises
## with the skill. Nothing is earned while the skill is at its level's cap.
## Returns whether the skill went up. (`rng` is unused: practice is certain.)
static func try_raise(_rng: RandomNumberGenerator, e, skill: String, success: bool = true, effort: bool = false) -> bool:
	if not is_char(e):
		return false
	var v: int = int(e.skills.get(skill, 0))
	if v >= mini(SKILL_CAP, skill_cap(e, skill)):
		return false
	var earned: int = int(e.practice.get(skill, 0)) + (Data.PRACTICE_EFFORT if effort else (Data.PRACTICE_SUCCESS if success else Data.PRACTICE_FAILURE))
	var cost: int = practice_needed(v)
	if earned < cost:
		e.practice[skill] = earned
		return false
	e.practice[skill] = earned - cost
	e.skills[skill] = v + 1
	return true


static func xp_for_level(level: int) -> int:
	return int(round(60.0 * pow(float(level), 1.5)))


## Adds experience and applies level-ups. Returns the number of levels gained.
static func grant_xp(e, amount: int) -> int:
	var cap: int = level_cap(e)
	if e.level >= cap:
		e.xp = 0
		return 0
	e.xp += amount
	var gained := 0
	while e.level < cap and e.xp >= xp_for_level(e.level):
		e.xp -= xp_for_level(e.level)
		e.level += 1
		e.max_hp += int(e.hp_gain)
		e.max_mana += int(e.mana_gain)
		e.max_sta += 3
		e.min_hit += 1
		e.max_hit += 1
		e.hp = e.max_hp
		e.mana = e.max_mana
		e.sta = e.max_sta
		gained += 1
	if e.level >= cap:
		e.xp = 0
	return gained


## The highest level the character can reach now: the Isle's cap for a
## newcomer who has not sailed yet, otherwise the game's.
static func level_cap(e) -> int:
	return Data.ISLE_LEVEL_CAP if e.get("newcomer") == true else Data.MAX_LEVEL

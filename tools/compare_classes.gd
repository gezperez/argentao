extends SceneTree
## Melee class comparison against the balance targets in docs/PLAN.md.
##
##   godot --headless --path . --script res://tools/compare_classes.gd
##
## Every skill starts at 0; a stage's "skill" is how much the class has
## trained what it uses, held to the level's cap (100 means "to the cap").
## For each stage (level, skill bonus, gear of that tier) it prints each melee
## class's numbers, its damage per second dealt to and taken from each
## creature, and the Gladiator-to-Warrior ratios the targets are written in.
## Exit code 0 means every target is met.
const World = preload("res://sim/world.gd")
const GameMap = preload("res://sim/game_map.gd")
const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")

const STAGES := [
	{"level": 1, "skill": 0, "gear": {"warrior": {}, "gladiator": {}, "paladin": {}}},
	{"level": 6, "skill": 100, "gear": {
		"warrior": {"weapon": "iron_sword", "armor": "chain_mail", "helmet": "iron_helm", "shield": "wooden_shield"},
		"paladin": {"weapon": "iron_sword", "armor": "chain_mail", "helmet": "iron_helm", "shield": "wooden_shield"},
		"gladiator": {"weapon": "iron_knuckles", "armor": "leather_armor", "helmet": "iron_helm"}}},
	{"level": 12, "skill": 100, "gear": {
		"warrior": {"weapon": "steel_sword", "armor": "plate_armor", "helmet": "iron_helm", "shield": "tower_shield"},
		"paladin": {"weapon": "steel_sword", "armor": "plate_armor", "helmet": "iron_helm", "shield": "tower_shield"},
		"gladiator": {"weapon": "steel_cestus", "armor": "chain_mail", "helmet": "iron_helm", "shield": "wooden_shield"}}},
	{"level": 20, "skill": 100, "gear": {
		"warrior": {"weapon": "steel_sword", "armor": "plate_armor", "helmet": "iron_helm", "shield": "tower_shield"},
		"paladin": {"weapon": "steel_sword", "armor": "plate_armor", "helmet": "iron_helm", "shield": "tower_shield"},
		"gladiator": {"weapon": "steel_cestus", "armor": "chain_mail", "helmet": "iron_helm", "shield": "wooden_shield"}}},
	# The higher tiers (Phase W step 5).
	{"level": 25, "skill": 100, "gear": {
		"warrior": {"weapon": "knight_sword", "armor": "full_plate", "helmet": "great_helm", "shield": "kite_shield"},
		"paladin": {"weapon": "knight_sword", "armor": "full_plate", "helmet": "great_helm", "shield": "kite_shield"},
		"gladiator": {"weapon": "studded_cestus", "armor": "scale_mail", "helmet": "great_helm", "shield": "wooden_shield"}}},
	{"level": 38, "skill": 100, "gear": {
		"warrior": {"weapon": "runed_sword", "armor": "runed_plate", "helmet": "great_helm", "shield": "kite_shield"},
		"paladin": {"weapon": "runed_sword", "armor": "runed_plate", "helmet": "great_helm", "shield": "kite_shield"},
		"gladiator": {"weapon": "dragonbone_cestus", "armor": "scale_mail", "helmet": "great_helm", "shield": "wooden_shield"}}},
]

func make(class_id: String, stage: Dictionary):
	var w = World.new(5, GameMap.new(20, 20))
	var p = w.spawn_player(Vector2i(4, 8), class_id)
	# Past the beginners' level 15 cap (otherwise level 20 is never reached).
	p.newcomer = false
	while p.level < int(stage["level"]):
		Combat.grant_xp(p, Combat.xp_for_level(p.level))
	for slot in stage["gear"][class_id]:
		p.equipment[slot] = stage["gear"][class_id][slot]
	train(p, int(stage["skill"]))
	return [w, p]

## Trains the skills this character would really use (its weapon skill,
## Tactics, Shields if it carries one, Magic if it has spells, Resistance)
## by `amount`, never past the level's cap. Everything starts at 0.
func train(p, amount: int) -> void:
	var used: Array[String] = ["evasion", "resistance"]
	if Combat.is_ranged(p):
		used.append("archery")
	elif Combat.is_unarmed(p):
		used.append("brawling")
	else:
		used.append("melee")
	if p.equipment.has("shield"):
		used.append("defense")
	# Magic for a class with a spell that costs mana (warrior techniques
	# cost health and stamina, and train nothing).
	for id in Data.CLASSES[p.class_id]["spells"]:
		if Data.SPELLS[id].has("mana"):
			used.append("magic")
			break
	for key in used:
		p.skills[key] = mini(Combat.skill_cap(p, key), int(p.skills[key]) + amount)


## Average damage per swing against a creature, over many rolls, and per second.
func dps(w, p, foe_id: String) -> Vector2:
	var foe = w.spawn_npc(foe_id, Vector2i(15, 15))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var total := 0
	var n := 4000
	for i in range(n):
		total += maxi(0, Combat.roll_melee(rng, p, foe))
	var per_swing: float = float(total) / n
	return Vector2(per_swing, per_swing * 20.0 / p.attack_delay)

## Average damage the creature does per second to the character.
func taken(w, p, foe_id: String) -> float:
	var foe = w.spawn_npc(foe_id, Vector2i(16, 16))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var total := 0
	var n := 4000
	for i in range(n):
		var d: int = Combat.roll_melee(rng, foe, p)
		if d >= 0 and rng.randf() < Combat.block_chance(p):
			d = -1
		total += maxi(0, d)
	return float(total) / n * 20.0 / 16.0

## Gladiator damage dealt per second must be this many times the Warrior's.
const DEALT_RANGE := Vector2(1.2, 1.45)
## The Warrior must last at least this many times as long as the Gladiator
## against the same creature: health divided by damage taken per second.
## (Paralysis is not counted here; real duels are in tools/balance.gd.)
const LASTS_AT_LEAST := 1.5
## And the Warrior must have at least this many times the Gladiator's health.
const HEALTH_AT_LEAST := 1.2
## The Paladin deals about 0.80 of the Warrior's damage (owner, 2026-12-02,
## BALANCE B4). Its lasting has no target: the owner finds it fine.
const PALADIN_DEALT_RANGE := Vector2(0.77, 0.83)


func _init() -> void:
	var foes := ["wolf", "bandit", "skeleton", "ghoul", "bone_knight"]
	var misses := 0
	for stage in STAGES:
		print("\n== level %d, skills +%d ==" % [stage["level"], stage["skill"]])
		var sums := {}
		var health := {}
		for class_id in ["warrior", "paladin", "gladiator"]:
			var made: Array = make(class_id, stage)
			var w = made[0]
			var p = made[1]
			var body: Vector2i = Combat.body_defense(p)
			health[class_id] = p.max_hp
			print("%-9s hp %4d  hit %3d-%-3d  swing %.2fs  attack %3d  evasion %3d  armor %d-%d  paralyse %2d%%" % [
				class_id, p.max_hp, Combat.attack_min(p), Combat.attack_max(p), p.attack_delay / 20.0,
				int(Combat.attack_power(p)), int(Combat.evasion_power(p)), body.x, body.y, int(Combat.paralyse_chance(p) * 100)])
			var row := "          dmg/s dealt  "
			var row2 := "          dmg/s taken  "
			var dealt := 0.0
			var hurt := 0.0
			for f in foes:
				var d: float = dps(w, p, f).y
				var t: float = taken(w, p, f)
				dealt += d
				hurt += t
				row += "%s %5.1f  " % [f.substr(0, 5), d]
				row2 += "%s %5.1f  " % [f.substr(0, 5), t]
			sums[class_id] = Vector2(dealt, hurt)
			print(row)
			print(row2)
		var dealt_ratio: float = sums["gladiator"].x / sums["warrior"].x
		var taken_ratio: float = sums["gladiator"].y / maxf(0.001, sums["warrior"].y)
		var health_ratio: float = float(health["warrior"]) / float(health["gladiator"])
		var ok_dealt: bool = dealt_ratio >= DEALT_RANGE.x and dealt_ratio <= DEALT_RANGE.y
		var lasts_ratio: float = health_ratio * taken_ratio
		var ok_lasts: bool = lasts_ratio >= LASTS_AT_LEAST
		var ok_health: bool = health_ratio >= HEALTH_AT_LEAST
		print("  gladiator / warrior: deals %.2fx %s   takes %.2fx   warrior health %.2fx %s   warrior lasts %.2fx %s" % [
			dealt_ratio, "ok" if ok_dealt else "MISS", taken_ratio,
			health_ratio, "ok" if ok_health else "MISS", lasts_ratio, "ok" if ok_lasts else "MISS"])
		var paladin_ratio: float = sums["paladin"].x / sums["warrior"].x
		var ok_paladin: bool = paladin_ratio >= PALADIN_DEALT_RANGE.x and paladin_ratio <= PALADIN_DEALT_RANGE.y
		print("  paladin / warrior: deals %.2fx %s" % [paladin_ratio, "ok" if ok_paladin else "MISS"])
		for ok in [ok_dealt, ok_lasts, ok_health, ok_paladin]:
			if not ok:
				misses += 1
	print("\n%d target(s) missed" % misses)
	quit(1 if misses > 0 else 0)

extends SceneTree
## Plays every class against every hostile creature many times with a simple
## bot and prints how the fights went. Use it to tune the numbers in data.gd.
##
##   godot --headless --path . --script res://tools/balance.gd
##   BALANCE_TIER=3 BALANCE_CLASSES=mage,cleric godot --headless --path . --script res://tools/balance.gd
##
## Skills start at 0; at each tier the class's used skills are trained to
## the level's cap (see train()).
## Each cell is "wins% / damage taken" over FIGHTS duels, where damage taken
## is a percentage of the character's full health (potions let it pass 100). Tier 1 is a new
## character; tier 2 is level 6 with mid gear; tier 3 is level 12 with the best.
##
## Scrolls (BALANCE, after SPELLS S1-S3): at each tier the character learns
## the scrolls of fighting spells its class may learn and whose gate it meets,
## cheapest first, with the gold a character of that level has spare (the
## tier's "gold", read from tools/journey.gd). BALANCE_SCROLLS=0 learns none.
## The bot casts what it knows: a ward at the start, a heal when low, a hold
## on a foe moving away, the strongest bolt at range.

const World = preload("res://sim/world.gd")
const GameMap = preload("res://sim/game_map.gd")
const Data = preload("res://sim/data.gd")
const Combat = preload("res://sim/combat.gd")

const FIGHTS := 120
const TIERS := [
	{"level": 1, "skill": 0, "gear": {}, "potions": 3, "gold": 30},
	{"level": 6, "skill": 100, "potions": 5, "gold": 110, "gear": {
		"weapon": ["long_bow", "iron_sword", "oak_staff", "dagger", "iron_knuckles"],
		"armor": ["chain_mail", "mage_robe", "leather_armor"],
		"helmet": ["iron_helm", "leather_cap"], "shield": ["wooden_shield"],
	}},
	{"level": 12, "skill": 100, "potions": 8, "gold": 800, "gear": {
		"weapon": ["long_bow", "steel_sword", "war_axe", "iron_sword", "oak_staff", "dagger", "steel_cestus", "spiked_knuckles"],
		"armor": ["plate_armor", "chain_mail", "mage_robe", "leather_armor"],
		"helmet": ["iron_helm", "warded_circlet", "leather_cap"], "shield": ["tower_shield", "wooden_shield"],
	}},
]


func _init() -> void:
	var foes: Array[String] = []
	for id in Data.NPCS:
		if Data.NPCS[id]["hostile"]:
			foes.append(id)
	foes.sort_custom(func(a, b): return int(Data.NPCS[a]["xp"]) < int(Data.NPCS[b]["xp"]))
	for tier in range(TIERS.size()):
		# BALANCE_TIER=3 runs that tier alone (the full table is slow).
		if OS.get_environment("BALANCE_TIER") != "" and int(OS.get_environment("BALANCE_TIER")) != tier + 1:
			continue
		print("\n== tier %d: level %d ==" % [tier + 1, TIERS[tier]["level"]])
		var header := "%-9s" % "class"
		for foe in foes:
			header += "%-12s" % foe.substr(0, 11)
		print(header)
		for class_id in Data.CLASSES:
			if OS.get_environment("BALANCE_CLASSES") != "" and not OS.get_environment("BALANCE_CLASSES").split(",").has(class_id):
				continue
			var row := "%-9s" % class_id
			for foe in foes:
				var r: Vector2 = duel_many(class_id, foe, TIERS[tier])
				row += "%-12s" % ("%3d/%-3d" % [int(round(r.x * 100.0)), int(round(r.y * 100.0))])
			print(row)
	quit()


func duel_many(class_id: String, foe: String, tier: Dictionary) -> Vector2:
	var wins := 0
	var left := 0.0
	for i in range(FIGHTS):
		var hp: float = duel(class_id, foe, tier, 1000 + i)
		if hp >= 0.0:
			wins += 1
		left += absf(hp)
	return Vector2(float(wins) / FIGHTS, left / FIGHTS)


func build(w, class_id: String, tier: Dictionary):
	var p = w.spawn_player(Vector2i(4, 8), class_id)
	Combat.grant_xp(p, 0)
	while p.level < int(tier["level"]):
		Combat.grant_xp(p, Combat.xp_for_level(p.level))
	for slot in tier["gear"]:
		if slot == "weapon" and Combat.is_ranged(p) and not tier["gear"][slot].has(p.equipment["weapon"]):
			pass
		for item_id in tier["gear"][slot]:
			var item: Dictionary = Data.ITEMS[item_id]
			if not Combat.can_use(p, item_id):
				continue
			# Archers keep bows, casters keep staffs, everyone else takes blades.
			if slot == "weapon":
				var wants_bow: bool = Data.CLASSES[class_id]["prefers"] == "bow"
				var wants_staff: bool = Data.CLASSES[class_id]["prefers"] == "staff"
				var wants_fists: bool = Data.CLASSES[class_id].get("paralyse", false)
				if item.get("ranged", false) != wants_bow or item.has("spell_bonus") != wants_staff:
					continue
				if item.get("knuckles", false) != wants_fists:
					continue
			p.equipment[slot] = item_id
			break
	train(p, int(tier["skill"]))
	if OS.get_environment("BALANCE_SCROLLS") != "0":
		learn_scrolls(w, p, int(tier.get("gold", 0)))
	p.inventory = {"red_potion": int(tier["potions"]), "arrow": 400}
	p.hp = p.max_hp
	p.mana = p.max_mana
	return p


## Spell kinds worth a scroll in a fight.
const FIGHTING_KINDS := ["bolt", "area", "heal", "hold", "ward"]


## Learns, cheapest first, the scrolls of fighting spells this character may
## learn now (class, mana, gate: as World._read_scroll checks), while the
## gold lasts. Returns the gold spent.
static func learn_scrolls(w, p, gold: int) -> int:
	var spent := 0
	var scrolls: Array = []
	for item_id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[item_id]
		if not item.has("teaches"):
			continue
		var spell_id: String = item["teaches"]
		if not FIGHTING_KINDS.has(str(Data.SPELLS[spell_id].get("kind", ""))):
			continue
		if not Combat.spell_classes(spell_id).has(p.class_id) or int(Data.CLASSES[p.class_id]["mana_gain"]) == 0:
			continue
		if not Combat.meets_gate(p, spell_id) or w.knows(p, spell_id):
			continue
		scrolls.append(item_id)
	scrolls.sort_custom(func(a, b): return int(Data.ITEMS[a]["price"]) < int(Data.ITEMS[b]["price"]))
	for item_id in scrolls:
		var price: int = Combat.buy_price(p, item_id)
		if price > gold:
			break
		gold -= price
		spent += price
		p.learned.append(Data.ITEMS[item_id]["teaches"])
	return spent


## What the bot casts this tick, from all the spells it knows, if anything:
## a ward at the start of the fight, a hold on a foe moving away (`was` is
## last tick's distance), else the strongest bolt in range. Heals are cast
## by the caller when health is low.
static func spell_to_cast(w, p, npc, was: int) -> String:
	if w.tick < p.cast_at:
		return ""
	var far: int = w.distance(p.pos, npc.pos)
	var best := ""
	var best_cost := -1
	for id in w.spells_of(p):
		var s: Dictionary = Data.SPELLS[id]
		if not s.has("mana") or not Combat.meets_gate(p, id) or p.mana < Combat.spell_cost(p, s):
			continue
		match str(s.get("kind", "")):
			"ward":
				if not p.effects.has(str(s.get("effect", ""))):
					return id
			"hold":
				if far > 1 and far > was and far <= int(s.get("range", 0)) and not npc.effects.has(str(s.get("effect", ""))):
					return id
			"bolt", "area":
				if far <= int(s.get("range", 0)) and int(s["mana"]) > best_cost:
					best = id
					best_cost = int(s["mana"])
	return best


## The strongest heal the character knows and can cast now, or "".
static func heal_to_cast(w, p) -> String:
	var best := ""
	var best_cost := -1
	for id in w.spells_of(p):
		var s: Dictionary = Data.SPELLS[id]
		if s.get("kind", "") == "heal" and s.has("mana") and Combat.meets_gate(p, id) and p.mana >= Combat.spell_cost(p, s) and int(s["mana"]) > best_cost:
			best = id
			best_cost = int(s["mana"])
	return best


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


## One fight. Returns the damage taken as a fraction of full health: positive
## when the player won, negative when they lost or the fight never ended.
func duel(class_id: String, foe: String, tier: Dictionary, seed_value: int) -> float:
	var w = World.new(seed_value, GameMap.new(18, 16))
	var p = build(w, class_id, tier)
	var npc = w.spawn_npc(foe, Vector2i(7, 8))
	var spells: Array = w.spells_of(p)
	var full: float = float(p.max_hp)
	var taken := 0.0
	var last_hp: int = p.hp
	var was: int = w.distance(p.pos, npc.pos)
	for t in range(6000):
		if p.hp < last_hp:
			taken += last_hp - p.hp
		last_hp = p.hp
		if not p.alive:
			return -maxf(taken / full, 0.001)
		if not npc.alive:
			return taken / full
		var d: Vector2i = npc.pos - p.pos
		var adjacent: bool = absi(d.x) + absi(d.y) == 1
		if p.hp * 100 < p.max_hp * 40:
			if not w.use_item(p, "red_potion"):
				var heal: String = heal_to_cast(w, p)
				if heal != "" and w.tick >= p.cast_at:
					w.try_cast(p, heal, p.pos)
		# Warrior techniques by the adventurers' rule (docs/AI.md H3).
		if spells.has("break_free") and (p.effects.has("paralysed") or p.effects.has("rooted")):
			w.try_cast(p, "break_free", p.pos)
		var fighting: bool = adjacent or npc.target_id == p.id
		if spells.has("frenzy") and fighting and not p.effects.has("frenzy") and p.hp * 10 > p.max_hp * 7 \
				and p.sta * 10 > p.max_sta * 6 and npc.hp * 2 > npc.max_hp:
			w.try_cast(p, "frenzy", p.pos)
		# A creature far below the character does not start the fight
		# (docs/AI.md G1): walk up and strike first. Creatures that attack
		# come on their own, as before.
		if not adjacent and npc.target_id != p.id and w.ignores(npc, p) and not Combat.is_ranged(p) and w.tick >= p.move_at:
			var step := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
			if not w.try_move(p, step):
				w.try_move(p, Vector2i(0, signi(d.y)) if step.x != 0 else Vector2i(signi(d.x), 0))
		if Combat.is_ranged(p):
			w.try_shoot(p, npc.pos)
		else:
			var best: String = spell_to_cast(w, p, npc, was)
			if best != "":
				w.try_cast(p, best, p.pos if Data.SPELLS[best].get("kind", "") == "ward" else npc.pos)
			if adjacent:
				p.heading = d
				w.try_attack(p)
		was = w.distance(p.pos, npc.pos)
		w.step()
	return -maxf(taken / full, 0.001)

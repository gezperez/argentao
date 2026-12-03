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
## on a foe moving away, the strongest bolt at range; warrior techniques too
## (BALANCE_TECHNIQUES=0: none but Break Free and Frenzy).

const World = preload("res://sim/world.gd")
const WorldSpec = preload("res://sim/world_spec.gd")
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
	# BALANCE B6: the bands above the Isle. Gear is the best a shop or the
	# forge sells for the level (gear_for_level); gold -1 learns every scroll
	# the class may learn and whose gate it meets.
	{"level": 20, "skill": 100, "potions": 8, "gold": -1, "auto_gear": true},
	{"level": 30, "skill": 100, "potions": 8, "gold": -1, "auto_gear": true},
	{"level": 40, "skill": 100, "potions": 8, "gold": -1, "auto_gear": true},
	{"level": 50, "skill": 100, "potions": 8, "gold": -1, "auto_gear": true},
]
## The band rule (docs/CREATURES.md 4, step 3), BALANCE_BANDS=1: every class
## beats each region's standard creature at its level (wins at least BEATS).
## The rule's other half, "loses to a brute five levels up", was dropped by
## the owner (2026-12-03): a prepared character may beat it. Roles are read
## from health against the level curve (18.5 L^0.84): standard 0.8 to 1.6 of
## it, not a boss. Creatures from MIN_BAND up.
const BEATS := 0.8
const BAND_FIGHTS := 40
const MIN_BAND := 15


func _init() -> void:
	if OS.get_environment("BALANCE_BANDS") != "":
		bands()
		quit()
		return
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
	# BALANCE_FIGHTS=30 for a quicker, rougher table.
	var fights: int = int(OS.get_environment("BALANCE_FIGHTS")) if OS.get_environment("BALANCE_FIGHTS") != "" else FIGHTS
	for i in range(fights):
		var hp: float = duel(class_id, foe, tier, 1000 + i)
		if hp >= 0.0:
			wins += 1
		left += absf(hp)
	return Vector2(float(wins) / fights, left / fights)


func build(w, class_id: String, tier: Dictionary):
	var p = w.spawn_player(Vector2i(4, 8), class_id)
	Combat.grant_xp(p, 0)
	# Above the Isle's cap the character has sailed (no longer a newcomer).
	if int(tier["level"]) > Data.ISLE_LEVEL_CAP:
		p.newcomer = false
	while p.level < int(tier["level"]):
		Combat.grant_xp(p, Combat.xp_for_level(p.level))
	if tier.get("auto_gear", false):
		gear_for_level(p, int(tier["level"]))
	for slot in tier.get("gear", {}):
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
		learn_scrolls(w, p, int(tier.get("gold", 0)) if int(tier.get("gold", 0)) >= 0 else 1 << 40)
	p.inventory = {"red_potion": int(tier["potions"]), "arrow": 400}
	p.hp = p.max_hp
	p.mana = p.max_mana
	return p


## The best a shop or the forge gives this class for each slot at `level`:
## the highest-level item of a family the class may use, the dearer on a tie.
## A bow only for a class that prefers one, a staff only for one that prefers
## it, knuckles only for one that fights with its fists.
static func gear_for_level(p, level: int) -> void:
	var prefers: String = str(Data.CLASSES[p.class_id].get("prefers", ""))
	var best := {}
	for item_id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[item_id]
		if not item.has("slot") or not ["shop", "craft"].has(str(item.get("source", ""))):
			continue
		if int(item.get("level", 1)) > level or not Combat.can_use(p, item_id):
			continue
		var slot: String = item["slot"]
		if slot == "weapon":
			if item.get("ranged", false) != (prefers == "bow") or item.has("spell_bonus") != (prefers == "staff"):
				continue
			if item.get("knuckles", false) != (prefers == "knuckles"):
				continue
		# BALANCE_PLAIN_GEAR=1 takes the cheapest of the level instead.
		var price: int = int(item.get("price", 0))
		var key := Vector2i(int(item.get("level", 1)), -price if OS.get_environment("BALANCE_PLAIN_GEAR") != "" else price)
		if not best.has(slot) or key > best[slot][1]:
			best[slot] = [item_id, key]
	for slot in best:
		# BALANCE_NO_JEWELS=1 leaves rings and amulets off (to see their share).
		if OS.get_environment("BALANCE_NO_JEWELS") != "" and slot in ["ring", "amulet"]:
			continue
		p.equipment[slot] = best[slot][0]


## The band rule, region by region (BALANCE_BANDS=1): prints each standard
## and brute with every class's wins, and the cells that break the rule.
func bands() -> void:
	var curve := func(l: int) -> float: return 18.5 * pow(float(l), 0.84)
	var regions := {}
	for area_id in WorldSpec.AREAS:
		var a: Dictionary = WorldSpec.AREAS[area_id]
		var title: String = a.get("title", area_id)
		for c in a.get("creatures", []):
			regions[c[0]] = regions.get(c[0], []) + [title]
		if WorldSpec.DUNGEONS.has(a.get("dungeon", "")):
			var dg: Dictionary = WorldSpec.DUNGEONS[a["dungeon"]]
			for f in dg["floors"]:
				for t in f.get("creatures", []):
					regions[t] = regions.get(t, []) + [dg["title"]]
	var only: PackedStringArray = OS.get_environment("BALANCE_CLASSES").split(",", false)
	var rows := []
	for id in Data.NPCS:
		var n: Dictionary = Data.NPCS[id]
		if not n["hostile"] or n.get("boss", false) or int(n["level"]) < MIN_BAND:
			continue
		var r: float = float(n["hp"]) / curve.call(int(n["level"]))
		if r < 0.8 or r >= 1.6:
			continue
		var role := "standard"
		var where: Array = regions.get(id, ["(no region)"])
		rows.append([str(where[0]), int(n["level"]), id, role, r])
	rows.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var breaks := 0
	var last := ""
	for row in rows:
		if row[0] != last:
			last = row[0]
			var head := "\n== %s ==\n%-16s %3s %-8s %5s" % [last, "creature", "lvl", "role", "hp/c"]
			for class_id in Data.CLASSES:
				if only.is_empty() or only.has(class_id):
					head += " %9s" % class_id.substr(0, 9)
			print(head)
		var level: int = row[1]
		var tier := {"level": level, "skill": 100, "potions": 8, "gold": -1, "auto_gear": true}
		var line := "%-16s %3d %-8s %5.2f" % [row[2].substr(0, 16), row[1], row[3], row[4]]
		var bad: Array = []
		for class_id in Data.CLASSES:
			if not only.is_empty() and not only.has(class_id):
				continue
			var wins := 0
			var lost := 0.0
			var fights: int = int(OS.get_environment("BALANCE_BAND_FIGHTS")) if OS.get_environment("BALANCE_BAND_FIGHTS") != "" else BAND_FIGHTS
			for i in range(fights):
				var hp: float = duel(class_id, row[2], tier, 5000 + i)
				lost += absf(hp)
				if hp >= 0.0:
					wins += 1
			var share: float = float(wins) / fights
			var ok: bool = share >= BEATS
			line += " %4d/%-3d%s" % [int(round(share * 100.0)), int(round(lost / fights * 100.0)), " " if ok else "!"]
			if not ok:
				bad.append(class_id)
		print(line)
		if not bad.is_empty():
			breaks += bad.size()
	print("\n%d cells break the band rule (a standard won under %d%% at its own level). Marked !." % [breaks, int(BEATS * 100)])


## Spell kinds worth a scroll in a fight.
const FIGHTING_KINDS := ["bolt", "area", "heal", "hold", "ward", "aura"]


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


## Whether `p` can cast `id` now: its gate, its mana (or share of mana), its
## stamina, its health cost with a margin (never below 40% health for it),
## and its cooldown (its own, or the caster's shared one).
static func castable(w, p, id: String) -> bool:
	var s: Dictionary = Data.SPELLS[id]
	if not Combat.meets_gate(p, id):
		return false
	# BALANCE_TECHNIQUES=0: no warrior technique (a spell without mana) but
	# Break Free and Frenzy, which keep their own rule.
	if OS.get_environment("BALANCE_TECHNIQUES") == "0" and not s.has("mana") and not s.has("mana_pct"):
		return false
	if (s.has("mana") or s.has("mana_pct")) and p.mana < Combat.spell_cost(p, s):
		return false
	if p.sta < int(s.get("sta", 0)):
		return false
	if s.has("hp_pct") and p.hp * 100 < p.max_hp * (int(s["hp_pct"]) + 40):
		return false
	if s.get("own_cooldown", false):
		return w.tick >= int(p.spell_ready.get(id, 0))
	return w.tick >= p.cast_at


## Whether a self-cast spell's work is already on the character: its effect
## (or effects), or the blow it readies.
static func already_on(p, s: Dictionary) -> bool:
	if s.has("next_blow"):
		return not p.next_blow.is_empty()
	if s.has("effects"):
		return p.effects.has(str(s["effects"][0][0]))
	return s.has("effect") and p.effects.has(str(s["effect"]))


## What the bot casts this tick, from all the spells it knows, if anything:
## a ward, aura or readied blow at the start of the fight (once its work has
## worn off), a hold on a foe moving away (`was` is last tick's distance),
## else the strongest bolt in range. Heals are cast by the caller when health
## is low; Break Free and Frenzy keep their own rule (docs/AI.md H3).
static func spell_to_cast(w, p, npc, was: int) -> String:
	var far: int = w.distance(p.pos, npc.pos)
	var best := ""
	var best_power := -1
	for id in w.spells_of(p):
		if id == "frenzy" or id == "break_free":
			continue
		var s: Dictionary = Data.SPELLS[id]
		var kind: String = str(s.get("kind", ""))
		if not ["ward", "aura", "blow", "hold", "bolt", "area"].has(kind) or not castable(w, p, id):
			continue
		# A technique that costs health only for a real fight: a foe no more
		# than five levels below the character.
		if s.has("hp_pct") and int(npc.level) < int(p.level) - 5:
			continue
		match kind:
			"ward", "aura", "blow":
				if not already_on(p, s) and (kind != "blow" or far <= 2):
					return id
			"hold":
				if far > 1 and far > was and far <= int(s.get("range", 0)) and not npc.effects.has(str(s.get("effect", ""))):
					return id
			"bolt", "area":
				var power: int = int(s.get("max", 0))
				if far <= int(s.get("range", 0)) and power > best_power:
					best = id
					best_power = power
	return best


## The strongest heal the character knows and can cast now, or "": spells
## by their top heal, Second Wind by its share of health.
static func heal_to_cast(w, p) -> String:
	var best := ""
	var best_heal := -1
	for id in w.spells_of(p):
		var s: Dictionary = Data.SPELLS[id]
		if s.get("kind", "") != "heal" or not castable(w, p, id):
			continue
		var heal: int = int(s.get("heal_max", 0)) + int(s.get("heal_pct", 0)) * int(p.max_hp) / 100
		if heal > best_heal:
			best = id
			best_heal = heal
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
	# BALANCE_CREATURE_SCALE=1.5 multiplies the creature's health and hits
	# for this run only (to size a change, never a number in data.gd).
	if OS.get_environment("BALANCE_CREATURE_SCALE") != "":
		var k: float = float(OS.get_environment("BALANCE_CREATURE_SCALE"))
		npc.max_hp = int(round(npc.max_hp * k))
		npc.hp = npc.max_hp
		npc.min_hit = int(round(npc.min_hit * k))
		npc.max_hit = int(round(npc.max_hit * k))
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
				if heal != "":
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
		var best: String = spell_to_cast(w, p, npc, was)
		if best != "":
			w.try_cast(p, best, p.pos if ["ward", "aura", "blow"].has(str(Data.SPELLS[best].get("kind", ""))) else npc.pos)
		if Combat.is_ranged(p):
			w.try_shoot(p, npc.pos)
		else:
			if adjacent:
				p.heading = d
				w.try_attack(p)
		was = w.distance(p.pos, npc.pos)
		w.step()
	return -maxf(taken / full, 0.001)

extends RefCounted
## Makes adventurers (docs/PEOPLE.md 3.1): characters like you, controlled by
## the game. Node-free and seeded, like the rest of sim/.

const Data = preload("res://sim/data.gd")
const Armies = preload("res://sim/armies.gd")
const Combat = preload("res://sim/combat.gd")
const Dice = preload("res://sim/dice.gd")

## Name parts by race, our own (no names from IAO or AO).
const NAME_PARTS := {
	"human": [["Al", "Bran", "Ced", "Dor", "Ed", "Gar", "Hal", "Jor", "Kel", "Mar", "Ner", "Os", "Ral", "Ser", "Tam", "Wil"],
		["ric", "wyn", "an", "en", "mund", "dric", "ias", "on", "ard", "ell", "is", "o"]],
	"elf": [["Ae", "Cel", "Ela", "Fae", "Ith", "Lir", "Mel", "Nae", "Sil", "Thal", "Yl", "Ari"],
		["ndril", "wen", "rion", "lith", "thas", "riel", "nor", "lis", "dhel", "anor"]],
	"dwarf": [["Bal", "Dur", "Gim", "Kor", "Mor", "Nor", "Thor", "Brak", "Grun", "Hald", "Rok", "Dwal"],
		["in", "ak", "grim", "dun", "rik", "um", "ok", "bur", "nar", "ek"]],
	"halfling": [["Bil", "Dod", "Fen", "Mer", "Pip", "Rob", "Sam", "Tob", "Wil", "Lob", "Ned", "Pod"],
		["bo", "do", "kin", "ry", "pin", "by", "wick", "lo", "die", "ton"]],
	"orc": [["Gor", "Mak", "Ruk", "Thra", "Ug", "Zog", "Brug", "Krag", "Narg", "Skar", "Urz", "Gash"],
		["ash", "ok", "gul", "rak", "nash", "dug", "mok", "zar", "ug", "th"]],
}
## The order the classes are drawn in, kept from before docs/CLASSES.md C0
## so that a seed still gives the same adventurer; a class not named here
## follows in the table's order. How common each is, is its "weight".
const DRAW_ORDER := ["warrior", "paladin", "gladiator", "hunter", "mage", "cleric", "assassin"]
## One in this many carries the best its level can buy (PEOPLE 7.4).
const RICH_ONE_IN := 10


## Each class an adventurer may be, with its weight, in DRAW_ORDER.
static func class_weights() -> Dictionary:
	var out := {}
	for id in DRAW_ORDER + Data.CLASSES.keys():
		if Data.CLASSES.has(id) and not out.has(id) and int(Data.CLASSES[id]["weight"]) > 0:
			out[id] = int(Data.CLASSES[id]["weight"])
	return out


static func _pick_weighted(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0
	for k in weights:
		total += int(weights[k])
	var roll: int = Dice.between(rng, 1, total)
	for k in weights:
		roll -= int(weights[k])
		if roll <= 0:
			return k
	return weights.keys()[0]


static func make_name(rng: RandomNumberGenerator, race: String) -> String:
	var parts: Array = NAME_PARTS.get(race, NAME_PARTS["human"])
	return str(parts[0][Dice.between(rng, 0, parts[0].size() - 1)]) + str(parts[1][Dice.between(rng, 0, parts[1].size() - 1)])


## A description of a new adventurer for a place with this level band: class,
## race, name, level (low levels likelier, as on a real server), side,
## personality and wealth.
static func describe(rng: RandomNumberGenerator, band: Vector2i, landmass: String) -> Dictionary:
	var cls: String = _pick_weighted(rng, class_weights())
	var races: Array = Data.RACES.keys()
	var race: String = races[Dice.between(rng, 0, races.size() - 1)]
	var lo: int = maxi(1, band.x)
	var hi: int = maxi(lo, band.y)
	# Squaring a fair roll leans toward the bottom of the band.
	var level: int = lo + int(floor(pow(Dice.unit(rng), 1.6) * float(hi - lo + 1)))
	level = clampi(level, lo, hi)
	# Everyone is born Concord (FACTIONS 12.2); a few have turned Unsworn.
	# This draw was the Host's share by birth (FACTIONS 11); it stays so every
	# later draw of a world keeps its place (the calibrations hang on them).
	Dice.unit(rng)
	var side := "concord"
	var former := ""
	var beginner: bool = landmass == "isle" or landmass.begins_with("grounds_")
	if not beginner and Dice.unit(rng) < 0.06:
		former = side
		side = "unsworn"
	# Army members among them (P5): some Concord veterans serve in the Dawn
	# Guard, some Unsworn at level 35 and up in the Ember Host (so the Host
	# starts small), at a rank of their own.
	var army := ""
	var rank := 0
	for army_id in Data.ARMIES:
		var a: Dictionary = Data.ARMIES[army_id]
		if side == str(a["from"]) and level >= int(a["level"]) and Dice.unit(rng) < 0.4:
			army = army_id
			rank = clampi(1 + (level - int(a["level"])) * 2 + Dice.between(rng, 0, 3), 1, Data.MAX_RANK)
	if army != "":
		side = str(Data.ARMIES[army]["side"])
	var spec := {
		"army": army, "rank": rank, "former_side": former,
		"class": cls, "race": race, "name": make_name(rng, race), "level": level, "side": side,
		"bold": Dice.unit(rng), "greedy": Dice.unit(rng), "loyal": Dice.unit(rng),
		"rich": Dice.between(rng, 1, RICH_ONE_IN) == 1,
		"newcomer": beginner,
	}
	# How willing to team up (docs/AI.md T1), from its name and level and not
	# from the dice: one more draw here would change every character after.
	spec["sociable"] = absi(hash("soc|%s|%d" % [spec["name"], level])) % 100 / 100.0
	return spec


## Levels, skills, gear, potions and gold for a fresh adventurer.


static func outfit(e, spec: Dictionary, rng: RandomNumberGenerator) -> void:
	e.side = spec["side"]
	e.newcomer = spec.get("newcomer", false)
	e.bold = float(spec["bold"])
	e.greedy = float(spec["greedy"])
	e.loyal = float(spec["loyal"])
	e.rich = bool(spec["rich"])
	e.sociable = float(spec.get("sociable", 0.5))
	e.former_side = str(spec.get("former_side", ""))
	e.army = str(spec.get("army", ""))
	e.rank = int(spec.get("rank", 0))
	if e.army != "":
		e.rank = clampi(e.rank, 1, Data.MAX_RANK)
		e.set(str(Data.ARMIES[e.army]["counter"]), Armies.kills_for_rank(e.army, e.rank))
	var target: int = int(spec["level"])
	if e.newcomer:
		target = mini(target, Data.ISLE_LEVEL_CAP)
	for i in range(target - 1):
		Combat.grant_xp(e, Combat.xp_for_level(e.level))
	e.xp = Dice.between(rng, 0, maxi(0, Combat.xp_for_level(e.level) / 2))
	# Skills as practised by someone of this level: most of the way to the cap.
	for key in Data.CLASSES[e.class_id]["practises"]:
		e.skills[key] = int(Combat.skill_cap(e, key) * Dice.unit_between(rng, 0.55, 0.85))
	# Spells from scrolls (docs/ITEMS.md I7): an adventurer knows every spell
	# its class may learn whose gate it meets (SPELLS S0: its Magic, set
	# above); it does not shop for them.
	e.learned = []
	for id in Data.ITEMS:
		var scroll: Dictionary = Data.ITEMS[id]
		if scroll.has("teaches") and Combat.spell_classes(scroll["teaches"]).has(e.class_id) and Combat.meets_gate(e, scroll["teaches"]):
			e.learned.append(str(scroll["teaches"]))
	e.inventory = {}
	e.equipment = {}
	for slot in ["weapon", "shield", "helmet", "armor"]:
		var best: String = _choose_gear(e, slot, rng)
		if best != "":
			e.equipment[slot] = best
	_carry_signature(e, str(spec.get("name", e.display_name)))
	# Worn attributes (a signature ring or amulet's) count from the start.
	Combat.refresh_worn(e)
	var reds: int = Dice.between(rng, 4, 9) + (10 if e.rich else 0)
	e.inventory["red_potion"] = reds
	if e.max_mana > 0:
		e.inventory["blue_potion"] = Dice.between(rng, 2, 5) + (6 if e.rich else 0)
	if Combat.is_ranged(e):
		e.inventory["arrow"] = 200 + (200 if e.rich else 0)
	e.gold = (Dice.between(rng, 5000, 15000) if e.rich else Dice.between(rng, 10, 30) * e.level)
	e.hp = e.max_hp
	e.mana = e.max_mana
	e.sta = e.max_sta
	# The kit it restocks from its bank after a death (P2 stands in for the
	# walk to the bank: PEOPLE 6.7).
	e.kit = {"equipment": e.equipment.duplicate(), "red": reds, "blue": int(e.inventory.get("blue_potion", 0)),
		"arrows": int(e.inventory.get("arrow", 0))}


## The gear an adventurer wears in a slot: among what its class may use at its
## level, a middling piece for most and the best for the rich. A class with
## a "prefers" family carries that weapon; nobody gets faction gear.
static func _choose_gear(e, slot: String, rng: RandomNumberGenerator) -> String:
	var options: Array = []
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		# What a merchant sells, and for the rich what an artisan makes too
		# (docs/ITEMS.md I4): no army gear, no found gear (a few carry a
		# signature, by name: _carry_signature).
		var line: String = str(item.get("line", ""))
		if item.get("slot", "") != slot or not (line == "plain" or (line == "fine" and e.rich)) or int(item.get("price", 0)) <= 0:
			continue
		if int(item.get("level", 1)) > e.level or not Combat.can_use(e, id):
			continue
		# A class with a preferred weapon family carries only that; bows go
		# only to a class that prefers them.
		if slot == "weapon":
			var prefers: String = str(Data.CLASSES[e.class_id]["prefers"])
			var family: String = str(item.get("family", ""))
			if family != prefers and (prefers != "" or family == "bow"):
				continue
		options.append(id)
	# Nothing fits its level: the piece of its class's kit (TWEAKS R5), so
	# nobody goes without a body piece.
	if options.is_empty():
		return str(Data.CLASSES[e.class_id].get("equipment", {}).get(slot, ""))
	# Price, then id: a full order, so ties cannot fall either way (the
	# engine port, docs/ENGINE.md G1; Godot's sort is not stable).
	options.sort_custom(func(a, b):
		var pa: int = int(Data.ITEMS[a]["price"])
		var pb: int = int(Data.ITEMS[b]["price"])
		return pa < pb or (pa == pb and str(a) < str(b)))
	if e.rich:
		return options[-1]
	var at: int = clampi(int(options.size() * Dice.unit_between(rng, 0.35, 0.8)), 0, options.size() - 1)
	return options[at]


## One in SIGNATURE_ONE_IN adventurers of level SIGNATURE_LEVEL or more
## wears a creature family's signature piece of its band (docs/ITEMS.md I5):
## one it may use, of its level down to ten below. Chosen from its name, not
## the dice, so the draws after it do not shift.
const SIGNATURE_ONE_IN := 20
const SIGNATURE_LEVEL := 20


static func _carry_signature(e, name: String) -> void:
	if e.level < SIGNATURE_LEVEL or absi(hash("sig|%s" % name)) % SIGNATURE_ONE_IN != 0:
		return
	var options: Array = []
	for id in Data.ITEMS:
		var item: Dictionary = Data.ITEMS[id]
		var lv: int = int(item.get("level", 1))
		if item.get("line", "") == "signature" and lv <= e.level and lv >= e.level - 10 and Combat.can_use(e, id):
			options.append(id)
	if options.is_empty():
		return
	options.sort()
	var pick: String = options[absi(hash("sigpick|%s" % name)) % options.size()]
	e.equipment[str(Data.ITEMS[pick]["slot"])] = pick


## Back from the dead (P2: at its camp, restocked from its bank).
static func restock(e) -> void:
	if typeof(e.kit) != TYPE_DICTIONARY or e.kit.is_empty():
		return
	e.equipment = e.kit["equipment"].duplicate()
	Combat.refresh_worn(e)
	e.inventory["red_potion"] = maxi(int(e.inventory.get("red_potion", 0)), int(e.kit["red"]))
	if int(e.kit["blue"]) > 0:
		e.inventory["blue_potion"] = maxi(int(e.inventory.get("blue_potion", 0)), int(e.kit["blue"]))
	if int(e.kit["arrows"]) > 0:
		e.inventory["arrow"] = maxi(int(e.inventory.get("arrow", 0)), int(e.kit["arrows"]))

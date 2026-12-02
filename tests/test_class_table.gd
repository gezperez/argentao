extends "res://tests/base.gd"
## The class table (docs/CLASSES.md C0): one entry says everything about a
## class, and moving the old tables into it changed nothing.
##
## tests/fixtures/adventurers_c0.txt holds what the rules made before C0:
## its first line the class facts the old tables gave, then one line per
## seed with the adventurer Adventurers.describe and outfit made from it.
## It is never rewritten: a later step that changes adventurers on purpose
## retires this test instead.

const TESTS: Array[String] = [
	"test_class_table",
	"test_adventurers_unchanged",
]

const FIXTURE := "res://tests/fixtures/adventurers_c0.txt"
const SEEDS := 500
## The keys of CLASSES 2.1 every entry must have ("mods" must hold "heal"
## and "cast").
const KEYS: Array[String] = ["attributes", "practises", "prefers", "role", "army_weapon", "army_body", "weight", "throw", "gear", "mods"]
const ROLES: Array[String] = ["front", "back", "mender"]


## Every class has every key of 2.1, and each says something possible.
func test_class_table() -> void:
	var total := 0
	for id in Data.CLASSES:
		var c: Dictionary = Data.CLASSES[id]
		for key in KEYS:
			check(c.has(key), "%s has \"%s\"" % [id, key])
		check(c["mods"].has("heal") and c["mods"].has("cast"), "%s has mods \"heal\" and \"cast\"" % id)
		check(float(c["mods"].get("heal", 0.0)) > 0.0 and float(c["mods"].get("cast", 0.0)) > 0.0, "%s heals and casts at a positive rate" % id)
		var leans: Array = c.get("attributes", [])
		check(leans.size() == 2 and Data.ATTRIBUTES.has(leans[0]) and Data.ATTRIBUTES.has(leans[1]) and leans[0] != leans[1],
			"%s leans on two different attributes (%s)" % [id, leans])
		for skill in c.get("practises", []):
			check(Data.SKILL_LABELS.has(skill), "%s practises a real skill (%s)" % [id, skill])
		# "" is a class with no preferred weapon: it takes any it may use but a bow.
		var prefers: String = str(c.get("prefers", "?"))
		check(prefers == "" or c["gear"].get("weapon", []).has(prefers), "%s prefers a family it may use (%s)" % [id, prefers])
		check(ROLES.has(str(c.get("role", ""))), "%s has a role of the three (%s)" % [id, c.get("role", "")])
		# A weight of 0 is a class no adventurer plays: the wanderer, today.
		var weight: int = int(c.get("weight", -1))
		check(weight > 0 or (id == "wanderer" and weight == 0), "%s has a positive weight (%d)" % [id, weight])
		total += maxi(0, weight)
		check(float(c.get("throw", -1.0)) >= 0.0, "%s has a knack for throwing of 0 or more" % id)
		check(Data.FAMILIES["weapon"].has(str(c.get("army_weapon", ""))) and Data.FAMILIES["armor"].has(str(c.get("army_body", ""))),
			"%s is issued army gear of real families (%s, %s)" % [id, c.get("army_weapon", ""), c.get("army_body", "")])
		for army_id in Data.ARMIES:
			var prefix: String = Data.ARMIES[army_id]["prefix"]
			for item_id in ["%s_%s_1" % [prefix, c.get("army_weapon", "")], "%s_%s_1" % [prefix, c.get("army_body", "")]]:
				check(Data.ITEMS.has(item_id), "%s's army gear exists (%s)" % [id, item_id])
	check(total > 0, "some class is played by adventurers")


## The same seed gives the same adventurer as before C0, field by field;
## and the class facts the old tables held are the entries' now.
func test_adventurers_unchanged() -> void:
	var lines: PackedStringArray = FileAccess.get_file_as_string(FIXTURE).split("\n", false)
	check(lines.size() == SEEDS + 1, "the record holds the class facts and %d adventurers (%d lines)" % [SEEDS, lines.size()])
	if lines.size() != SEEDS + 1:
		return
	var before_classes: Dictionary = JSON.parse_string(lines[0])
	check(before_classes.size() == Data.CLASSES.size(), "the record knows every class")
	for id in before_classes:
		var was: Dictionary = before_classes[id]
		var c: Dictionary = Data.CLASSES.get(id, {})
		var now := {"attributes": c.get("attributes"), "throw": c.get("throw"), "weight": c.get("weight"), "army": army_record(id)}
		_same("class %s" % id, was, _normal(now))
	var w = World.new(0, GameMap.new(3, 3))
	var differ := 0
	for i in range(SEEDS):
		var was: Dictionary = JSON.parse_string(lines[i + 1])
		var now: Dictionary = _normal(adventurer_record(w, i))
		if not _same("seed %d" % i, was, now):
			differ += 1
	check(differ == 0, "every one of the %d seeded adventurers is as before (%d differ)" % [SEEDS, differ])


## Compares two records field by field; prints each field that differs.
func _same(what: String, was: Dictionary, now: Dictionary) -> bool:
	var ok := true
	var keys: Dictionary = {}
	for k in was:
		keys[k] = true
	for k in now:
		keys[k] = true
	for k in keys:
		var a: String = JSON.stringify(was.get(k), "", true, true)
		var b: String = JSON.stringify(now.get(k), "", true, true)
		if a != b:
			check(false, "%s: field %s is as before" % [what, k], "was %s, now %s" % [a, b])
			ok = false
	return ok


## A record as it reads back from the fixture (JSON's numbers).
static func _normal(record: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(record, "", true, true))


## The adventurer seed `i` gives: a band from 1 to 50, every fourth on the
## Isle (newcomers), described and outfitted with one generator.
static func adventurer_record(w, i: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = i
	var spec: Dictionary = Adventurers.describe(rng, Vector2i(1, Data.MAX_LEVEL), "isle" if i % 4 == 0 else "mainland")
	var e = w._new_character("adventurer", spec["class"], spec["race"], spec["name"])
	Adventurers.outfit(e, spec, rng)
	var skills := {}
	for key in e.skills:
		if int(e.skills[key]) != 0:
			skills[key] = e.skills[key]
	return {
		"spec": spec, "class_id": e.class_id, "race_id": e.race_id, "name": e.display_name, "color": e.color,
		"level": e.level, "xp": e.xp, "side": e.side, "newcomer": e.newcomer, "bold": e.bold, "greedy": e.greedy,
		"loyal": e.loyal, "rich": e.rich, "sociable": e.sociable, "former_side": e.former_side, "army": e.army,
		"rank": e.rank, "points": e.points, "attrs": e.attrs, "skills": skills, "learned": e.learned,
		"inventory": e.inventory, "equipment": e.equipment, "gold": e.gold, "hp": e.hp, "max_hp": e.max_hp,
		"mana": e.mana, "max_mana": e.max_mana, "sta": e.sta, "max_sta": e.max_sta, "hp_gain": e.hp_gain,
		"mana_gain": e.mana_gain, "min_hit": e.min_hit, "max_hit": e.max_hit, "move_delay": e.move_delay,
		"attack_delay": e.attack_delay, "kit": e.kit, "gear_due": World.gear_due(e),
	}


## The army gear a member of this class is owed, in each army, at the
## first and the last rank.
static func army_record(class_id: String) -> Dictionary:
	var out := {}
	for army_id in Data.ARMIES:
		for rank in [1, Data.MAX_RANK]:
			var e = preload("res://sim/entity.gd").new()
			e.kind = "player"
			e.class_id = class_id
			e.army = army_id
			e.rank = rank
			out["%s_%d" % [army_id, rank]] = World.gear_due(e)
	return out

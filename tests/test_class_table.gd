extends "res://tests/base.gd"
## The class table (docs/CLASSES.md C0): one entry says everything about a
## class, and moving the old tables into it changed nothing.
##
## test_adventurers_unchanged compared 500 seeded adventurers with a record
## taken before C0 (tests/fixtures/adventurers_c0.txt). SPELLS S0 retired it,
## as this header asked of the first step to change adventurers on purpose:
## its Magic gates change which spells an adventurer knows (by its Magic,
## no longer its level), so 147 of the 500 differ, every one in its spells.

const TESTS: Array[String] = [
	"test_class_table",
]

## The keys of CLASSES 2.1 every entry must have ("mods" must hold "heal"
## and "cast").
const KEYS: Array[String] = ["attributes", "practises", "prefers", "role", "army_weapon", "army_body", "weight", "throw", "gear", "mods", "magic_group"]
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

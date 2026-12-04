extends "res://tests/base.gd"
## The content tables agree with each other: every id one table names
## exists in the table it points to, and the shipped maps name only
## creatures and maps that exist. A typo in sim/data.gd fails here, not in
## the middle of a game.

const TESTS: Array[String] = [
	"test_data_creatures",
	"test_data_items",
	"test_data_spells_and_classes",
	"test_data_quests",
	"test_data_recipes_and_shops",
	"test_data_maps",
	"test_data_reachable",
	"test_content_files",
	"test_profiles_table",
]

const SLOTS := ["weapon", "shield", "helmet", "armor", "ring", "amulet"]


## One check for a whole rule: passes when `bad` is empty, else lists it.
func none(bad: Array, what: String) -> void:
	check(bad.is_empty(), what, ", ".join(bad.slice(0, 12)) + (" (and %d more)" % (bad.size() - 12) if bad.size() > 12 else ""))


func test_data_creatures() -> void:
	var bad_drop: Array = []
	var bad_ability: Array = []
	var bad_cast: Array = []
	var bad_sell: Array = []
	var bad_quest: Array = []
	var bad_trade: Array = []
	var bad_army: Array = []
	var bad_number: Array = []
	for id in Data.NPCS:
		var n: Dictionary = Data.NPCS[id]
		for drop in n.get("drops", []):
			if not Data.ITEMS.has(drop[0]) or float(drop[1]) <= 0.0 or float(drop[1]) > 1.0:
				bad_drop.append("%s: %s" % [id, str(drop)])
		for ability in n.get("abilities", []):
			if not Data.CREATURE_SPELLS.has(ability):
				bad_ability.append("%s: %s" % [id, ability])
		if n.has("casts") and not Data.CREATURE_SPELLS.has(n["casts"]):
			bad_cast.append("%s: %s" % [id, n["casts"]])
		for item in n.get("sells", []):
			if not Data.ITEMS.has(item):
				bad_sell.append("%s: %s" % [id, item])
		for q in n.get("quests", []):
			if not Data.QUESTS.has(q):
				bad_quest.append("%s: %s" % [id, q])
		if n.has("trade") and not Data.TRADES.has(n["trade"]):
			bad_trade.append("%s: %s" % [id, n["trade"]])
		if n.has("recruiter") and not Data.ARMIES.has(n["recruiter"]):
			bad_army.append("%s: %s" % [id, n["recruiter"]])
		if n.get("hostile", false):
			if int(n.get("hp", 0)) <= 0 or int(n.get("level", 0)) <= 0 or int(n.get("min_hit", 0)) > int(n.get("max_hit", 0)) or int(n.get("xp", -1)) < 0:
				bad_number.append(id)
			var gold = n.get("gold", [0, 0])
			if gold.size() != 2 or int(gold[0]) > int(gold[1]):
				bad_number.append("%s gold" % id)
	none(bad_drop, "every creature's drop is an item, with a chance above 0 and at most 1")
	none(bad_ability, "every creature's ability is a creature spell")
	none(bad_cast, "every creature's ranged attack is a creature spell")
	none(bad_sell, "everything a seller lists is an item")
	none(bad_quest, "every quest a character gives exists")
	none(bad_trade, "every artisan's trade exists")
	none(bad_army, "every recruiter's army exists")
	none(bad_number, "every hostile creature has health, a level, a damage range and a gold range that make sense")
	var bad_effect: Array = []
	for id in Data.CREATURE_SPELLS:
		var sp: Dictionary = Data.CREATURE_SPELLS[id]
		if sp.has("effect") and not Data.EFFECTS.has(sp["effect"]):
			bad_effect.append("%s: %s" % [id, sp["effect"]])
	none(bad_effect, "every creature spell's effect exists")
	var bad_skin: Array = []
	for region in Data.REGION_SKINS:
		for template in Data.REGION_SKINS[region]:
			if not Data.NPCS.has(template):
				bad_skin.append("%s: %s" % [region, template])
	none(bad_skin, "every regional skin is for a creature that exists")


func test_data_items() -> void:
	var bad_slot: Array = []
	var bad_class: Array = []
	var bad_effect: Array = []
	var bad_spell: Array = []
	var bad_ammo: Array = []
	var bad_army: Array = []
	var bad_range: Array = []
	var bad_name: Array = []
	for id in Data.ITEMS:
		var it: Dictionary = Data.ITEMS[id]
		if str(it.get("name", "")) == "":
			bad_name.append(id)
		if it.has("slot") and not it["slot"] in SLOTS:
			bad_slot.append("%s: %s" % [id, it["slot"]])
		if it.has("slot") and it["slot"] in SLOTS and not str(it.get("family", "")) in Data.FAMILIES[it["slot"]]:
			bad_class.append("%s: %s" % [id, it.get("family", "")])
		for e in it.get("cures", []):
			if not Data.EFFECTS.has(e):
				bad_effect.append("%s: %s" % [id, e])
		if it.has("effect") and not Data.EFFECTS.has(it["effect"]):
			bad_effect.append("%s: %s" % [id, it["effect"]])
		if it.has("teaches") and not Data.SPELLS.has(it["teaches"]):
			bad_spell.append("%s: %s" % [id, it["teaches"]])
		if it.has("ammo") and not Data.ITEMS.has(it["ammo"]):
			bad_ammo.append("%s: %s" % [id, it["ammo"]])
		if it.has("army") and not Data.ARMIES.has(it["army"]):
			bad_army.append("%s: %s" % [id, it["army"]])
		if int(it.get("min_hit", 0)) > int(it.get("max_hit", 0)) or int(it.get("min_def", 0)) > int(it.get("max_def", 0)) or int(it.get("price", 0)) < 0:
			bad_range.append(id)
	none(bad_name, "every item has a name")
	none(bad_slot, "every worn item goes in a slot that exists")
	none(bad_class, "every worn item has a family that exists for its slot")
	none(bad_effect, "every effect an item gives or cures exists")
	none(bad_spell, "every scroll teaches a spell that exists")
	none(bad_ammo, "every bow's ammunition is an item")
	none(bad_army, "every army item's army exists")
	none(bad_range, "every item's damage and defence ranges run low to high, and no price is below 0")
	var bad_herb: Array = []
	for h in Data.HERBS:
		if not Data.ITEMS.has(h[0]):
			bad_herb.append(str(h[0]))
	none(bad_herb, "every herb is an item")
	var bad_gather: Array = []
	for tile in World.GATHER:
		var g: Dictionary = World.GATHER[tile]
		if not Data.ITEMS.has(g["tool"]) or (g["item"] != "herb" and not Data.ITEMS.has(g["item"])) or not Data.SKILL_LABELS.has(g["skill"]):
			bad_gather.append(str(g))
	none(bad_gather, "everything gathered, its tool and its skill exist")


func test_data_spells_and_classes() -> void:
	var bad: Array = []
	for id in Data.SPELLS:
		var sp: Dictionary = Data.SPELLS[id]
		for e in sp.get("cures", []):
			if not Data.EFFECTS.has(e):
				bad.append("%s cures %s" % [id, e])
		if sp.has("effect") and not Data.EFFECTS.has(sp["effect"]):
			bad.append("%s gives %s" % [id, sp["effect"]])
		if sp.has("min") and int(sp["min"]) > int(sp["max"]):
			bad.append("%s damage" % id)
		if sp.has("heal_min") and int(sp["heal_min"]) > int(sp["heal_max"]):
			bad.append("%s heal" % id)
		# An attack spell has "range"; a friendly one "reach" (docs/AI.md H1).
		if sp.has("range") and sp.get("friendly", false):
			bad.append("%s is friendly but has an attack's range" % id)
	none(bad, "every spell's effects exist and its numbers run low to high")
	var bad_class: Array = []
	for id in Data.CLASSES:
		var c: Dictionary = Data.CLASSES[id]
		for sp in c.get("spells", []):
			if not Data.SPELLS.has(sp):
				bad_class.append("%s spell %s" % [id, sp])
			elif Data.SPELLS[sp].get("learned", false):
				bad_class.append("%s starts with %s, a spell that is only learned" % [id, sp])
		for item in c.get("inventory", {}):
			if not Data.ITEMS.has(item):
				bad_class.append("%s carries %s" % [id, item])
		for slot in c.get("equipment", {}):
			var item: String = c["equipment"][slot]
			if not Data.ITEMS.has(item) or Data.ITEMS[item].get("slot", "") != slot:
				bad_class.append("%s wears %s as %s" % [id, item, slot])
			elif not Data.ITEMS[item].get("family", "") in c.get("gear", {}).get(slot, []):
				bad_class.append("%s starts with %s, which it may not use" % [id, item])
		if not c.get("role", "front") in ["front", "back", "mender"]:
			bad_class.append("%s role %s" % [id, c["role"]])
		if c.get("attributes", []).size() != 2:
			bad_class.append("%s has no attributes" % id)
	none(bad_class, "every class's spells, starting gear and role exist and fit")
	var bad_table: Array = []
	for table in [Data.STAB_APTITUDE, Data.HIDE_APTITUDE]:
		for c in table:
			if not Data.CLASSES.has(c):
				bad_table.append(str(c))
	none(bad_table, "every class named in the smaller tables exists")
	var bad_speech: Array = []
	for situation in Data.SPEECH:
		if typeof(Data.SPEECH[situation]) != TYPE_ARRAY or Data.SPEECH[situation].is_empty():
			bad_speech.append(situation)
	none(bad_speech, "every speech situation has at least one line")


func test_data_quests() -> void:
	var given := {}
	for id in Data.NPCS:
		for q in Data.NPCS[id].get("quests", []):
			given[q] = id
	var bad: Array = []
	for id in Data.QUESTS:
		var q: Dictionary = Data.QUESTS[id]
		var kind: String = q.get("kind", "")
		if not kind in ["kill", "fetch", "visit"]:
			bad.append("%s kind %s" % [id, kind])
		elif kind == "fetch" and not Data.ITEMS.has(q["target"]):
			bad.append("%s fetches %s" % [id, q["target"]])
		elif kind != "fetch" and not Data.NPCS.has(q["target"]):
			bad.append("%s target %s" % [id, q["target"]])
		for key in ["item", "gives"]:
			if q.has(key) and not Data.ITEMS.has(q[key]):
				bad.append("%s %s %s" % [id, key, q[key]])
		if kind != "visit" and int(q.get("count", 0)) <= 0:
			bad.append("%s count" % id)
		if not given.has(id):
			bad.append("%s is given by nobody" % id)
	none(bad, "every quest has a real target and reward, a count, and someone who gives it")


func test_data_recipes_and_shops() -> void:
	var bad: Array = []
	for id in Data.RECIPES:
		var r: Dictionary = Data.RECIPES[id]
		if not Data.ITEMS.has(id):
			bad.append("%s is not an item" % id)
		for need in r.get("needs", {}):
			if not Data.ITEMS.has(need) or int(r["needs"][need]) <= 0:
				bad.append("%s needs %s" % [id, need])
		if not Data.TRADES.has(r.get("trade", "")):
			bad.append("%s trade %s" % [id, r.get("trade", "")])
	none(bad, "every recipe makes an item from items, in a trade that exists")
	# A trade nobody practises makes its recipes unreachable.
	var practised := {}
	for id in Data.NPCS:
		# An artisan with no trade named is a smith (World.trade_of).
		if Data.NPCS[id].get("crafter", false):
			practised[str(Data.NPCS[id].get("trade", "smithing"))] = true
	var idle: Array = []
	for trade in Data.TRADES:
		if not practised.has(trade):
			idle.append(trade)
	none(idle, "every trade has an artisan")
	var maps: Dictionary = _index()
	var bad_shop: Array = []
	for item in Data.SHOP:
		if not Data.ITEMS.has(item):
			bad_shop.append("default: %s" % item)
	for town in Data.SHOPS:
		if not maps.has(town):
			bad_shop.append("%s is not a map" % town)
		for item in Data.SHOPS[town]:
			if not Data.ITEMS.has(item):
				bad_shop.append("%s: %s" % [town, item])
			elif int(Data.ITEMS[item].get("price", 0)) <= 0:
				bad_shop.append("%s sells %s, which has no price" % [town, item])
	none(bad_shop, "every shop is in a map that exists and sells items with a price")


## Whether one may arrive on a tile: free ground, or water (by boat).
func _lands(m, at: Vector2i) -> bool:
	return m.in_bounds(at) and (not m.is_blocked(at) or m.get_tile(at) == Tiles.WATER)


## The shipped maps by name.
func _index() -> Dictionary:
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var maps := {}
	for name in index["maps"]:
		maps[name] = true
	return maps


func test_data_maps() -> void:
	var maps: Dictionary = _index()
	var bad_spawn: Array = []
	var bad_exit: Array = []
	var bad_home: Array = []
	var spawned := {}
	var loaded := {}
	for name in maps:
		loaded[name] = MapLoader.load_file("res://maps/%s.json" % name)
	for name in maps:
		var m = loaded[name]
		if m == null:
			bad_exit.append("%s does not load" % name)
			continue
		for s in m.spawns:
			var template: String = s["template"]
			spawned[template] = true
			if template != "adventurer" and not Data.NPCS.has(template):
				bad_spawn.append("%s: %s" % [name, template])
			if not m.in_bounds(s["pos"]) or m.is_blocked(s["pos"]):
				bad_spawn.append("%s: %s on a blocked tile %s" % [name, template, s["pos"]])
		for at in m.exits:
			var to: String = m.exits[at]["to"]
			if not maps.has(to):
				bad_exit.append("%s leads to %s" % [name, to])
				continue
			var there = loaded[to]
			var dest: Vector2i = m.exits[at]["at"]
			if there == null or not _lands(there, dest):
				bad_exit.append("%s to %s lands on a blocked tile %s" % [name, to, dest])
		if not _lands(m, m.spawn):
			bad_exit.append("%s: its own arrival tile is blocked" % name)
	none(bad_spawn, "every map spawns creatures that exist, on tiles they can stand on")
	none(bad_exit, "every way out leads to a map that exists, onto a tile one can stand on")
	for side in Data.SIDE_HOMES:
		for town in Data.SIDE_HOMES[side]:
			if not maps.has(town):
				bad_home.append("%s: %s" % [side, town])
	for city in Data.ORIGIN_CITIES:
		if not maps.has(city):
			bad_home.append("origin %s" % city)
	none(bad_home, "every side's home town and every city of origin is a map")
	# A quest for a creature no map holds cannot be finished.
	var unmet: Array = []
	for id in Data.QUESTS:
		var q: Dictionary = Data.QUESTS[id]
		if q.get("kind", "") in ["kill", "visit"] and Data.NPCS.has(q["target"]) and not spawned.has(q["target"]) \
				and not Data.NPCS[q["target"]].get("event_only", false):
			unmet.append("%s wants %s" % [id, q["target"]])
	none(unmet, "every quest's creature or person stands in some map")
	var absent: Array = []
	for id in Data.NPCS:
		if Data.NPCS[id].has("quests") and not spawned.has(id):
			absent.append(id)
	none(absent, "everyone who gives quests stands in some map")


## Nothing is left that no one can ever get or meet. Listed, not failed:
## the item and class plans add content ahead of the places that use it.
func test_data_reachable() -> void:
	var got := {}
	for id in Data.NPCS:
		for drop in Data.NPCS[id].get("drops", []):
			got[drop[0]] = true
		for item in Data.NPCS[id].get("sells", []):
			got[item] = true
	for id in Data.RECIPES:
		got[id] = true
	for item in Data.SHOP:
		got[item] = true
	for town in Data.SHOPS:
		for item in Data.SHOPS[town]:
			got[item] = true
	for id in Data.QUESTS:
		for key in ["item", "gives"]:
			if Data.QUESTS[id].has(key):
				got[Data.QUESTS[id][key]] = true
	for id in Data.CLASSES:
		for item in Data.CLASSES[id].get("inventory", {}):
			got[item] = true
		for slot in Data.CLASSES[id].get("equipment", {}):
			got[Data.CLASSES[id]["equipment"][slot]] = true
	for h in Data.HERBS:
		got[h[0]] = true
	for tile in World.GATHER:
		got[World.GATHER[tile]["item"]] = true
		got[World.GATHER[tile]["tool"]] = true
	var orphans: Array = []
	for id in Data.ITEMS:
		if not got.has(id) and not Data.ITEMS[id].has("army"):
			orphans.append(id)
	orphans.sort()
	print("    note: %d items that nothing sells, drops, makes, gives or starts with: %s" % [orphans.size(), ", ".join(orphans)])
	var maps: Dictionary = _index()
	var spawned := {}
	for name in maps:
		for s in MapLoader.load_file("res://maps/%s.json" % name).spawns:
			spawned[s["template"]] = true
	var unseen: Array = []
	for id in Data.NPCS:
		if not spawned.has(id) and not Data.NPCS[id].get("event_only", false):
			unseen.append(id)
	unseen.sort()
	print("    note: %d creatures and people that no map holds: %s" % [unseen.size(), ", ".join(unseen)])
	check(true, "the lists above are for reading")


const Content = preload("res://sim/content.gd")


## docs/ENGINE.md E1: every file of content/ is in the canonical form (what
## the C++ engine hashes), loads to what Data holds, and no table is lost.
func test_content_files() -> void:
	var tables := {}
	for f in DirAccess.get_files_at("res://content"):
		if f.ends_with(".json"):
			tables[f.get_basename()] = true
	check(tables.size() >= 42, "content/ holds the tables, the outline and the areas (%d files)" % tables.size())
	var held := 0
	for name in tables:
		var all_float: bool = name == "outline"
		var text := FileAccess.get_file_as_string("res://content/%s.json" % name)
		var v = Content.table(name, all_float)
		var depth := 3 if name in ["npcs", "items", "classes", "spells", "recipes", "quests", "profiles"] else (1 if name.begins_with("outline") else 2)
		check(Content.encode(v, depth, all_float) == text, "content/%s.json is in canonical form (tools/export_content.gd's)" % name)
		held += 1
	var loaded: Array = [Data.NPCS, Data.ITEMS, Data.CLASSES, Data.SPELLS]
	var names: Array = ["npcs", "items", "classes", "spells"]
	for i in range(loaded.size()):
		check(Content.same(loaded[i], Content.table(names[i])), "Data.%s is its file" % names[i].to_upper())
	check(Content.same(Data.NPCS["rat"]["gold"], [0, 2]) and typeof(Data.NPCS["rat"]["level"]) == TYPE_INT, "whole numbers load as integers, not floats")


## content/profiles.json: every option names an action and inputs that exist, and the rest options carry the constants.
func test_profiles_table() -> void:
	var bad: Array = []
	for profile in Profiles.PROFILES:
		for package in Profiles.PROFILES[profile]:
			for o in Profiles.PACKAGES[package]:
				for c in o["why"]:
					if not (_has_static(Inputs, c[0]) or _has_static(CreatureInputs, c[0])):
						bad.append("%s.%s: input %s" % [package, o["name"], c[0]])
	none(bad, "every consideration of the profiles names an input")
	var rest: Dictionary = {}
	for o in Profiles.PACKAGES["rest"]:
		rest[o["name"]] = o
	check(is_equal_approx(float(rest["rest"]["why"][0][2]), Profiles.REST_BELOW), "the rest option carries REST_BELOW")
	check(is_equal_approx(float(rest["keep_resting"]["why"][1][2]), Profiles.REST_UNTIL), "keep_resting carries REST_UNTIL")
	var reasoner = load("res://sim/ai/reasoner.gd")
	var acts: Dictionary = Profiles._DOC["activities"]
	for name in acts:
		check(reasoner.ACTIONS[name].ACTIVITY == acts[name], "the activity of %s is %s" % [name, acts[name]])
	check(acts.size() == reasoner.ACTIONS.size(), "profiles.json names every adventurer action's activity")
	check(Profiles.SETTINGS["adventurer"]["inertia"] == 1.2 and Profiles.PROFILES["beast"] == ["creature"], "the adventurer keeps its inertia, the beast its package")


func _has_static(script: GDScript, name: String) -> bool:
	for m in script.get_script_method_list():
		if m["name"] == name:
			return true
	return false

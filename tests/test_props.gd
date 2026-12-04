extends "res://tests/base.gd"
## Props on maps (docs/MAPS.md 3.1, sim/props.gd): placing them, what they
## block, reading and writing them, and the shipped maps' props. Each check
## says what it proves.

const Props = preload("res://sim/props.gd")

const TESTS: Array[String] = [
	"test_props_kinds",
	"test_city_wall_on_the_moor",
	"test_town_service_buildings",
	"test_props_place",
	"test_props_blocking",
	"test_props_round_trip",
	"test_props_shipped_maps",
	"test_props_tree_kinds",
	"test_maps_index",
	"test_props_dungeons",
	"test_maps_new_places",
	"test_maps_city_gates",
	"test_town_dressing",
]


## A city's gates never ask for a level (MAPS 8): a level 1 character walks
## from the moor through the south gate into the High Square, and the rules
## refuse none of the moor's city gates; a dungeon's way down still does.
func test_maps_city_gates() -> void:
	var w = bare_world(["thornhold_moor", "thornhold", "thornhold_keep", "thornhold_harbour", "thornhold_lowtown", "undercroft_1"])
	var p = w.player
	p.level = 1
	var gates := 0
	for at in w.map.exits:
		var e: Dictionary = w.map.exits[at]
		if e["kind"] == "city":
			gates += 1
			check(not w._refuse_entry(e), "the gate to %s asks no level" % e["to"])
	check(gates == 4, "the moor's city has four gates", str(gates))
	var low = w.zones["thornhold_lowtown"]["map"]
	for at in low.exits:
		if low.exits[at]["kind"] == "entrance":
			check(w._refuse_entry(low.exits[at]), "the way down to the Undercroft still asks a level")
	# Walk through the south gate.
	var south := Vector2i(-1, -1)
	for at in w.map.exits:
		if w.map.exits[at]["kind"] == "city" and w.map.exits[at]["to"] == "thornhold":
			south = at
	p.pos = south + Vector2i(0, 1)
	w.occupancy[p.pos] = p.id
	walk_to(w, south)
	check(p.zone == "thornhold", "a level 1 character walks into the High Square", p.zone)


## The first new places (docs/MAPS.md 11), in the shipped maps: the
## Undercroft is entered inside Thornhold's walls; the Bog Warrens have two
## ways in from Mirefen, each leading to its own stairs on floor 1 and back;
## the vault guard waits on the Undercroft's last floor with the Gutter King;
## Old Nettle's hut stands in her room with its door open.
func test_maps_new_places() -> void:
	var lowtown = MapLoader.load_zone("thornhold_lowtown")
	var ins: Array = []
	for at in lowtown.exits:
		if lowtown.exits[at]["kind"] == "entrance":
			ins.append(at)
	check(ins.size() == 1 and lowtown.exits[ins[0]]["to"] == "undercroft_1" and lowtown.is_safe(ins[0]) and Props.door("crypt", lowtown.prop_on(ins[0] - Vector2i(0, 1))) == ins[0],
		"the Undercroft is entered by the crypt's door in Thornhold's Low Town")
	var mirefen = MapLoader.load_zone("mirefen")
	var floor1 = MapLoader.load_zone("bog_warrens_1")
	var ways := 0
	for at in mirefen.exits:
		var e: Dictionary = mirefen.exits[at]
		if e["kind"] == "entrance" and e["to"] == "bog_warrens_1":
			ways += 1
			var back: Dictionary = floor1.exits.get(e["at"], {})
			check(back.get("to", "") == "mirefen" and back.get("at", Vector2i(-1, -1)) == at, "the Bog Warrens' way in at %s leads back out where it came in" % at)
	check(ways == 2, "the Bog Warrens have two ways in from Mirefen", str(ways))
	var vaults = MapLoader.load_zone("undercroft_2")
	var who: Array = []
	for s in vaults.spawns:
		who.append(s["template"])
	check(who.has("vault_guard") and who.has("gutter_king"), "the Old Vaults hold the vault guard and the Gutter King", str(who))
	var hollow = MapLoader.load_zone("bog_warrens_2")
	var huts: Array = []
	for at in hollow.props:
		if hollow.props[at] == "hut":
			huts.append(at)
	check(huts.size() == 1 and not hollow.is_blocked(Props.door("hut", huts[0])), "Old Nettle's hut stands with its door open")
	# MAPS 13: the Wreckers' Cave, the Shoal Isles, the Coiled Temple.
	var leads := func(zone: String, kind: String, to: String) -> bool:
		var m = MapLoader.load_zone(zone)
		for at in m.exits:
			if m.exits[at]["kind"] == kind and m.exits[at]["to"] == to:
				return true
		return false
	check(leads.call("wreckers_strand", "entrance", "wreckers_cave_1"), "the Wreckers' Cave is entered from the Wreckers' Strand")
	check(leads.call("the_outer_shoals", "entrance", "coiled_temple_1"), "the Coiled Temple is entered from the Outer Shoals")
	check(leads.call("gullhaven_isle", "dock", "the_strait") and leads.call("the_strait", "dock", "gullhaven_isle"), "Gullhaven's dock and the Strait lead to each other")
	check(leads.call("gullhaven_isle", "gate", "the_outer_shoals") and leads.call("the_outer_shoals", "gate", "gullhaven_isle"), "the two isles are joined across the sand bar")
	var gull = MapLoader.load_zone("gullhaven_isle")
	check(gull.harbour and gull.town == "Gullhaven" and gull.landmass == "shoal_isles", "Gullhaven is a harbour town on the Shoal Isles")
	var lit := 0
	for at in MapLoader.load_zone("wreckers_cave_2").props.values():
		if at == "lantern":
			lit += 1
	check(lit >= 1, "the false lights burn in the Wreckers' Hall", str(lit))


## Dungeons dressed by theme (sim/dungeon_gen.gd _dress), on freshly built
## floors of every dungeon: every floor tile stays reachable from the stairs
## up; at most MAX_LIGHTS lights; wall lights hang on a wall with floor
## below; nothing blocking stands on stairs or a creature's spot; and each
## theme shows its own things.
func test_props_dungeons() -> void:
	const DungeonGen = preload("res://sim/dungeon_gen.gd")
	const WorldSpec = preload("res://sim/world_spec.gd")
	var seen_by_theme := {}
	var k := 0
	for id in WorldSpec.DUNGEONS:
		for n in range(1, WorldSpec.DUNGEONS[id]["floors"].size() + 1):
			k += 1
			var m = DungeonGen.generate(4000 + k, id, n, 48, 40, true)
			var theme: String = DungeonGen.theme_of(id, n)
			var kinds: Dictionary = seen_by_theme.get(theme, {})
			var floor_tiles := 0
			var start: Vector2i = m.spawn
			for y in range(m.height):
				for x in range(m.width):
					if not m.is_blocked(Vector2i(x, y)):
						floor_tiles += 1
			check(DungeonGen._reachable(m, start) == floor_tiles, "%s %d: every open tile can be reached" % [id, n])
			var lights := 0
			for at in m.props:
				var kind: String = m.props[at]
				kinds[kind] = true
				if kind in DungeonGen.LIGHTS:
					lights += 1
				if kind == "torch_wall":
					check(m.get_tile(at) == Tiles.WALL and m.get_tile(at + Vector2i(0, 1)) != Tiles.WALL, "%s %d: a wall torch hangs on a wall over the floor" % [id, n])
			check(lights <= DungeonGen.MAX_LIGHTS, "%s %d: %d lights at most" % [id, n, DungeonGen.MAX_LIGHTS], str(lights))
			for s in m.spawns:
				check(not m.is_blocked(s["pos"]), "%s %d: nothing stands on the %s" % [id, n, s["template"]])
			check(not m.is_blocked(m.spawn), "%s %d: the stairs up are clear" % [id, n])
			if m.has_meta("down"):
				check(not m.is_blocked(m.get_meta("down")), "%s %d: the stairs down are clear" % [id, n])
			seen_by_theme[theme] = kinds
	for theme in DungeonGen.THEMES:
		var t: Dictionary = DungeonGen.THEMES[theme]
		for kind in t["edge"] + t["flat"]:
			check(seen_by_theme.get(theme, {}).has(kind), "the %s theme shows its %s" % [theme, kind], str(seen_by_theme.get(theme, {}).keys()))


## The world's index (maps/world.json "zones", docs/SPEED.md S7c): one entry
## per map, each agreeing with its map file (levels, town, creatures,
## links), so the far world can trust it without loading the map; and a
## zone loads on demand by name.
func test_maps_index() -> void:
	var index: Dictionary = MapLoader.index()
	var zones: Dictionary = index.get("zones", {})
	check(zones.size() == index["maps"].size(), "every map has a zone entry", "%d of %d" % [zones.size(), index["maps"].size()])
	for name in index["maps"]:
		var m = MapLoader.load_zone(name)
		check(m != null, "%s loads on demand" % name)
		if m == null:
			continue
		var info: Dictionary = MapLoader.zone_info(name)
		var now = JSON.parse_string(JSON.stringify(MapLoader.summary(m)))
		check(JSON.stringify(info) == JSON.stringify(now), "%s: the index agrees with the map (rebuild with tools/build_maps.gd)" % name)
		for to in info.get("links", []):
			check(zones.has(to), "%s links to a known zone, %s" % [name, to])
	check(MapLoader.zone_info("no_such_place").is_empty(), "an unknown zone has no entry")
	check(MapLoader.load_zone("no_such_place") == null, "an unknown zone does not load")


## Which tree grows where (Props.TREE_KINDS, the Maps table the owner
## chose): every kind has pictures; the pick is fixed by position; over a
## field each biome shows its kinds in about their shares.
func test_props_tree_kinds() -> void:
	for tile in Props.TREE_KINDS:
		for biome in Props.TREE_KINDS[tile]:
			for c in Props.TREE_KINDS[tile][biome]:
				check(int(c[1]) > 0, "%s's share is positive" % c[0])
				check(FileAccess.file_exists("res://assets/world/%s_0.png" % c[0]), "the %s tree has a picture" % c[0])
	check(Props.tree_kind(Tiles.TREE, "forest", Vector2i(7, 9)) == Props.tree_kind(Tiles.TREE, "forest", Vector2i(7, 9)), "the pick is fixed")
	check(Props.tree_kind(Tiles.GRASS, "forest", Vector2i(7, 9)) == "", "grass grows no tree")
	var cases := [
		[Tiles.TREE, "meadow", {"broadleaf": 0.7, "tree": 0.3}],
		[Tiles.TREE, "forest", {"broadleaf": 0.6, "pine_tall": 0.25, "tree": 0.15}],
		[Tiles.TREE, "moor", {"broadleaf": 0.5, "pine_tall": 0.3, "dead": 0.2}],
		[Tiles.TREE, "desert", {"dead": 1.0}],
		[Tiles.TREE, "marsh", {"dead": 0.5, "broadleaf": 0.3, "tree": 0.2}],
		[Tiles.TREE, "volcanic", {"dead": 1.0}],
		[Tiles.PINE, "snow", {"pine_snow": 0.75, "bare_snow": 0.25}],
		[Tiles.PINE, "ice", {"pine_snow": 0.6, "bare_snow": 0.4}],
	]
	for case in cases:
		var counts := {}
		for y in range(60):
			for x in range(60):
				var k: String = Props.tree_kind(case[0], case[1], Vector2i(x, y))
				counts[k] = int(counts.get(k, 0)) + 1
		check(counts.size() == case[2].size(), "%s grows only its kinds" % case[1], str(counts))
		for k in case[2]:
			var share: float = float(counts.get(k, 0)) / 3600.0
			check(absf(share - case[2][k]) < 0.05, "%s: %s about %.0f%%" % [case[1], k, case[2][k] * 100], "%.3f" % share)


## Every kind is well formed: its anchor is the bottom middle of its base,
## "blocks" is one of the three words, and a building's door is the tile just
## in front of the base, off it.
func test_props_kinds() -> void:
	for kind in Props.KINDS:
		var k: Dictionary = Props.KINDS[kind]
		var b: Array = k["base"]
		var w: int = int(b[2])
		var h: int = int(b[3])
		check(w >= 1 and h >= 1, "%s has a base" % kind)
		check(int(b[1]) == 1 - h, "%s's anchor is on its base's bottom row" % kind, str(b))
		check(int(b[0]) == -(w / 2), "%s's anchor is its bottom row's middle" % kind, str(b))
		check(k["blocks"] in ["all", "walk", "none"], "%s blocks all, walk or none" % kind, str(k["blocks"]))
		check(k.has("shadow"), "%s says whether it casts a shadow" % kind)
		if k.has("door"):
			var d: Vector2i = Props.door(kind, Vector2i(10, 10))
			check(not Props.footprint(kind, Vector2i(10, 10)).has(d), "%s's door is off its base" % kind)
			check(d.y == 11, "%s's door is in front of it" % kind, str(d))


## Placing: a prop covers its whole base; another cannot overlap it, stand off
## the map or be of an unknown kind; removing frees every tile.
func test_props_place() -> void:
	var m = GameMap.new(20, 20)
	check(m.add_prop("house_m", Vector2i(8, 8)), "a house can be placed")
	for t in Props.footprint("house_m", Vector2i(8, 8)):
		check(m.prop_on(t) == Vector2i(8, 8), "every tile of the house's base belongs to it", str(t))
	check(m.prop_on(Vector2i(8, 9)) == Vector2i(-1, -1), "the tile in front of the house is free")
	check(not m.add_prop("well", Vector2i(7, 7)), "a well cannot stand inside the house")
	check(not m.add_prop("temple", Vector2i(1, 1)), "a temple cannot hang off the map")
	check(not m.add_prop("no_such_thing", Vector2i(3, 15)), "an unknown kind is refused")
	check(m.props.size() == 1, "refused props leave nothing behind", str(m.props))
	m.add_prop("well", Vector2i(15, 15))
	check(m.props_in(Rect2i(0, 0, 10, 10)) == [Vector2i(8, 8)], "props_in finds the props anchored in a rectangle")
	check(m.props_in(Rect2i(12, 12, 8, 8)) == [Vector2i(15, 15)], "and only those")
	m.remove_prop(Vector2i(15, 15))
	m.remove_prop(Vector2i(8, 8))
	check(m.props.is_empty() and m.prop_on(Vector2i(7, 7)) == Vector2i(-1, -1), "removing frees the base")
	check(not m.is_blocked(Vector2i(7, 7)), "removing lets people walk there again")


## What props block: "all" stops walking and sight, "walk" stops only
## walking, "none" stops nothing. A character cannot walk into a well.
func test_props_blocking() -> void:
	var m = GameMap.new(20, 20)
	m.add_prop("house_s", Vector2i(5, 5))
	m.add_prop("well", Vector2i(10, 5))
	m.add_prop("crop_bed", Vector2i(12, 5))
	check(m.is_blocked(Vector2i(4, 4)) and m.blocks_sight(Vector2i(4, 4)), "a house blocks walking and sight")
	check(m.is_blocked(Vector2i(10, 5)) and not m.blocks_sight(Vector2i(10, 5)), "a well blocks walking, not sight")
	check(not m.is_blocked(Vector2i(12, 5)) and not m.blocks_sight(Vector2i(12, 5)), "a crop bed blocks nothing")
	check(not m.is_blocked(Props.door("house_s", Vector2i(5, 5))), "a house's door tile is open")
	var w = open_world()
	w.map.add_prop("well", Vector2i(7, 5))
	walk_to(w, Vector2i(9, 5))
	check(w.player.pos.x < 7, "walking east stops at the well", str(w.player.pos))
	# Line of sight (World.has_los): a house stops it, a well does not.
	var s = open_world()
	check(s.has_los(Vector2i(2, 12), Vector2i(12, 12)), "open ground: the line is clear")
	s.map.add_prop("well", Vector2i(7, 12))
	check(s.has_los(Vector2i(2, 12), Vector2i(12, 12)), "you can see and shoot over a well")
	s.map.add_prop("house_s", Vector2i(7, 15))
	check(not s.has_los(Vector2i(2, 14), Vector2i(12, 14)), "a house stops the line")


## Reading and writing: props survive a round trip, in a fixed order; a map
## with none writes no "props" (old files are unchanged); an unknown kind in
## a file is left out instead of failing the map.
func test_props_round_trip() -> void:
	var m = GameMap.new(20, 20)
	m.add_prop("well", Vector2i(10, 12))
	m.add_prop("stall", Vector2i(3, 4))
	m.add_prop("house_s", Vector2i(15, 4))
	var d: Dictionary = MapLoader.to_dict(m)
	check(d.get("props", []) == [["stall", 3, 4], ["house_s", 15, 4], ["well", 10, 12]], "props are written row by row", str(d.get("props")))
	var copy = MapLoader.from_dict(JSON.parse_string(JSON.stringify(d)))
	check(copy.props == m.props, "props survive a round trip", str(copy.props))
	check(copy.is_blocked(Vector2i(15, 4)), "a loaded prop still blocks")
	check(not MapLoader.to_dict(GameMap.new(5, 5)).has("props"), "a map without props writes none")
	d["props"].append(["no_such_thing", 1, 1])
	var odd = MapLoader.from_dict(JSON.parse_string(JSON.stringify(d)))
	check(odd != null and odd.props.size() == 3, "an unknown kind is left out, the map still loads")


## The shipped maps: every prop is known and stands wholly on its map; no
## exit, spawn point or start sits under a blocking prop; every building's
## door can be walked on.
func test_props_shipped_maps() -> void:
	var maps: Dictionary = all_maps()
	for name in maps:
		var m = maps[name]
		var raw = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s.json" % name))
		check(raw.get("props", []).size() == m.props.size(), "%s: every prop in the file was placed" % name)
		for at in m.exits:
			check(not m.is_blocked(at) or m.prop_on(at) == Vector2i(-1, -1), "%s: no prop on the exit at %s" % [name, at])
		check(m.prop_on(m.spawn) == Vector2i(-1, -1) or not m.is_blocked(m.spawn), "%s: the start is clear of props" % name)
		for s in m.spawns:
			var p: Vector2i = s["pos"]
			check(m.prop_on(p) == Vector2i(-1, -1) or not m.is_blocked(p), "%s: no prop on the spawn at %s" % [name, p])
		for at in m.props:
			var door: Vector2i = Props.door(m.props[at], at)
			if door.x >= 0:
				check(not m.is_blocked(door), "%s: the door of the %s at %s is open" % [name, m.props[at], at])


## POLISH PO21: each dressed town has its lights (props whose art gives
## light, which the night keeps at full strength), nothing stands on a spawn,
## an exit or a person's front, and every spawn and exit is still reachable
## from the square.
func test_town_dressing() -> void:
	var TownDressing = preload("res://sim/town_dressing.gd")
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/props/index.json"))
	var props: Dictionary = index.get("props", index)
	for kind in ["torch_stand", "brazier"]:
		check(props[kind].has("light"), "%s gives light" % kind)
	for id in TownDressing.DRESSED:
		var m = MapLoader.load_zone(id)
		check(m != null, "%s loads" % id)
		if m == null:
			continue
		var lights := 0
		for at in m.props:
			if m.props[at] in ["torch_stand", "brazier"]:
				lights += 1
				check(not m.exits.has(at), "%s: no light on an exit at %s" % [id, at])
		check(lights >= 8, "%s has lights (%d)" % [id, lights])
		var seen := {m.spawn: true}
		var queue: Array[Vector2i] = [m.spawn]
		var i := 0
		while i < queue.size():
			var p: Vector2i = queue[i]
			i += 1
			for d in TownDressing.DIRS:
				if not seen.has(p + d) and not m.is_blocked(p + d):
					seen[p + d] = true
					queue.append(p + d)
		for s in m.spawns:
			check(not m.is_blocked(s["pos"]), "%s: nothing stands on %s at %s" % [id, s["template"], s["pos"]])
			if m.safe_rect.has_point(s["pos"]):
				check(seen.has(s["pos"]), "%s: %s at %s can be reached from the square" % [id, s["template"], s["pos"]])
		for at in m.exits:
			check(seen.has(at) or not m.safe_rect.grow(3).has_point(at), "%s: the exit at %s can be reached" % [id, at])


## Thornhold's wall on its moor (DECISIONS 55): a ring of wall and towers that
## blocks, four gates that do not, and a way through each.
func test_town_service_buildings() -> void:
	var MapLoader = preload("res://sim/map_loader.gd")
	var MapGen = preload("res://sim/map_gen.gd")
	var WorldSpec = preload("res://sim/world_spec.gd")
	var towns := 0
	for id in WorldSpec.AREAS:
		var spec: Dictionary = WorldSpec.AREAS[id]
		if str(spec.get("town", "")) == "" or spec.has("city") or str(spec["town"]).ends_with("Camp") or not spec.has("folk"):
			continue
		var m = MapLoader.load_file("res://maps/%s.json" % id)
		if m == null or m.kind != "area" or m.biome == "city":
			continue
		var reach: Dictionary = MapGen.reachable(m, m.spawn)
		var done := {}
		for who in MapGen.TOWN_BUILDINGS:
			if not spec["folk"].has(who):
				continue
			var kind: String = MapGen.TOWN_BUILDINGS[who][0]
			if done.has(kind):
				continue
			done[kind] = true
			towns += 1
			var door := Vector2i(-1, -1)
			for at in m.props:
				if str(m.props[at]) == kind:
					door = Props.door(kind, at)
			check(door.x >= 0, "%s has its %s" % [id, kind])
			if door.x < 0:
				continue
			var stands := false
			for sp in m.spawns:
				if str(sp["template"]) == who and sp["pos"] == door:
					stands = true
			check(stands, "%s: the %s stands at the %s's door" % [id, who, kind])
			check(not m.is_blocked(door) and reach.has(door), "%s: the %s's door can be reached" % [id, kind])
	check(towns >= 20, "the towns' buildings were checked (%d)" % towns)


func test_city_wall_on_the_moor() -> void:
	var MapLoader = preload("res://sim/map_loader.gd")
	var m = MapLoader.load_file("res://maps/thornhold_moor.json")
	check(m != null, "the moor loads")
	if m == null:
		return
	var walls := 0
	var towers := 0
	var gates: Array[Vector2i] = []
	for at in m.props:
		match str(m.props[at]):
			"town_wall": walls += 1
			"town_tower": towers += 1
			"town_gate": gates.append(at)
	check(gates.size() == 4 and towers >= 4 and walls > 40, "four gates, towers and a run of wall (%d, %d, %d)" % [gates.size(), towers, walls])
	for g in gates:
		check(not m.is_blocked(g), "a gate does not block (%s)" % str(g))
	for at in m.props:
		if str(m.props[at]) in ["town_wall", "town_tower"]:
			check(m.is_blocked(at), "a wall piece blocks (%s)" % str(at))
			break

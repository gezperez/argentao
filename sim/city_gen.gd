extends RefCounted
## A capital's districts, laid out by hand (docs/MAPS.md section 8): each a
## map of its own, joined to its neighbours edge to edge, walled on its outer
## sides with one gate out to the moor. Buildings are props standing on their
## plot, with wall tiles under them (so a building reads as solid even before
## it has a picture) and their person at the door.
##
## A layout's parts, [kind, x, y, w, h, extra]:
##   "street"  road; "paving" the square's stones; "dirt"; "water"
##   "building" extra = [prop kind, person or "", look or ""]: the prop's base
##             stands at the bottom middle of the plot, its door just below
##   "pier"    walkable planks over the water (dirt + boardwalk props)
##   "grave"   a graveyard: headstones in rows
##   "garden"  crop beds; "yard" dirt (things on it are listed in "props")
## "props": [kind, x, y] placed by anchor; "folk": [template, x, y] standing
## about (townsfolk); "gate": [side, along]; "outer": the walled sides.

const GameMap = preload("res://sim/game_map.gd")
const Tiles = preload("res://sim/tiles.gd")
const Props = preload("res://sim/props.gd")
const WorldSpec = preload("res://sim/world_spec.gd")

const W := 60
const H := 44
## Tiles at each end of an inner edge kept closed (as MapGen.EDGE_CORNER).
const CORNER := 3

const LAYOUTS := {
	# Thornhold, the Concord capital (docs/maps/thornhold-plan.png).
	"thornhold_keep": {
		"outer": ["north", "west"], "gate": ["north", 30],
		"parts": [
			["street", 28, 0, 4, 44], ["street", 0, 26, 60, 3],
			["building", 24, 6, 12, 9, ["keep", "marshal", ""]],
			["building", 6, 8, 12, 6, ["barracks", "concord_guard", ""]],
			["yard", 5, 31, 16, 9], ["garden", 24, 32, 8, 7],
			["building", 36, 32, 8, 6, ["armoury", "", ""]],
			["building", 40, 6, 6, 5, ["house_m", "", ""]], ["building", 48, 6, 6, 5, ["house_m", "", ""]],
			["building", 40, 15, 6, 5, ["house_m", "", ""]], ["building", 48, 15, 6, 5, ["house_s", "", ""]],
			["building", 47, 32, 6, 5, ["house_m", "", ""]],
		],
		"props": [
			["training_dummy", 7, 33], ["training_dummy", 10, 33], ["training_dummy", 13, 33], ["training_dummy", 16, 33],
			["weapon_rack", 7, 37], ["weapon_rack", 9, 37], ["barrel", 18, 38], ["crate", 19, 38],
			["lamp_post", 27, 25], ["lamp_post", 32, 29], ["well", 33, 22],
		],
		"folk": [["citizen", 30, 20]],
	},
	"thornhold_harbour": {
		"outer": ["north", "east"], "gate": ["east", 35],
		"parts": [
			["water", 38, 1, 21, 26],
			["pier", 38, 7, 14, 2], ["pier", 38, 17, 14, 2],
			["street", 0, 26, 38, 3], ["street", 28, 29, 4, 15], ["street", 32, 1, 6, 26], ["street", 32, 34, 28, 3],
			["building", 22, 12, 8, 6, ["harbour_office", "harbour_master", ""]],
			["building", 3, 4, 12, 7, ["warehouse", "", ""]], ["building", 3, 14, 12, 7, ["warehouse", "", ""]],
			["yard", 17, 4, 12, 5],
			["building", 46, 28, 4, 4, ["lighthouse", "", ""]],
			["building", 4, 32, 6, 5, ["house_m", "", ""]], ["building", 12, 32, 6, 5, ["house_m", "", ""]],
			["building", 36, 37, 6, 4, ["house_s", "", ""]],
		],
		"props": [
			["ship", 47, 5], ["ship", 47, 22],
			["crate", 18, 5], ["crate", 20, 5], ["barrel", 22, 5], ["barrel", 24, 6], ["crate", 26, 7],
			["crate", 36, 10], ["barrel", 36, 20], ["lamp_post", 31, 25], ["lamp_post", 37, 33],
		],
		"folk": [["porter", 20, 27], ["porter", 34, 12], ["fisher", 45, 8], ["fisher", 45, 17]],
		# The dock to the Strait: the end of the first pier, and where you land.
		"dock": [51, 7, 50, 7],
	},
	"thornhold_lowtown": {
		"outer": ["west", "south"], "gate": ["west", 22],
		"parts": [
			["street", 0, 21, 60, 3], ["street", 28, 0, 4, 44],
			["building", 18, 11, 9, 6, ["inn_large", "cook", ""]],
			["building", 34, 12, 6, 5, ["workshop", "tailor", "tailor"]],
			["building", 44, 12, 7, 5, ["workshop", "carpenter", "carpenter"]],
			["yard", 52, 12, 6, 5],
			["building", 34, 28, 6, 5, ["workshop", "alchemist", "alchemist"]],
			["grave", 3, 29, 14, 11],
			["building", 11, 29, 4, 3, ["crypt", "", ""]],
			["building", 19, 31, 5, 4, ["chapel", "", ""]],
			["building", 4, 4, 6, 5, ["house_m", "", ""]], ["building", 12, 4, 6, 5, ["house_s", "", ""]],
			["building", 4, 12, 6, 5, ["house_m", "", ""]], ["building", 34, 3, 6, 5, ["house_m", "", ""]],
			["building", 44, 3, 6, 5, ["house_s", "", ""]], ["building", 44, 28, 6, 5, ["house_m", "", ""]],
			["building", 52, 28, 6, 5, ["house_m", "", ""]],
			["garden", 44, 35, 14, 6],
		],
		"props": [["timber_stack", 54, 13], ["timber_stack", 54, 15], ["barrel", 27, 18], ["lamp_post", 27, 20], ["lamp_post", 32, 24]],
		"folk": [["citizen", 22, 25], ["child", 38, 25]],
		# The crypt's door is the way down (the Undercroft), and the postern in
		# the south wall the road to Kingsmeadow: [exit x, y, landing x, y].
		"crypt": true,
		"postern": [29, 43, 30, 42],
	},
	"thornhold": {
		"outer": ["east", "south"], "gate": ["south", 30],
		"parts": [
			["street", 0, 21, 18, 3], ["street", 28, 0, 4, 12], ["street", 28, 31, 4, 13],
			["paving", 18, 12, 24, 19],
			["building", 23, 2, 14, 9, ["great_temple", "healer", ""]],
			["building", 5, 13, 9, 6, ["bank_large", "banker", ""]],
			["building", 46, 13, 8, 6, ["shrine", "pardoner", ""]],
			["building", 5, 26, 8, 5, ["shop", "merchant", ""]],
			["building", 40, 3, 6, 5, ["house_m", "", ""]], ["building", 48, 3, 6, 5, ["house_m", "magician", ""]],
			["building", 6, 3, 6, 5, ["house_m", "", ""]], ["building", 44, 33, 6, 5, ["house_s", "", ""]],
			["building", 52, 33, 6, 5, ["house_m", "", ""]], ["building", 5, 34, 6, 5, ["house_m", "", ""]],
			["garden", 46, 23, 10, 6],
		],
		"props": [
			["landmark_tree", 30, 21],
			["stall", 21, 14], ["stall", 39, 14], ["stall", 21, 28], ["stall", 39, 28],
			["well", 25, 26], ["notice_board", 34, 13], ["fountain", 35, 25],
			["lamp_post", 18, 12], ["lamp_post", 41, 12], ["lamp_post", 18, 30], ["lamp_post", 41, 30],
		],
		"folk": [["concord_guard", 32, 41], ["citizen", 24, 19], ["citizen", 36, 18], ["child", 27, 23]],
		"spawn": [30, 24],
	},
}


## Builds district `id` from its layout and its WorldSpec.AREAS entry.
## Metas set for tools/build_maps.gd: "edge_open" (inner sides' walkable edge
## tiles), "gate" ([exit tile, landing tile]), and where it has them "dock",
## "postern" and "entrance" (the crypt's door, the dungeon's way in).
static func build(id: String, spec: Dictionary):
	var lay: Dictionary = LAYOUTS[id]
	var m = GameMap.new(W, H)
	m.name = id
	m.title = spec["title"]
	m.kind = "area"
	m.levels = Vector2i(int(spec["levels"][0]), int(spec["levels"][1]))
	m.biome = spec["biome"]
	m.town = spec["town"]
	m.side = spec.get("side", "")
	m.harbour = spec.get("harbour", false)
	m.landmass = spec["landmass"]
	m.grid = Vector2i(int(spec["grid"][0]), int(spec["grid"][1]))
	m.safe_rect = Rect2i(0, 0, W, H)
	var people: Array = []
	var crypt := Vector2i(-1, -1)
	for part in lay["parts"]:
		var r := Rect2i(int(part[1]), int(part[2]), int(part[3]), int(part[4]))
		match str(part[0]):
			"street":
				_fill(m, r, Tiles.ROAD)
			"paving":
				_fill(m, r, Tiles.FLOOR)
			"dirt", "yard":
				_fill(m, r, Tiles.DIRT)
			"water":
				_fill(m, r, Tiles.WATER)
			"pier":
				_fill(m, r, Tiles.DIRT)
				for y in range(r.position.y, r.end.y):
					for x in range(r.position.x, r.end.x):
						m.add_prop("boardwalk", Vector2i(x, y))
			"grave":
				for y in range(r.position.y + 1, r.end.y - 1, 2):
					for x in range(r.position.x + 1, r.end.x - 1, 2):
						m.add_prop("headstone", Vector2i(x, y))
			"garden":
				_fill(m, r, Tiles.DIRT)
				for y in range(r.position.y + 1, r.end.y - 1):
					for x in range(r.position.x + 1, r.end.x - 1):
						m.add_prop("crop_bed", Vector2i(x, y))
			"building":
				var what: Array = part[5]
				var kind: String = what[0]
				var b: Array = Props.KINDS[kind]["base"]
				var at := Vector2i(r.position.x + (int(part[3]) - int(b[2])) / 2 - int(b[0]), r.end.y - 1)
				for t in Props.footprint(kind, at):
					# Whatever lay there (a headstone in the graveyard) gives way.
					var under: Vector2i = m.prop_on(t)
					if under.x >= 0:
						m.remove_prop(under)
				for t in Props.footprint(kind, at):
					m.set_tile(t, Tiles.WALL)
				m.add_prop(kind, at)
				var door: Vector2i = Props.door(kind, at)
				var under_door: Vector2i = m.prop_on(door)
				if under_door.x >= 0:
					m.remove_prop(under_door)
				if m.get_tile(door) == Tiles.WALL or m.get_tile(door) == Tiles.WATER:
					m.set_tile(door, Tiles.DIRT)
				if str(what[1]) != "":
					people.append([str(what[1]), door])
				if kind == "crypt":
					crypt = door
	for p in lay.get("props", []):
		m.add_prop(str(p[0]), Vector2i(int(p[1]), int(p[2])))
	# The walls on the outer sides, and the gate in one of them.
	for side in lay["outer"]:
		for i in range(W if side in ["north", "south"] else H):
			m.set_tile(_edge_tile(side, i), Tiles.WALL)
	var g: Array = lay["gate"]
	var gate: Vector2i = _edge_tile(str(g[0]), int(g[1]))
	for o in [-1, 0, 1]:
		var t: Vector2i = _edge_tile(str(g[0]), int(g[1]) + o)
		m.set_tile(t, Tiles.ROAD)
	m.set_meta("gate", [gate, gate - WorldSpec.SIDES[str(g[0])]])
	if lay.has("dock"):
		var d: Array = lay["dock"]
		m.set_meta("dock", [Vector2i(int(d[0]), int(d[1])), Vector2i(int(d[2]), int(d[3]))])
	if lay.has("postern"):
		var pt: Array = lay["postern"]
		var exit := Vector2i(int(pt[0]), int(pt[1]))
		m.set_tile(exit, Tiles.ROAD)
		m.set_meta("postern", [exit, Vector2i(int(pt[2]), int(pt[3]))])
	if lay.get("crypt", false) and crypt.x >= 0 and spec.get("dungeon", "") != "":
		m.set_tile(crypt, Tiles.STAIRS)
		m.set_meta("entrance", crypt)
	# The inner sides are open wherever both can be walked: build_maps.gd
	# keeps the crossings that line up with walkable tiles next door.
	var edge_open := {}
	for side in WorldSpec.neighbours(id):
		var tiles: Array = []
		var length: int = W if side in ["north", "south"] else H
		for i in range(length):
			var t: Vector2i = _edge_tile(side, i)
			# Never at a corner, as between areas.
			if i < CORNER or i >= length - CORNER:
				m.set_tile(t, Tiles.WALL)
			elif not m.is_blocked(t):
				tiles.append(t)
		edge_open[side] = tiles
	m.set_meta("edge_open", edge_open)
	# Where you wake or arrive: the layout's spot, else just inside the gate.
	var s: Array = lay.get("spawn", [])
	m.spawn = Vector2i(int(s[0]), int(s[1])) if not s.is_empty() else gate - WorldSpec.SIDES[str(g[0])] * 2
	# The people: each service at its door, townsfolk where the layout says.
	for p in people:
		m.spawns.append({"template": p[0], "pos": p[1]})
	for f in lay.get("folk", []):
		m.spawns.append({"template": str(f[0]), "pos": Vector2i(int(f[1]), int(f[2]))})
	return m


static func _fill(m, r: Rect2i, tile: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			m.set_tile(Vector2i(x, y), tile)


## The `i`-th tile along side `side` of a district.
static func _edge_tile(side: String, i: int) -> Vector2i:
	match side:
		"north":
			return Vector2i(i, 0)
		"south":
			return Vector2i(i, H - 1)
		"west":
			return Vector2i(0, i)
		_:
			return Vector2i(W - 1, i)

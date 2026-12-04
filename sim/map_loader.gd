extends RefCounted
## Reads and writes maps as JSON files, one character per tile.
##
##   .  grass     ,  dirt     ~  water     T  tree      =  road
##   #  wall      _  floor    >  stairs    <  stairs up   o  ore rock
##   p  paving   q  street setts   k  quay planks

const GameMap = preload("res://sim/game_map.gd")
const Tiles = preload("res://sim/tiles.gd")

const CHARS := {
	".": Tiles.GRASS, ",": Tiles.DIRT, "~": Tiles.WATER, "T": Tiles.TREE,
	"#": Tiles.WALL, "_": Tiles.FLOOR, ">": Tiles.STAIRS, "o": Tiles.ORE,
	"=": Tiles.ROAD, "<": Tiles.STAIRS_UP, "*": Tiles.SNOW, "^": Tiles.PINE, ":": Tiles.SAND, "%": Tiles.ASH, "!": Tiles.LAVA,
	"b": Tiles.BRONZE_ORE, "s": Tiles.SILVER_ORE, "g": Tiles.GOLD_ORE, "h": Tiles.HERB,
	"p": Tiles.PAVING, "q": Tiles.STREET, "k": Tiles.PLANKS,
}


static func from_dict(d: Dictionary):
	var rows: Array = d.get("rows", [])
	if rows.is_empty():
		return null
	var m = GameMap.new(str(rows[0]).length(), rows.size())
	m.name = str(d.get("name", "overworld"))
	m.title = str(d.get("title", m.name))
	m.kind = str(d.get("kind", "area"))
	m.levels = _vec(d.get("levels", [0, 0]))
	m.biome = str(d.get("biome", ""))
	m.town = str(d.get("town", ""))
	m.landmass = str(d.get("landmass", ""))
	m.harbour = bool(d.get("harbour", false))
	m.side = str(d.get("side", ""))
	m.grid = _vec(d.get("grid", [-1, -1]))
	m.dungeon = str(d.get("dungeon", ""))
	m.floor = int(d.get("floor", 0))
	for y in range(m.height):
		var row: String = str(rows[y])
		for x in range(m.width):
			var tile: int = Tiles.WALL
			if x < row.length():
				tile = CHARS.get(row[x], Tiles.GRASS)
			m.set_tile(Vector2i(x, y), tile)
	var s: Array = d.get("safe", [0, 0, 0, 0])
	m.safe_rect = Rect2i(int(s[0]), int(s[1]), int(s[2]), int(s[3]))
	m.spawn = _vec(d.get("spawn", [0, 0]))
	for entry in d.get("spawns", []):
		m.spawns.append({"template": str(entry["template"]), "pos": _vec(entry["pos"])})
	for entry in d.get("exits", []):
		m.exits[_vec(entry["pos"])] = {"to": str(entry["to"]), "at": _vec(entry["at"]), "kind": str(entry.get("kind", "gate"))}
	# Props (docs/MAPS.md 3.1): [kind, x, y]. An unknown kind or a clash is
	# left out with a warning, so an old game never fails on a newer map.
	for entry in d.get("props", []):
		if not m.add_prop(str(entry[0]), Vector2i(int(entry[1]), int(entry[2]))):
			push_warning("map %s: prop %s left out" % [m.name, str(entry)])
	return m


static func to_dict(m) -> Dictionary:
	var letters := {}
	for ch in CHARS:
		letters[CHARS[ch]] = ch
	var rows: Array[String] = []
	for y in range(m.height):
		var row := ""
		for x in range(m.width):
			row += letters[m.get_tile(Vector2i(x, y))]
		rows.append(row)
	var spawns: Array = []
	for entry in m.spawns:
		spawns.append({"template": entry["template"], "pos": [entry["pos"].x, entry["pos"].y]})
	var exits: Array = []
	for at in m.exits:
		var e: Dictionary = m.exits[at]
		exits.append({"pos": [at.x, at.y], "to": e["to"], "at": [e["at"].x, e["at"].y], "kind": e.get("kind", "gate")})
	var props: Array = []
	for at in m.props:
		props.append([m.props[at], at.x, at.y])
	props.sort_custom(func(a, b): return a[2] < b[2] or (a[2] == b[2] and a[1] < b[1]))
	var out := {
		"name": m.name, "title": m.title, "kind": m.kind,
		"levels": [m.levels.x, m.levels.y], "biome": m.biome, "town": m.town, "landmass": m.landmass, "harbour": m.harbour, "side": m.side,
		"grid": [m.grid.x, m.grid.y], "dungeon": m.dungeon, "floor": m.floor,
		"safe": [m.safe_rect.position.x, m.safe_rect.position.y, m.safe_rect.size.x, m.safe_rect.size.y],
		"spawn": [m.spawn.x, m.spawn.y],
		"spawns": spawns, "exits": exits, "rows": rows,
	}
	if not props.is_empty():
		out["props"] = props
	return out


## What the far world needs of a zone without loading its map (docs/SPEED.md
## S7c point 2): written into maps/world.json "zones" by tools/build_maps.gd.
## "creatures" counts the map's spawns by template (townsfolk included);
## "links" are the zones its exits lead to, sorted.
static func summary(m) -> Dictionary:
	var creatures := {}
	for s in m.spawns:
		creatures[s["template"]] = int(creatures.get(s["template"], 0)) + 1
	var links: Array = []
	for at in m.exits:
		var to: String = m.exits[at]["to"]
		if not links.has(to):
			links.append(to)
	links.sort()
	return {
		"kind": m.kind, "landmass": m.landmass, "levels": [m.levels.x, m.levels.y],
		"town": m.town, "side": m.side, "biome": m.biome, "creatures": creatures, "links": links,
	}


## The world's index (maps/world.json), read once per folder and kept.
static var _index := {}


static func index(dir: String = "res://maps/") -> Dictionary:
	if not _index.has(dir):
		var data = JSON.parse_string(FileAccess.get_file_as_string(dir + "world.json"))
		_index[dir] = data if typeof(data) == TYPE_DICTIONARY else {}
	return _index[dir]


## A zone's entry in the index ({} when unknown): its summary, without its map.
static func zone_info(name: String, dir: String = "res://maps/") -> Dictionary:
	return index(dir).get("zones", {}).get(name, {})


## Loads one zone's map when it is wanted, or null. Nothing is kept here: the
## world holds the maps it has loaded and lets far ones go.
static func load_zone(name: String, dir: String = "res://maps/"):
	return load_file(dir + name + ".json")


## Returns the map, or null when the file is missing or malformed.
static func load_file(path: String):
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return null
	return from_dict(data)


static func save_file(m, path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(m), "\t"))
	f.close()
	return true


static func _vec(a) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

extends RefCounted
## The world's layout: areas on a grid, their towns and creatures, and the
## dungeons under them with their floors. This is the one place a designer
## edits; tools/build_maps.gd turns it into the files in maps/. The full
## design, including later phases, is docs/WORLD.md.

const START := "valemoor"
## Columns and rows of the world grid. Areas next to each other on the grid
## are joined by gates on the sides they share.
const GRID := Vector2i(5, 4)

## id -> area. "levels" is [min, max]: every creature placed here must be in
## that band. "folk" are the townsfolk placed in the town, in this order.
## "creatures" are [template, count]. "dungeon" is the id of the dungeon
## whose entrance lies in this area, or "".
const AREAS := {
	"valemoor": {
		"title": "Valemoor", "grid": [2, 2], "levels": [1, 3], "biome": "meadow", "town": "Valemoor",
		"folk": ["merchant", "banker", "warden", "smith"],
		"creatures": [["rat", 14], ["beetle", 10], ["wolf", 12], ["boar", 6]],
		"dungeon": "",
	},
	"southfields": {
		"title": "Southfields", "grid": [1, 2], "levels": [1, 3], "biome": "meadow", "town": "",
		"folk": [],
		"creatures": [["rat", 14], ["beetle", 12], ["wolf", 10]],
		"dungeon": "old_cellars",
	},
	"greywood": {
		"title": "Greywood", "grid": [3, 2], "levels": [3, 6], "biome": "forest", "town": "",
		"folk": [],
		"creatures": [["boar", 9], ["bandit", 12], ["spider", 8], ["bandit_archer", 6]],
		"dungeon": "spider_hollow",
	},
	"thornhold": {
		"title": "Thornhold", "grid": [2, 1], "levels": [5, 9], "biome": "moor", "town": "Thornhold",
		"folk": ["merchant", "banker"],
		"creatures": [["bandit", 8], ["bandit_archer", 6], ["hedge_mage", 7], ["skeleton", 9]],
		"dungeon": "sunken_crypt",
	},
}

## id -> dungeon. Floors go down in order; each floor's band starts higher
## than the one above it. The last floor holds the boss.
const DUNGEONS := {
	"old_cellars": {
		"title": "the Old Cellars", "floors": [
			{"levels": [1, 3], "rooms": 7, "creatures": ["rat", "beetle", "giant_rat"]},
			{"levels": [3, 5], "rooms": 8, "creatures": ["giant_rat", "cellar_spider"], "boss": "rat_matron"},
		],
	},
	"spider_hollow": {
		"title": "Spider Hollow", "floors": [
			{"levels": [4, 7], "rooms": 8, "creatures": ["cellar_spider", "spider"]},
			{"levels": [6, 9], "rooms": 8, "creatures": ["spider", "web_lurker"], "boss": "broodmother"},
		],
	},
	# One floor for now; docs/WORLD.md moves it to Barrow Hills with three.
	"sunken_crypt": {
		"title": "the Sunken Crypt", "floors": [
			{"levels": [9, 20], "rooms": 9, "creatures": ["skeleton", "ghoul", "wraith"], "boss": "bone_knight"},
		],
	},
}

## Where townsfolk stand, relative to the town centre, in "folk" order.
const FOLK_SPOTS: Array[Vector2i] = [Vector2i(3, -2), Vector2i(-4, -2), Vector2i(0, -4), Vector2i(6, 3), Vector2i(-6, 3)]

const SIDES := {"north": Vector2i(0, -1), "south": Vector2i(0, 1), "west": Vector2i(-1, 0), "east": Vector2i(1, 0)}
const OPPOSITE := {"north": "south", "south": "north", "west": "east", "east": "west"}


## The id of one floor of a dungeon (floors count from 1).
static func floor_id(dungeon: String, n: int) -> String:
	return "%s_%d" % [dungeon, n]


## side name -> neighbouring area id, for the sides of an area that touch another.
static func neighbours(area_id: String) -> Dictionary:
	var here: Array = AREAS[area_id]["grid"]
	var found := {}
	for other in AREAS:
		var there: Array = AREAS[other]["grid"]
		for side in SIDES:
			if int(here[0]) + SIDES[side].x == int(there[0]) and int(here[1]) + SIDES[side].y == int(there[1]):
				found[side] = other
	return found

extends RefCounted
## The world's layout: areas on a grid, their towns and creatures, and the
## dungeons under them with their floors. This is the one place a designer
## edits; tools/build_maps.gd turns it into the files in maps/. The full
## design, including later phases, is docs/WORLD.md.

## Where a new character begins: the castaways' camp on the Isle of First
## Light, the tutorial island (docs/WORLD.md 2.1).
const START := "wreck_beach"
## Landmasses: each is its own grid of areas. Areas next to each other on the
## same landmass are joined along the sides they share; landmasses are
## joined only by ship, from a harbour.
const LANDMASSES := {
	"isle": {"title": "the Isle of First Light", "grid": [3, 2]},
	"mainland": {"title": "the Mainland", "grid": [5, 4]},
}
## The Isle's level cap: a newcomer cannot pass this level before sailing.
const ISLE_CAP := 15

## id -> area. "levels" is [min, max]: every creature placed here must be in
## that band. "folk" are the townsfolk placed in the town, in this order.
## "creatures" are [template, count]. "dungeon" is the id of the dungeon
## whose entrance lies in this area, or "". "harbour" marks a town with a
## harbour master, from which ships sail to the other landmass.
const AREAS := {
	"wreck_beach": {
		"title": "Wreck Beach", "landmass": "isle", "grid": [1, 0], "levels": [1, 3], "biome": "coast",
		"town": "the Castaways' Camp", "folk": ["castaway_elder"],
		"creatures": [["shore_crab", 14], ["rat", 10]],
		"dungeon": "",
	},
	"valemoor": {
		"title": "Valemoor", "landmass": "isle", "grid": [1, 1], "levels": [1, 5], "biome": "meadow",
		"town": "Valemoor", "harbour": true,
		"folk": ["merchant", "banker", "warden", "smith", "harbour_master"],
		"creatures": [["rat", 10], ["beetle", 12], ["wolf", 12], ["greymane", 1]],
		"dungeon": "",
	},
	"southfields": {
		"title": "Southfields", "landmass": "isle", "grid": [0, 1], "levels": [3, 8], "biome": "meadow", "town": "",
		"folk": [],
		"creatures": [["wolf", 10], ["adder", 10], ["giant_rat", 8], ["boar", 8]],
		"dungeon": "old_cellars",
	},
	"greywood": {
		"title": "Greywood", "landmass": "isle", "grid": [2, 1], "levels": [6, 12], "biome": "forest", "town": "",
		"folk": [],
		"creatures": [["boar", 8], ["bandit", 12], ["spider", 8], ["bandit_archer", 6]],
		"dungeon": "spider_hollow",
	},
	# The Mainland's first town. Phase D gives it its region and re-bands it
	# to 15-20 with new creatures (docs/WORLD.md 2.2).
	"thornhold": {
		"title": "Thornhold", "landmass": "mainland", "grid": [1, 1], "levels": [9, 14], "biome": "moor",
		"town": "Thornhold", "harbour": true,
		"folk": ["merchant", "banker", "harbour_master", "marshal"],
		"creatures": [["bandit_archer", 8], ["hedge_mage", 8], ["skeleton", 10], ["ghoul", 4]],
		"dungeon": "sunken_crypt",
	},
}

## id -> dungeon. Floors go down in order; each floor's band starts higher
## than the one above it. The last floor holds the boss.
const DUNGEONS := {
	"old_cellars": {
		"title": "the Old Cellars", "floors": [
			{"levels": [3, 6], "rooms": 7, "creatures": ["giant_rat", "adder", "cellar_spider"]},
			{"levels": [5, 9], "rooms": 8, "creatures": ["giant_rat", "cellar_spider"], "boss": "rat_matron"},
		],
	},
	"spider_hollow": {
		"title": "Spider Hollow", "floors": [
			{"levels": [9, 12], "rooms": 8, "creatures": ["spider", "web_lurker"]},
			{"levels": [12, 15], "rooms": 8, "creatures": ["web_lurker"], "boss": "broodmother"},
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


## side name -> neighbouring area id, for the sides of an area that touch
## another area of the same landmass.
static func neighbours(area_id: String) -> Dictionary:
	var here: Array = AREAS[area_id]["grid"]
	var found := {}
	for other in AREAS:
		if AREAS[other]["landmass"] != AREAS[area_id]["landmass"]:
			continue
		var there: Array = AREAS[other]["grid"]
		for side in SIDES:
			if int(here[0]) + SIDES[side].x == int(there[0]) and int(here[1]) + SIDES[side].y == int(there[1]):
				found[side] = other
	return found

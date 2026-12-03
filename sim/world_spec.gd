extends RefCounted
## The world's layout: areas on a grid, their towns and creatures, and the
## dungeons under them with their floors. This is the one place a designer
## edits; tools/build_maps.gd turns it into the files in maps/. The full
## design, including later phases, is docs/WORLD.md.

## Where a new character begins: the castaways' camp on the Isle of First
## Light, the tutorial island (docs/WORLD.md 2.1).
const Content = preload("res://sim/content.gd")

const START := "wreck_beach"
## Landmasses: each is its own grid of areas. Areas next to each other on the
## same landmass are joined along the sides they share; landmasses are
## joined only by ship, from a harbour.
const LANDMASSES := {
	"isle": {"title": "the Isle of First Light", "grid": [3, 2]},
	"mainland": {"title": "the Mainland", "grid": [6, 5]},
	"black_isles": {"title": "the Black Isles", "grid": [1, 1]},
	# The sea between the landmasses (PLAN 7.10 M3): sailed with a ship.
	"the_sea": {"title": "the Sea", "grid": [3, 1]},
	"grounds_thornhold": {"title": "Thornhold's training grounds", "grid": [2, 1]},
	"grounds_saltmere": {"title": "Saltmere's training grounds", "grid": [2, 1]},
	"grounds_cinderfall": {"title": "Cinderfall's training grounds", "grid": [2, 1]},
	# A capital's districts (docs/MAPS.md 8), entered by its gates.
	"city_thornhold": {"title": "Thornhold", "grid": [2, 2]},
	# A mid-game island group in the Strait (docs/MAPS.md 13), by ship.
	"shoal_isles": {"title": "the Shoal Isles", "grid": [2, 1]},
}
## The Isle's level cap: a newcomer cannot pass this level before sailing.
const ISLE_CAP := 15

## id -> area. "levels" is [min, max]: every creature placed here must be in
## that band. "folk" are the townsfolk placed in the town, in this order.
## "creatures" are [template, count]. "dungeon" is the id of the dungeon
## whose entrance lies in this area, or "". "harbour" marks a town with a
## harbour master, from which ships sail to the other landmass.
static var AREAS: Dictionary = Content.table("areas")

## id -> dungeon. Floors go down in order; each floor's band starts higher
## than the one above it. The last floor holds the boss.
const DUNGEONS := {
	# Phase W step 7: dungeons for the new areas, each with a boss of its own.
	"rootdeep": {
		"title": "the Rootdeep", "floors": [
			{"levels": [22, 26], "rooms": 8, "creatures": ["cave_weaver", "thornback"]},
			{"levels": [24, 30], "rooms": 9, "creatures": ["wraith", "cave_weaver"], "boss": "rootwarden"},
		],
	},
	"highcrag_mines": {
		"title": "the Highcrag Mines", "floors": [
			{"levels": [28, 32], "rooms": 8, "mines": "silver", "creatures": ["rock_golem", "bone_guard"]},
			{"levels": [30, 34], "rooms": 9, "creatures": ["barrow_wight", "bone_guard"], "boss": "stone_foreman"},
		],
	},
	"sunken_tomb": {
		"title": "the Sunken Tomb", "floors": [
			{"levels": [34, 38], "rooms": 8, "creatures": ["tomb_mummy", "dune_stalker"]},
			{"levels": [36, 40], "rooms": 9, "creatures": ["tomb_mummy", "basilisk"], "boss": "sand_king"},
		],
	},
	"obsidian_vault": {
		"title": "the Obsidian Vault", "floors": [
			{"levels": [44, 48], "rooms": 8, "creatures": ["drake", "flame_wraith"]},
			{"levels": [46, 50], "rooms": 9, "mines": "gold", "creatures": ["flame_wraith", "infernal"], "boss": "obsidian_matriarch"},
		],
	},
	"thornhold_cellars": {
		"title": "the Mill Cellars", "floors": [
			{"levels": [3, 6], "rooms": 7, "creatures": ["giant_rat", "adder", "cellar_spider"]},
			{"levels": [5, 9], "mines": "bronze", "rooms": 8, "creatures": ["giant_rat", "cellar_spider"], "boss": "rat_matron"},
		],
	},
	"thornhold_hollow": {
		"title": "the Oakshade Burrows", "floors": [
			{"levels": [9, 12], "mines": "bronze", "rooms": 8, "creatures": ["spider", "web_lurker"]},
			{"levels": [12, 15], "rooms": 8, "creatures": ["web_lurker"], "boss": "broodmother"},
		],
	},
	"saltmere_cellars": {
		"title": "the Smugglers' Cellars", "floors": [
			{"levels": [3, 6], "rooms": 7, "creatures": ["giant_rat", "adder", "cellar_spider"]},
			{"levels": [5, 9], "mines": "bronze", "rooms": 8, "creatures": ["giant_rat", "cellar_spider"], "boss": "rat_matron"},
		],
	},
	"saltmere_hollow": {
		"title": "the Brine Hollow", "floors": [
			{"levels": [9, 12], "mines": "bronze", "rooms": 8, "creatures": ["spider", "web_lurker"]},
			{"levels": [12, 15], "rooms": 8, "creatures": ["web_lurker"], "boss": "broodmother"},
		],
	},
	"cinderfall_cellars": {
		"title": "the Kiln Cellars", "floors": [
			{"levels": [3, 6], "rooms": 7, "creatures": ["giant_rat", "adder", "cellar_spider"]},
			{"levels": [5, 9], "mines": "bronze", "rooms": 8, "creatures": ["giant_rat", "cellar_spider"], "boss": "rat_matron"},
		],
	},
	"cinderfall_hollow": {
		"title": "the Ashweb Hollow", "floors": [
			{"levels": [9, 12], "mines": "bronze", "rooms": 8, "creatures": ["spider", "web_lurker"]},
			{"levels": [12, 15], "rooms": 8, "creatures": ["web_lurker"], "boss": "broodmother"},
		],
	},
	"old_cellars": {
		"title": "the Old Cellars", "floors": [
			{"levels": [3, 6], "rooms": 7, "creatures": ["giant_rat", "adder", "cellar_spider"]},
			{"levels": [5, 9], "mines": "bronze", "rooms": 8, "creatures": ["giant_rat", "cellar_spider"], "boss": "rat_matron"},
		],
	},
	"spider_hollow": {
		"title": "Spider Hollow", "floors": [
			{"levels": [9, 12], "mines": "bronze", "rooms": 8, "creatures": ["spider", "web_lurker"]},
			{"levels": [12, 15], "rooms": 8, "creatures": ["web_lurker"], "boss": "broodmother"},
		],
	},
	"sunken_crypt": {
		"title": "the Sunken Crypt", "floors": [
			{"levels": [22, 26], "rooms": 8, "creatures": ["skeleton", "ghoul"]},
			{"levels": [26, 30], "mines": "silver", "rooms": 9, "creatures": ["wraith", "bone_guard"]},
			{"levels": [30, 34], "rooms": 9, "creatures": ["bone_guard", "barrow_wight"], "boss": "bone_knight"},
		],
	},
	"rime_caverns": {
		"title": "the Rime Caverns", "floors": [
			{"levels": [36, 40], "rooms": 9, "creatures": ["rime_crawler", "polar_bear", "frost_giant"]},
			{"levels": [40, 44], "mines": "gold", "rooms": 9, "creatures": ["ice_golem", "winter_shaman", "rime_hound"]},
			{"levels": [44, 50], "rooms": 10, "creatures": ["rime_hound", "ice_wyvern", "banshee"], "boss": "rime_wyrm"},
		],
	},
	"ember_deep": {
		"title": "the Ember Deep", "floors": [
			{"levels": [40, 44], "rooms": 9, "creatures": ["fire_imp", "magma_golem"]},
			{"levels": [44, 47], "rooms": 9, "creatures": ["drake", "ash_giant", "flame_wraith"]},
			{"levels": [47, 50], "mines": "gold", "rooms": 10, "creatures": ["elder_drake", "infernal"]},
			{"levels": [48, 54], "rooms": 6, "creatures": ["elder_drake", "infernal"], "boss": "ashen_dragon"},
		],
	},
	"drowned_hold": {
		"title": "the Drowned Hold", "floors": [
			{"levels": [44, 48], "rooms": 9, "creatures": ["cutthroat", "powder_gunner", "siren"]},
			{"levels": [48, 55], "rooms": 10, "creatures": ["corsair_captain", "drowned_one"], "boss": "leviathan"},
		],
	},
	"old_catacombs": {
		"title": "the Old Catacombs", "floors": [
			{"levels": [18, 22], "mines": "silver", "rooms": 8, "creatures": ["bone_rat", "skeleton"]},
			{"levels": [22, 26], "rooms": 9, "creatures": ["skeleton", "cave_weaver", "ghoul"], "boss": "catacomb_warden"},
		],
	},
	# MAPS step 7 (docs/MAPS.md 11). "in_town": the entrance stands inside
	# the area's town; "entrances": 2, a second way in (floor 1's second
	# stairs up); a floor's "theme" overrides the dungeon's; "guard" stands
	# alone in the room before the last (a mini-boss).
	"undercroft": {
		"title": "the Undercroft", "in_town": true, "floors": [
			{"levels": [15, 19], "rooms": 7, "theme": "sewer", "creatures": ["sewer_rat", "bone_rat", "bog_slime", "smuggler", "marsh_viper"]},
			{"levels": [18, 24], "rooms": 6, "theme": "crypt", "creatures": ["skeleton", "bone_rat", "ghoul"], "guard": "vault_guard", "boss": "gutter_king"},
		],
	},
	"bog_warrens": {
		"title": "the Bog Warrens", "entrances": 2, "floors": [
			{"levels": [18, 25], "rooms": 9, "theme": "marsh", "creatures": ["marsh_viper", "bog_slime", "marsh_wisp", "bull_toad", "ghoul"]},
			{"levels": [22, 29], "rooms": 6, "theme": "hollow", "creatures": ["bull_toad", "ghoul", "bog_hag"], "boss": "old_nettle"},
		],
	},
	# MAPS 13: the Wreckers' Cave and the Coiled Temple.
	"wreckers_cave": {
		"title": "the Wreckers' Cave", "floors": [
			{"levels": [18, 25], "rooms": 8, "theme": "seacave", "creatures": ["smuggler", "wreck_looter", "tide_crab", "ghoul"]},
			{"levels": [22, 31], "rooms": 6, "theme": "seacave", "creatures": ["wreck_looter", "drowned_sailor"], "boss": "lamplighter"},
		],
	},
	"coiled_temple": {
		"title": "the Coiled Temple", "floors": [
			{"levels": [28, 33], "rooms": 8, "theme": "sunken", "creatures": ["coilkin", "sand_cobra", "coil_priestess"]},
			{"levels": [32, 37], "rooms": 6, "theme": "sunken", "creatures": ["coil_priestess", "basilisk"], "boss": "coiled_queen"},
		],
	},
}

## Where townsfolk stand, relative to the town centre, in "folk" order.
const FOLK_SPOTS: Array[Vector2i] = [Vector2i(3, -2), Vector2i(-4, -2), Vector2i(0, -4), Vector2i(6, 3), Vector2i(-6, 3), Vector2i(-9, 0), Vector2i(9, 0), Vector2i(0, 4),
	# More room for the artisans (PLAN 7.3).
	Vector2i(-3, 4), Vector2i(4, 4), Vector2i(-8, -3), Vector2i(8, -3),
	# The magician (docs/ITEMS.md I7).
	Vector2i(4, -4)]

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

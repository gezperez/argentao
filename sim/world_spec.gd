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
const AREAS := {
	"wreck_beach": {
		"title": "Wreck Beach", "landmass": "isle", "grid": [1, 0], "levels": [1, 3], "biome": "coast",
		"town": "the Castaways' Camp", "folk": ["castaway_elder", "priest"],
		"creatures": [["shore_crab", 14], ["rat", 10]],
		"dungeon": "",
	},
	"valemoor": {
		"title": "Valemoor", "landmass": "isle", "grid": [1, 1], "docks": {"the_strait": ["west", 48]}, "levels": [1, 5], "biome": "meadow",
		"town": "Valemoor", "harbour": true,
		"folk": ["merchant", "banker", "warden", "smith", "harbour_master", "priest", "carpenter", "alchemist", "stable_master", "shipwright", "magician"],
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
	# Thornhold's training grounds (PLAN 7.3a): the same creatures as the Isle's.
	"thornhold_fields": {
		"title": "Kingsmeadow", "landmass": "grounds_thornhold", "grid": [0, 0], "levels": [1, 8], "biome": "meadow",
		"town": "Kingsmeadow Camp", "folk": ["trainer", "priest", "alchemist", "cook"], "grounds_of": "thornhold",
		"creatures": [["rat", 8], ["beetle", 10], ["wolf", 12], ["greymane", 1], ["adder", 8], ["giant_rat", 6], ["boar", 6]],
		"dungeon": "thornhold_cellars",
	},
	"thornhold_wilds": {
		"title": "Oakshade", "landmass": "grounds_thornhold", "grid": [1, 0], "levels": [6, 12], "biome": "forest", "town": "",
		"folk": [], "grounds_of": "thornhold",
		"creatures": [["boar", 8], ["bandit", 12], ["spider", 8], ["bandit_archer", 6]],
		"dungeon": "thornhold_hollow",
	},
	# Saltmere's training grounds (PLAN 7.3a): the same creatures as the Isle's.
	"saltmere_fields": {
		"title": "Tidegrass", "landmass": "grounds_saltmere", "grid": [0, 0], "levels": [1, 8], "biome": "meadow",
		"town": "Tidegrass Camp", "folk": ["trainer", "priest", "alchemist", "cook"], "grounds_of": "saltmere",
		"creatures": [["rat", 8], ["beetle", 10], ["wolf", 12], ["greymane", 1], ["adder", 8], ["giant_rat", 6], ["boar", 6]],
		"dungeon": "saltmere_cellars",
	},
	"saltmere_wilds": {
		"title": "The Saltmarsh", "landmass": "grounds_saltmere", "grid": [1, 0], "levels": [6, 12], "biome": "marsh", "town": "",
		"folk": [], "grounds_of": "saltmere",
		"creatures": [["boar", 8], ["bandit", 12], ["spider", 8], ["bandit_archer", 6]],
		"dungeon": "saltmere_hollow",
	},
	# Cinderfall's training grounds (PLAN 7.3a): the same creatures as the Isle's.
	"cinderfall_fields": {
		"title": "Emberfield", "landmass": "grounds_cinderfall", "grid": [0, 0], "levels": [1, 8], "biome": "plain",
		"town": "Emberfield Camp", "folk": ["trainer", "priest", "alchemist", "cook"], "grounds_of": "cinderfall",
		"creatures": [["rat", 8], ["beetle", 10], ["wolf", 12], ["greymane", 1], ["adder", 8], ["giant_rat", 6], ["boar", 6]],
		"dungeon": "cinderfall_cellars",
	},
	"cinderfall_wilds": {
		"title": "The Cinder Barrens", "landmass": "grounds_cinderfall", "grid": [1, 0], "levels": [6, 12], "biome": "desert", "town": "",
		"folk": [], "grounds_of": "cinderfall",
		"creatures": [["boar", 8], ["bandit", 12], ["spider", 8], ["bandit_archer", 6]],
		"dungeon": "cinderfall_hollow",
	},
	# The sea (PLAN 7.10 M3): water with islets, sailed with a ship from the
	# docks of the harbour towns ("docks": sea area -> [side, along]).
	"the_strait": {
		"title": "the Strait", "landmass": "the_sea", "grid": [0, 0], "levels": [15, 24], "biome": "sea", "town": "",
		"folk": [], "creatures": [["hermit_crab", 6], ["smuggler", 6]], "dungeon": "",
	},
	"the_open_sea": {
		"title": "the Open Sea", "landmass": "the_sea", "grid": [1, 0], "levels": [44, 50], "biome": "sea", "town": "",
		"folk": [], "creatures": [["reef_crab", 6], ["sea_serpent", 4]], "dungeon": "",
	},
	"the_black_waters": {
		"title": "the Black Waters", "landmass": "the_sea", "grid": [2, 0], "levels": [44, 50], "biome": "sea", "town": "",
		"folk": [], "creatures": [["cutthroat", 6], ["corsair_captain", 2], ["reef_crab", 4]], "dungeon": "",
	},
	# The Mainland, docs/WORLD.md 2.2. "side" is the side a town belongs to:
	# "concord", "host" or "free" (docs/FACTIONS.md 3).
	# The moor round Thornhold (MAPS 8): the walled city stands in its middle,
	# a gate on each side into the district there (the districts are at the
	# end of this table). It keeps the old "thornhold" map's place and edges.
	"thornhold_moor": {
		"title": "the Thornhold Moor", "landmass": "mainland", "grid": [1, 1], "levels": [15, 20], "biome": "moor",
		"town": "", "folk": [],
		"city": {"north": "thornhold_keep", "east": "thornhold_harbour", "west": "thornhold_lowtown", "south": "thornhold"},
		"creatures": [["grey_wolf", 12], ["hedge_mage", 8], ["highwayman", 8], ["concord_patrol", 3]],
		"dungeon": "",
	},
	"saltmere": {
		"title": "Saltmere", "landmass": "mainland", "grid": [1, 2], "grounds": "saltmere_fields", "docks": {"the_strait": ["east", 60]}, "levels": [15, 20], "biome": "coast",
		"town": "Saltmere", "side": "concord", "harbour": true,
		"folk": ["merchant", "banker", "harbour_master", "concord_guard", "concord_guard", "priest", "alchemist", "cook", "tailor", "carpenter", "concord_quartermaster", "stable_master", "magician"],
		"creatures": [["hermit_crab", 12], ["smuggler", 10], ["grey_wolf", 8], ["concord_patrol", 3]],
		"dungeon": "",
	},
	"gull_coast": {
		"title": "Gull Coast", "landmass": "mainland", "grid": [0, 2], "levels": [15, 18], "biome": "coast", "town": "",
		"folk": [],
		"creatures": [["hermit_crab", 14], ["smuggler", 8], ["grey_wolf", 6]],
		"dungeon": "",
	},
	"barrow_hills": {
		"title": "Barrow Hills", "landmass": "mainland", "grid": [0, 1], "levels": [22, 28], "biome": "moor", "town": "",
		"folk": [],
		"creatures": [["skeleton", 12], ["brown_bear", 6], ["ghoul", 8], ["wraith", 6]],
		"dungeon": "sunken_crypt",
	},
	"sunken_fields": {
		"title": "Sunken Fields", "landmass": "mainland", "grid": [2, 2], "levels": [20, 26], "biome": "meadow", "town": "",
		"folk": [],
		"creatures": [["highwayman", 10], ["carapace_beetle", 8], ["bull_toad", 8], ["ghoul", 4]],
		"dungeon": "old_catacombs",
	},
	"mirefen": {
		"title": "Mirefen", "landmass": "mainland", "grid": [2, 1], "levels": [18, 24], "biome": "marsh",
		"town": "Duskwater", "side": "free",
		"folk": ["merchant", "banker", "priest", "alchemist", "cook", "magician"],
		"creatures": [["marsh_viper", 10], ["bog_slime", 8], ["marsh_wisp", 8], ["bull_toad", 6]],
		"dungeon": "bog_warrens",
	},
	"elderwood": {
		"title": "Elderwood", "landmass": "mainland", "grid": [3, 1], "levels": [15, 21], "biome": "forest",
		"town": "Eldergrove", "side": "free",
		"folk": ["merchant", "banker", "free_speaker", "priest", "tailor", "alchemist", "stable_master", "magician"],
		"creatures": [["grey_wolf", 10], ["lynx", 8], ["carapace_beetle", 6], ["hedge_mage", 4]],
		"dungeon": "",
	},
	"greyrock_pass": {
		"title": "Greyrock Pass", "landmass": "mainland", "grid": [4, 1], "levels": [24, 30], "biome": "rock", "town": "",
		"folk": [],
		"creatures": [["mountain_goat", 10], ["rock_golem", 6], ["thornback", 8], ["ember_raider", 5]],
		"dungeon": "",
	},
	# The north, docs/WORLD.md 2.2.
	"frostmarch": {
		"title": "Frostmarch", "landmass": "mainland", "grid": [2, 0], "levels": [26, 32], "biome": "snow",
		"town": "Rimeholt", "side": "free",
		"folk": ["merchant", "banker", "north_smith", "priest", "carpenter", "cook", "stable_master", "magician"],
		"creatures": [["frost_wolf", 12], ["snow_troll", 6], ["frost_slime", 6], ["frost_wisp", 6]],
		"dungeon": "",
	},
	"rimewood": {
		"title": "Rimewood", "landmass": "mainland", "grid": [3, 0], "levels": [28, 34], "biome": "snow_forest", "town": "",
		"folk": [],
		"creatures": [["snow_leopard", 8], ["snow_troll", 6], ["rime_skeleton", 8], ["frost_wisp", 6]],
		"dungeon": "",
	},
	"frozen_shore": {
		"title": "Frozen Shore", "landmass": "mainland", "grid": [4, 0], "levels": [30, 36], "biome": "frozen_coast", "town": "",
		"folk": [],
		"creatures": [["walrus", 10], ["frost_slime", 8], ["snow_warg", 8]],
		"dungeon": "",
	},
	"glacier_reach": {
		"title": "Glacier Reach", "landmass": "mainland", "grid": [1, 0], "levels": [36, 44], "biome": "ice", "town": "",
		"folk": [],
		"creatures": [["polar_bear", 8], ["frost_giant", 6], ["winter_shaman", 5], ["rime_crawler", 8]],
		"dungeon": "rime_caverns",
	},
	# The Marches, the Host lands and the endgame, docs/WORLD.md 2.2.
	"the_marches": {
		"title": "the Marches", "landmass": "mainland", "grid": [3, 2], "levels": [28, 34], "biome": "plain", "town": "",
		"folk": [],
		"creatures": [["war_hound", 10], ["deserter", 8], ["concord_soldier", 6], ["ember_soldier", 6],
			["concord_captain", 2], ["ember_captain", 2], ["concord_general", 1], ["ember_general", 1]],
		"dungeon": "",
	},
	"ashen_dunes": {
		"title": "Ashen Dunes", "landmass": "mainland", "grid": [4, 2], "levels": [30, 38], "biome": "desert", "town": "",
		"folk": [],
		"creatures": [["sand_cobra", 10], ["giant_scorpion", 8], ["dune_stalker", 6], ["basilisk", 4], ["tomb_mummy", 6], ["dune_rhino", 4]],
		"dungeon": "",
	},
	"cinderfall": {
		"title": "Cinderfall", "landmass": "mainland", "grid": [4, 3], "grounds": "cinderfall_fields", "levels": [34, 40], "biome": "volcanic",
		"town": "Cinderfall", "side": "host",
		"folk": ["merchant", "banker", "healer", "host_guard", "host_guard", "warlord", "ember_confessor", "alchemist", "carpenter", "tailor", "cook", "stable_master", "magician"],
		"creatures": [["cinder_hound", 10], ["salamander", 8], ["fire_imp", 6], ["ember_soldier", 4]],
		"dungeon": "",
	},
	"ember_peaks": {
		"title": "Ember Peaks", "landmass": "mainland", "grid": [3, 3], "levels": [40, 46], "biome": "volcanic", "town": "",
		"folk": [],
		"creatures": [["fire_imp", 8], ["magma_golem", 6], ["ash_giant", 5], ["drake", 4]],
		"dungeon": "ember_deep",
	},
	# Phase W step 4 (docs/WORLD.md): the Mainland grows to 6x5.
	"hoarfell": {
		"title": "Hoarfell", "landmass": "mainland", "grid": [0, 0], "levels": [30, 36], "biome": "snow",
		"town": "", "folk": [],
		"creatures": [["snow_troll", 6], ["frost_wisp", 8], ["snow_leopard", 8], ["snow_warg", 6]],
		"dungeon": "",
	},
	"wreckers_strand": {
		"title": "Wreckers' Strand", "landmass": "mainland", "grid": [0, 3], "levels": [18, 24], "biome": "coast",
		"town": "", "folk": [],
		"creatures": [["smuggler", 10], ["highwayman", 8], ["bull_toad", 8], ["brown_bear", 4]],
		"dungeon": "wreckers_cave",
	},
	"the_fenlands": {
		"title": "the Fenlands", "landmass": "mainland", "grid": [1, 3], "levels": [18, 24], "biome": "marsh",
		"town": "", "folk": [],
		"creatures": [["marsh_viper", 8], ["bog_slime", 8], ["marsh_wisp", 6], ["bull_toad", 6], ["thornback", 4]],
		"dungeon": "",
	},
	"scorched_steppe": {
		"title": "Scorched Steppe", "landmass": "mainland", "grid": [2, 3], "levels": [31, 38], "biome": "plain",
		"town": "", "folk": [],
		"creatures": [["deserter", 8], ["giant_scorpion", 8], ["dune_rhino", 6], ["basilisk", 4]],
		"dungeon": "",
	},
	"icebound_strait": {
		"title": "Icebound Strait", "landmass": "mainland", "grid": [5, 0], "levels": [40, 46], "biome": "frozen_coast",
		"town": "", "folk": [],
		"creatures": [["polar_bear", 6], ["ice_golem", 6], ["winter_shaman", 4], ["rime_hound", 6], ["ice_wyvern", 3], ["banshee", 3]],
		"dungeon": "",
	},
	"highcrag": {
		"title": "Highcrag", "landmass": "mainland", "grid": [5, 1], "levels": [26, 34], "biome": "rock",
		"town": "", "folk": [],
		"creatures": [["mountain_goat", 10], ["rock_golem", 8], ["war_hound", 6], ["barrow_wight", 4]],
		"dungeon": "highcrag_mines",
	},
	"dune_sea": {
		"title": "the Dune Sea", "landmass": "mainland", "grid": [5, 2], "levels": [34, 40], "biome": "desert",
		"town": "", "folk": [],
		"creatures": [["dune_stalker", 8], ["tomb_mummy", 6], ["basilisk", 6], ["salamander", 6], ["dune_rhino", 4]],
		"dungeon": "sunken_tomb",
	},
	"obsidian_coast": {
		"title": "the Obsidian Coast", "landmass": "mainland", "grid": [5, 3], "levels": [44, 50], "biome": "volcanic",
		"town": "Blackreach", "side": "free", "folk": ["merchant", "banker", "healer", "smith", "priest", "carpenter", "tailor", "alchemist", "cook", "steward", "stable_master", "shipwright", "magician"],
		"creatures": [["ash_giant", 6], ["drake", 6], ["flame_wraith", 6], ["elder_drake", 3], ["infernal", 2]],
		"dungeon": "obsidian_vault",
	},
	"southern_reach": {
		"title": "the Southern Reach", "landmass": "mainland", "grid": [0, 4], "levels": [24, 30], "biome": "coast",
		"town": "", "folk": [],
		"creatures": [["thornback", 8], ["cave_weaver", 8], ["mountain_goat", 6], ["wraith", 6], ["war_hound", 4]],
		"dungeon": "",
	},
	"southwood": {
		"title": "Southwood", "landmass": "mainland", "grid": [1, 4], "levels": [22, 28], "biome": "forest",
		"town": "Southwatch", "side": "free", "folk": ["merchant", "banker", "healer", "smith", "priest", "carpenter", "tailor", "alchemist", "cook", "ranger", "stable_master", "magician"],
		"creatures": [["brown_bear", 8], ["thornback", 8], ["cave_weaver", 8], ["wraith", 4], ["bull_toad", 4]],
		"dungeon": "rootdeep",
	},
	"ashfall_moor": {
		"title": "Ashfall Moor", "landmass": "mainland", "grid": [2, 4], "levels": [36, 42], "biome": "moor",
		"town": "", "folk": [],
		"creatures": [["tomb_mummy", 8], ["salamander", 8], ["fire_imp", 6], ["magma_golem", 4]],
		"dungeon": "",
	},
	"lava_fields": {
		"title": "the Lava Fields", "landmass": "mainland", "grid": [3, 4], "levels": [42, 48], "biome": "volcanic",
		"town": "", "folk": [],
		"creatures": [["magma_golem", 8], ["ash_giant", 6], ["drake", 6], ["flame_wraith", 4]],
		"dungeon": "",
	},
	"cinder_coast": {
		"title": "the Cinder Coast", "landmass": "mainland", "grid": [4, 4], "levels": [40, 46], "biome": "volcanic",
		"town": "Ashgate", "side": "host", "folk": ["merchant", "banker", "healer", "priest", "smith", "host_guard", "host_guard", "host_quartermaster", "stable_master", "shipwright", "magician"],
		"creatures": [["fire_imp", 8], ["reef_crab", 8], ["cutthroat", 6]],
		"dungeon": "",
	},
	"burning_shore": {
		"title": "the Burning Shore", "landmass": "mainland", "grid": [5, 4], "levels": [46, 50], "biome": "volcanic",
		"town": "", "folk": [],
		"creatures": [["flame_wraith", 6], ["sea_serpent", 6], ["elder_drake", 4], ["infernal", 4], ["drowned_one", 3]],
		"dungeon": "",
	},
	"black_isles": {
		"title": "the Black Isles", "landmass": "black_isles", "grid": [0, 0], "docks": {"the_black_waters": ["east", 48]}, "levels": [44, 50], "biome": "isle",
		"town": "Gallowsport", "side": "free", "harbour": true,
		"folk": ["merchant", "banker", "harbour_master", "priest", "cook", "shipwright", "magician"],
		"creatures": [["cutthroat", 10], ["reef_crab", 8], ["powder_gunner", 6], ["sea_serpent", 4]],
		"dungeon": "drowned_hold",
	},
	# The Shoal Isles (docs/MAPS.md 13): two isles joined across a sand bar;
	# Gullhaven's dock leads to the Strait. (Before the districts below, so
	# their seeds stay as first built.)
	"gullhaven_isle": {
		"title": "Gullhaven Isle", "landmass": "shoal_isles", "grid": [0, 0], "docks": {"the_strait": ["east", 20]}, "levels": [24, 28], "biome": "isle",
		"town": "Gullhaven", "side": "free", "harbour": true,
		"folk": ["merchant", "banker", "harbour_master", "healer", "cook"],
		"creatures": [["shoal_crab", 10], ["gull_harpy", 8]],
		"dungeon": "",
	},
	"the_outer_shoals": {
		"title": "the Outer Shoals", "landmass": "shoal_isles", "grid": [1, 0], "levels": [26, 32], "biome": "isle",
		"town": "", "folk": [],
		"creatures": [["shoal_crab", 8], ["gull_harpy", 8], ["coilkin", 8]],
		"dungeon": "coiled_temple",
	},
	# Thornhold's districts (MAPS 8), laid out by hand in sim/city_gen.gd. The
	# High Square keeps the id "thornhold": the town's heart, where you wake.
	"thornhold": {
		"title": "Thornhold: the High Square", "landmass": "city_thornhold", "grid": [1, 1], "levels": [15, 20], "biome": "city",
		"town": "Thornhold", "side": "concord", "district": true,
		"folk": ["merchant", "banker", "healer", "pardoner", "magician", "concord_guard"],
		"creatures": [], "dungeon": "",
	},
	"thornhold_keep": {
		"title": "Thornhold: the Keep", "landmass": "city_thornhold", "grid": [0, 0], "levels": [15, 20], "biome": "city",
		"town": "Thornhold", "side": "concord", "district": true,
		"folk": ["marshal", "concord_guard"],
		"creatures": [], "dungeon": "",
	},
	"thornhold_harbour": {
		"title": "Thornhold: the Harbour", "landmass": "city_thornhold", "grid": [1, 0], "docks": {"the_strait": ["east", 36]}, "levels": [15, 20], "biome": "city",
		"town": "Thornhold", "side": "concord", "harbour": true, "district": true,
		"folk": ["harbour_master"],
		"creatures": [], "dungeon": "",
	},
	"thornhold_lowtown": {
		"title": "Thornhold: the Low Town", "landmass": "city_thornhold", "grid": [0, 1], "grounds": "thornhold_fields", "levels": [15, 20], "biome": "city",
		"town": "Thornhold", "side": "concord", "district": true,
		"folk": ["cook", "tailor", "carpenter", "alchemist"],
		"creatures": [], "dungeon": "undercroft",
	},
}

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

extends RefCounted
## Static game data: creature templates, items and spells.

const NPCS := {
	"rat": {
		"level": 1, "family": "beast", "name": "Field Rat", "hp": 16, "min_hit": 1, "max_hit": 3, "armor": 0,
		"melee": 3, "evasion": 3, "move_delay": 7, "aggro": 4,
		"xp": 8, "gold": [0, 2], "hostile": true, "color": "7a6a5a",
		"drops": [["red_potion", 0.08], ["greypelt_jerkin", 0.005]],
	},
	"giant_rat": {
		"level": 5, "family": "beast", "name": "Giant Rat", "hp": 69, "min_hit": 4, "max_hit": 8, "armor": 0,
		"melee": 13, "evasion": 13, "move_delay": 6, "aggro": 5,
		"xp": 45, "gold": [2, 8], "hostile": true, "color": "5e5048",
		"drops": [["hide", 0.2], ["red_potion", 0.1], ["greypelt_jerkin", 0.005]],
	},
	"cellar_spider": {
		"level": 6, "family": "arachnid", "name": "Cellar Spider", "hp": 70, "min_hit": 5, "max_hit": 10, "armor": 0,
		"melee": 16, "evasion": 17, "move_delay": 6, "aggro": 5,
		"xp": 56, "gold": [0, 6], "hostile": true, "color": "8c7e6a",
		"drops": [["silk", 0.3]],
		"abilities": ["venom_1"],
	},
	"rat_matron": {
		"level": 9, "family": "beast", "boss": true, "name": "Rat Matron", "hp": 426, "min_hit": 8, "max_hit": 16, "armor": 2,
		"melee": 25, "evasion": 21, "move_delay": 7, "aggro": 6,
		"xp": 448, "gold": [48, 96], "hostile": true, "color": "4a3e38",
		"drops": [["red_potion", 1.0], ["hide", 0.6], ["greypelt_jerkin", 0.03]],
		"abilities": ["fury"], "control": 0.5,
	},
	"web_lurker": {
		"level": 12, "family": "arachnid", "name": "Web Lurker", "hp": 169, "min_hit": 10, "max_hit": 18, "armor": 2,
		"melee": 33, "evasion": 32, "move_delay": 6, "aggro": 6,
		"xp": 155, "gold": [7, 28], "hostile": true, "color": "4a3a5a",
		"drops": [["silk", 0.5], ["blue_potion", 0.15], ["broodfang", 0.005]],
		"abilities": ["root"],
	},
	# Bosses of the new dungeons (Phase W).
	"rootwarden": {
		"level": 30, "family": "plant", "boss": true, "name": "Rootwarden", "hp": 1250, "min_hit": 28, "max_hit": 48, "armor": 10,
		"melee": 74, "evasion": 60, "move_delay": 9, "aggro": 7,
		"xp": 2600, "gold": [150, 300], "hostile": true, "color": "4a6a2a", "regen": 6,
		"drops": [["sunroot", 1.0], ["thornwood_bow", 0.03]],
		"abilities": ["root", "crush", "venom_2"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.5,
	},
	"stone_foreman": {
		"level": 34, "family": "golem", "boss": true, "name": "Stone Foreman", "hp": 1450, "min_hit": 34, "max_hit": 58, "armor": 14,
		"melee": 82, "evasion": 64, "move_delay": 9, "aggro": 7,
		"xp": 3000, "gold": [180, 360], "hostile": true, "color": "8a8478",
		"drops": [["silver_ore", 1.0], ["golemheart_plate", 0.03]],
		"abilities": ["stone_gaze", "crush", "charge"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.4,
	},
	"sand_king": {
		"level": 40, "family": "undead", "boss": true, "name": "Sand King", "hp": 1650, "min_hit": 34, "max_hit": 58, "armor": 12,
		"melee": 88, "evasion": 95, "move_delay": 8, "aggro": 8,
		"xp": 3600, "gold": [220, 440], "hostile": true, "color": "c8a860",
		"drops": [["gold_ore", 1.0], ["sand_king_crown", 0.04], ["sceptre_of_dunes", 0.04], ["grave_salt", 1.0], ["sun_kings_medallion", 0.04]],
		"abilities": ["dread_touch", "rend", "stone_gaze"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.4, "shrug": 0.5,
	},
	"obsidian_matriarch": {
		"level": 50, "family": "drake", "boss": true, "name": "Obsidian Matriarch", "hp": 2050, "min_hit": 28, "max_hit": 50, "armor": 14,
		"melee": 100, "evasion": 120, "move_delay": 7, "aggro": 9,
		"xp": 4400, "gold": [320, 640], "hostile": true, "color": "2a1a30",
		"drops": [["gold_ore", 1.0], ["obsidian_fang", 0.04], ["obsidian_aegis", 0.04], ["obsidian_shard", 1.0]],
		"abilities": ["fire_rain", "charge", "burn"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.4, "shrug": 0.65,
	},
	"broodmother": {
		"level": 15, "family": "arachnid", "boss": true, "name": "Broodmother", "hp": 472, "min_hit": 12, "max_hit": 20, "armor": 3,
		"melee": 41, "evasion": 35, "move_delay": 7, "aggro": 7,
		"xp": 891, "gold": [90, 181], "hostile": true, "color": "2e2234",
		"drops": [["silk", 1.0], ["broodfang", 0.03]],
		"abilities": ["venom_2"], "control": 0.5,
	},
	"beetle": {
		"level": 2, "family": "insect", "name": "Ground Beetle", "hp": 43, "min_hit": 3, "max_hit": 6, "armor": 1,
		"melee": 7, "evasion": 4, "move_delay": 9, "aggro": 3,
		"xp": 25, "gold": [0, 5], "hostile": true, "color": "3c4a2a",
		"drops": [["red_potion", 0.06], ["hide", 0.1]],
		"attack_delay": CREATURE_ATTACK_SLOW,
	},
	"wolf": {
		"level": 3, "family": "beast", "name": "Wolf", "hp": 56, "min_hit": 4, "max_hit": 9, "armor": 0,
		"melee": 12, "evasion": 12, "move_delay": 7, "aggro": 6,
		"xp": 29, "gold": [0, 6], "hostile": true, "color": "8a8f98",
		"drops": [["raw_meat", 0.35], ["red_potion", 0.15], ["hide", 0.4], ["greypelt_jerkin", 0.005]],
	},
	"bandit": {
		"level": 8, "family": "humanoid", "name": "Bandit", "hp": 104, "min_hit": 7, "max_hit": 15, "armor": 1,
		"melee": 23, "evasion": 22, "move_delay": 8, "aggro": 6,
		"xp": 71, "gold": [7, 29], "hostile": true, "color": "a8543a",
		"drops": [["red_potion", 0.2], ["iron_ore", 0.2]],
		"abilities": ["rend"],
	},
	"skeleton": {
		"level": 22, "family": "undead", "name": "Skeleton", "hp": 318, "min_hit": 17, "max_hit": 30, "armor": 5,
		"melee": 56, "evasion": 44, "move_delay": 10, "aggro": 5,
		"xp": 324, "gold": [16, 61], "hostile": true, "color": "e4e0cf",
		"drops": [["blue_potion", 0.2], ["iron_ore", 0.2]],
		"attack_delay": CREATURE_ATTACK_SLOW,
	},
	"boar": {
		"level": 6, "family": "beast", "name": "Boar", "hp": 98, "min_hit": 6, "max_hit": 14, "armor": 1,
		"melee": 22, "evasion": 13, "move_delay": 6, "aggro": 4,
		"xp": 60, "gold": [0, 0], "hostile": true, "color": "7a563a",
		"drops": [["raw_meat", 0.35], ["hide", 0.6], ["greypelt_jerkin", 0.005]],
		"abilities": ["charge"],
	},
	"spider": {
		"level": 9, "family": "arachnid", "name": "Spider", "hp": 84, "min_hit": 8, "max_hit": 13, "armor": 0,
		"melee": 23, "evasion": 26, "move_delay": 6, "aggro": 6,
		"xp": 78, "gold": [0, 0], "hostile": true, "color": "3a3340",
		"drops": [["silk", 0.5], ["broodfang", 0.005]],
		"abilities": ["venom_1"],
	},
	"bandit_archer": {
		"level": 10, "family": "humanoid", "name": "Bandit Archer", "hp": 84, "min_hit": 4, "max_hit": 9, "armor": 0,
		"melee": 18, "evasion": 24, "move_delay": 8, "aggro": 8,
		"xp": 102, "gold": [9, 36], "hostile": true, "color": "8a6a3a", "casts": "arrow_shot",
		"drops": [["arrow", 0.6], ["red_potion", 0.15], ["highwayman_sabre", 0.005]],
	},
	"hedge_mage": {
		"level": 17, "family": "humanoid", "name": "Hedge Mage", "hp": 154, "min_hit": 3, "max_hit": 7, "armor": 0,
		"melee": 15, "evasion": 34, "move_delay": 9, "aggro": 7,
		"xp": 259, "gold": [25, 75], "hostile": true, "color": "6a3a8a", "casts": "hex",
		"drops": [["blue_potion", 0.35], ["bluebell", 0.3], ["highwayman_sabre", 0.005]],
	},
	"wraith": {
		"level": 26, "family": "spirit", "name": "Wraith", "hp": 317, "min_hit": 17, "max_hit": 28, "armor": 6,
		"melee": 52, "evasion": 60, "move_delay": 7, "aggro": 7,
		"xp": 506, "gold": [31, 78], "hostile": true, "color": "9ad0e0", "casts": "chill",
		"drops": [["blue_potion", 0.3]],
		"control": 0.8,
	},
	"ghoul": {
		"level": 24, "family": "undead", "name": "Ghoul", "hp": 402, "min_hit": 22, "max_hit": 37, "armor": 6,
		"melee": 59, "evasion": 50, "move_delay": 8, "aggro": 6,
		"xp": 462, "gold": [20, 65], "hostile": true, "color": "6f8f6a",
		"drops": [["red_potion", 0.25], ["iron_ore", 0.2], ["gravewarden_bulwark", 0.005]],
		"abilities": ["venom_2"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"bone_knight": {
		"level": 34, "family": "undead", "boss": true, "name": "Bone Knight", "hp": 1405, "min_hit": 36, "max_hit": 60, "armor": 11,
		"melee": 83, "evasion": 72, "move_delay": 9, "aggro": 7,
		"xp": 2851, "gold": [122, 245], "hostile": true, "color": "c9c2a3",
		"drops": [["blue_potion", 1.0], ["silver_ore", 0.5], ["gravewarden_bulwark", 0.03]],
		"abilities": ["charge", "rend"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.4,
	},
	"shore_crab": {
		"level": 1, "family": "crustacean", "name": "Shore Crab", "hp": 22, "min_hit": 1, "max_hit": 3, "armor": 2,
		"melee": 3, "evasion": 2, "move_delay": 9, "aggro": 3,
		"xp": 9, "gold": [0, 0], "hostile": true, "color": "c45438",
		"drops": [["raw_fish", 0.25]],
		"attack_delay": CREATURE_ATTACK_SLOW,
	},
	"adder": {
		"level": 5, "family": "serpent", "name": "Adder", "hp": 58, "min_hit": 4, "max_hit": 8, "armor": 0,
		"melee": 17, "evasion": 17, "move_delay": 7, "aggro": 4,
		"xp": 54, "gold": [0, 0], "hostile": true, "color": "60763c",
		"drops": [["red_potion", 0.1]],
		"abilities": ["venom_1"],
	},
	# Valemoor's pack leader, a mini-boss (docs/CREATURES.md 3.3).
	"greymane": {
		"level": 5, "family": "beast", "boss": true, "name": "Greymane", "hp": 297, "min_hit": 6, "max_hit": 12, "armor": 2,
		"melee": 13, "evasion": 14, "move_delay": 7, "aggro": 7,
		"xp": 260, "gold": [10, 30], "hostile": true, "color": "b0b2ba",
		"drops": [["hide", 1.0], ["red_potion", 0.5], ["greypelt_jerkin", 0.03]],
		"abilities": ["fury"], "attack_delay": CREATURE_ATTACK_FAST, "control": 0.8,
	},
	"grey_wolf": {
		"level": 15, "family": "beast", "name": "Grey Wolf", "hp": 180, "min_hit": 10, "max_hit": 18, "armor": 1,
		"melee": 32, "evasion": 36, "move_delay": 7, "aggro": 6,
		"xp": 199, "gold": [0, 8], "hostile": true, "color": "7c808a",
		"drops": [["raw_meat", 0.35], ["hide", 0.5], ["red_potion", 0.12]],
		"abilities": ["fury"],
	},
	"hermit_crab": {
		"level": 16, "family": "crustacean", "name": "Hermit Crab", "hp": 266, "min_hit": 9, "max_hit": 17, "armor": 6,
		"melee": 30, "evasion": 23, "move_delay": 9, "aggro": 3,
		"xp": 258, "gold": [0, 0], "hostile": true, "color": "b0603a",
		"drops": [["raw_fish", 0.3], ["hermit_shell_helm", 0.005]],
		"attack_delay": CREATURE_ATTACK_SLOW,
	},
	"smuggler": {
		"level": 18, "family": "humanoid", "name": "Smuggler", "hp": 210, "min_hit": 11, "max_hit": 20, "armor": 3,
		"melee": 37, "evasion": 43, "move_delay": 8, "aggro": 7,
		"xp": 248, "gold": [18, 50], "hostile": true, "color": "5a4a3a",
		"drops": [["red_potion", 0.25], ["silk", 0.2], ["highwayman_sabre", 0.005]],
		"abilities": ["rend"],
	},
	"marsh_viper": {
		"level": 18, "family": "serpent", "name": "Marsh Viper", "hp": 178, "min_hit": 11, "max_hit": 20, "armor": 1,
		"melee": 41, "evasion": 60, "move_delay": 7, "aggro": 5,
		"xp": 272, "gold": [0, 0], "hostile": true, "color": "4a6a3a",
		"drops": [["red_potion", 0.1]],
		"abilities": ["venom_2"],
	},
	"bog_slime": {
		"level": 18, "family": "slime", "name": "Bog Slime", "hp": 545, "min_hit": 5, "max_hit": 9, "armor": 2,
		"melee": 30, "evasion": 77, "move_delay": 10, "aggro": 4,
		"xp": 347, "gold": [0, 6], "hostile": true, "color": "5a7a3a",
		"drops": [["blue_potion", 0.15]],
		"attack_delay": CREATURE_ATTACK_SLOW,
	},
	"bone_rat": {
		"level": 18, "family": "vermin", "name": "Bone Rat", "hp": 147, "min_hit": 9, "max_hit": 16, "armor": 1,
		"melee": 33, "evasion": 43, "move_delay": 6, "aggro": 5,
		"xp": 173, "gold": [0, 4], "hostile": true, "color": "d8d0b8",
		"drops": [["red_potion", 0.08], ["gnawbone_knuckles", 0.005]],
	},
	# The Undercroft and the Bog Warrens (docs/MAPS.md 11): proposed, numbers
	# by their neighbours of the same level and role; checked by Balance.
	"sewer_rat": {
		"level": 15, "family": "vermin", "name": "Sewer Rat", "hp": 130, "min_hit": 8, "max_hit": 14, "armor": 1,
		"melee": 30, "evasion": 36, "move_delay": 6, "aggro": 6,
		"xp": 150, "gold": [0, 3], "hostile": true, "color": "6a5a4a",
		"drops": [["hide", 0.3], ["red_potion", 0.06]],
	},
	"vault_guard": {
		"level": 22, "family": "undead", "name": "Vault Guard", "hp": 760, "min_hit": 18, "max_hit": 32, "armor": 7,
		"melee": 58, "evasion": 46, "move_delay": 10, "aggro": 6,
		"xp": 900, "gold": [40, 120], "hostile": true, "color": "a8a49a",
		"drops": [["blue_potion", 0.6], ["iron_ore", 0.5]],
		"abilities": ["crush"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.6,
	},
	"gutter_king": {
		"level": 23, "family": "vermin", "boss": true, "name": "the Gutter King", "hp": 1000, "min_hit": 16, "max_hit": 28, "armor": 6,
		"melee": 54, "evasion": 58, "move_delay": 7, "aggro": 7,
		"xp": 1700, "gold": [80, 160], "hostile": true, "color": "5a4636",
		"drops": [["red_potion", 1.0], ["hide", 1.0]],
		"abilities": ["rend", "rally", "venom_1"], "control": 0.5,
	},
	"bog_hag": {
		"level": 26, "family": "humanoid", "name": "Bog Hag", "hp": 330, "min_hit": 16, "max_hit": 27, "armor": 5,
		"melee": 50, "evasion": 55, "move_delay": 8, "aggro": 7,
		"xp": 480, "gold": [25, 70], "hostile": true, "color": "5e6a44", "casts": "hex",
		"drops": [["blue_potion", 0.25]],
		"abilities": ["root"], "control": 0.8,
	},
	"old_nettle": {
		"level": 29, "family": "humanoid", "boss": true, "name": "Old Nettle", "hp": 1200, "min_hit": 24, "max_hit": 42, "armor": 8,
		"melee": 66, "evasion": 62, "move_delay": 8, "aggro": 7,
		"xp": 2300, "gold": [120, 240], "hostile": true, "color": "4e5a3a", "casts": "hex",
		"drops": [["blue_potion", 1.0], ["red_potion", 1.0]],
		"abilities": ["root", "venom_2", "dread_touch"], "control": 0.5,
	},
	# The Wreckers' Cave, the Shoal Isles and the Coiled Temple (docs/MAPS.md
	# 13): numbers by same-level neighbours; Balance checks them.
	"tide_crab": {
		"level": 24, "family": "crustacean", "name": "Tide Crab", "hp": 380, "min_hit": 15, "max_hit": 27, "armor": 9,
		"melee": 50, "evasion": 32, "move_delay": 9, "aggro": 4,
		"xp": 430, "gold": [0, 10], "hostile": true, "color": "8a5a3a",
		"drops": [["raw_meat", 0.3], ["red_potion", 0.1]],
		"abilities": ["crush"],
	},
	"wreck_looter": {
		"level": 22, "family": "humanoid", "name": "Wreck Looter", "hp": 280, "min_hit": 13, "max_hit": 24, "armor": 4,
		"melee": 48, "evasion": 50, "move_delay": 8, "aggro": 7,
		"xp": 330, "gold": [20, 60], "hostile": true, "color": "6a5a48",
		"drops": [["red_potion", 0.15], ["iron_ore", 0.15]],
		"abilities": ["rend"],
	},
	"drowned_sailor": {
		"level": 26, "family": "undead", "name": "Drowned Sailor", "hp": 400, "min_hit": 18, "max_hit": 32, "armor": 6,
		"melee": 56, "evasion": 48, "move_delay": 9, "aggro": 6,
		"xp": 480, "gold": [10, 40], "hostile": true, "color": "5a7a7a",
		"drops": [["blue_potion", 0.2]],
		"abilities": ["venom_1"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"lamplighter": {
		"level": 30, "family": "humanoid", "boss": true, "name": "the Lamplighter", "hp": 1170, "min_hit": 24, "max_hit": 42, "armor": 8,
		"melee": 68, "evasion": 70, "move_delay": 8, "aggro": 7,
		"xp": 2400, "gold": [140, 280], "hostile": true, "color": "c09040", "casts": "powder_shot",
		"drops": [["blue_potion", 1.0], ["red_potion", 1.0]],
		"abilities": ["rally", "rend"], "control": 0.5,
	},
	"shoal_crab": {
		"level": 26, "family": "crustacean", "name": "Shoal Crab", "hp": 430, "min_hit": 16, "max_hit": 28, "armor": 10,
		"melee": 52, "evasion": 34, "move_delay": 9, "aggro": 4,
		"xp": 470, "gold": [0, 12], "hostile": true, "color": "b07850",
		"drops": [["raw_meat", 0.3]],
		"abilities": ["crush"],
	},
	"gull_harpy": {
		"level": 28, "family": "beast", "name": "Gull Harpy", "hp": 300, "min_hit": 14, "max_hit": 26, "armor": 3,
		"melee": 54, "evasion": 72, "move_delay": 5, "aggro": 7,
		"xp": 440, "gold": [10, 40], "hostile": true, "color": "c8c0b0",
		"drops": [["red_potion", 0.15]],
		"abilities": ["pounce"],
	},
	"coilkin": {
		"level": 28, "family": "serpent", "name": "Coilkin", "hp": 360, "min_hit": 17, "max_hit": 30, "armor": 6,
		"melee": 58, "evasion": 64, "move_delay": 7, "aggro": 7,
		"xp": 470, "gold": [20, 60], "hostile": true, "color": "4a7a5a",
		"drops": [["blue_potion", 0.2]],
		"abilities": ["venom_2"],
	},
	"coil_priestess": {
		"level": 32, "family": "serpent", "name": "Coil Priestess", "hp": 320, "min_hit": 14, "max_hit": 24, "armor": 5,
		"melee": 50, "evasion": 70, "move_delay": 8, "aggro": 7,
		"xp": 560, "gold": [30, 80], "hostile": true, "color": "6a4a8a", "casts": "hex",
		"drops": [["blue_potion", 0.3]],
		"control": 0.8,
	},
	"coiled_queen": {
		"level": 36, "family": "serpent", "boss": true, "name": "the Coiled Queen", "hp": 1500, "min_hit": 32, "max_hit": 54, "armor": 10,
		"melee": 80, "evasion": 84, "move_delay": 8, "aggro": 7,
		"xp": 3300, "gold": [200, 400], "hostile": true, "color": "3a6a4a",
		"drops": [["blue_potion", 1.0], ["red_potion", 1.0]],
		"abilities": ["stone_gaze", "venom_3", "rend"], "control": 0.4,
	},
	"highwayman": {
		"level": 20, "family": "humanoid", "name": "Highwayman", "hp": 229, "min_hit": 12, "max_hit": 21, "armor": 4,
		"melee": 40, "evasion": 47, "move_delay": 8, "aggro": 7,
		"xp": 281, "gold": [25, 70], "hostile": true, "color": "7a3a2a",
		"drops": [["red_potion", 0.25], ["iron_ore", 0.2], ["highwayman_sabre", 0.005]],
		"abilities": ["rend"],
	},
	"lynx": {
		"level": 20, "family": "feline", "name": "Lynx", "hp": 195, "min_hit": 12, "max_hit": 21, "armor": 1,
		"melee": 44, "evasion": 66, "move_delay": 6, "aggro": 6,
		"xp": 310, "gold": [0, 0], "hostile": true, "color": "b89a6a",
		"drops": [["hide", 0.6]],
		"abilities": ["pounce"], "attack_delay": CREATURE_ATTACK_FAST,
	},
	"carapace_beetle": {
		"level": 20, "family": "insect", "name": "Carapace Beetle", "hp": 321, "min_hit": 10, "max_hit": 19, "armor": 7,
		"melee": 36, "evasion": 28, "move_delay": 9, "aggro": 4,
		"xp": 338, "gold": [0, 0], "hostile": true, "color": "6a5a2a",
		"drops": [["iron_ore", 0.3], ["carapace_buckler", 0.005]],
		"attack_delay": CREATURE_ATTACK_SLOW,
	},
	"marsh_wisp": {
		"level": 20, "family": "wisp", "name": "Marsh Wisp", "hp": 183, "min_hit": 5, "max_hit": 8, "armor": 0,
		"melee": 20, "evasion": 52, "move_delay": 7, "aggro": 8,
		"xp": 338, "gold": [0, 12], "hostile": true, "color": "9ae0a0", "casts": "wisp_bolt",
		"drops": [["blue_potion", 0.3], ["wisplight_staff", 0.005]],
		"control": 0.8, "ward": 30,
	},
	"bull_toad": {
		"level": 22, "family": "amphibian", "name": "Bull Toad", "hp": 447, "min_hit": 15, "max_hit": 27, "armor": 2,
		"melee": 43, "evasion": 36, "move_delay": 8, "aggro": 4,
		"xp": 474, "gold": [0, 0], "hostile": true, "color": "6a7a3a",
		"drops": [["red_potion", 0.12], ["toadskin_cap", 0.005]],
		"abilities": ["venom_1"],
	},
	"brown_bear": {
		"level": 22, "family": "beast", "name": "Brown Bear", "hp": 447, "min_hit": 15, "max_hit": 27, "armor": 4,
		"melee": 43, "evasion": 36, "move_delay": 7, "aggro": 5,
		"xp": 474, "gold": [0, 0], "hostile": true, "color": "6a4a2a",
		"drops": [["raw_meat", 0.35], ["hide", 0.9], ["red_potion", 0.15]],
		"abilities": ["rend"],
	},
	"thornback": {
		"level": 24, "family": "plant", "name": "Thornback", "hp": 374, "min_hit": 12, "max_hit": 21, "armor": 5,
		"melee": 42, "evasion": 33, "move_delay": 10, "aggro": 4,
		"xp": 421, "gold": [0, 0], "hostile": true, "color": "4a6a2a",
		"drops": [["wood", 0.5], ["thornwood_bow", 0.005]],
		"abilities": ["root", "venom_1"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"cave_weaver": {
		"level": 24, "family": "arachnid", "name": "Cave Weaver", "hp": 267, "min_hit": 13, "max_hit": 23, "armor": 2,
		"melee": 46, "evasion": 56, "move_delay": 6, "aggro": 6,
		"xp": 351, "gold": [0, 0], "hostile": true, "color": "8a8070",
		"drops": [["silk", 0.6]],
		"abilities": ["venom_2"],
	},
	"catacomb_warden": {
		"level": 26, "family": "undead", "boss": true, "name": "Catacomb Warden", "hp": 1142, "min_hit": 18, "max_hit": 32, "armor": 8,
		"melee": 59, "evasion": 66, "move_delay": 8, "aggro": 7,
		"xp": 1933, "gold": [90, 180], "hostile": true, "color": "b8b098",
		"drops": [["blue_potion", 1.0], ["bronze_ore", 1.0], ["gravewarden_bulwark", 0.03]],
		"abilities": ["charge", "rend"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.5,
	},
	"mountain_goat": {
		"level": 26, "family": "beast", "name": "Mountain Goat", "hp": 286, "min_hit": 14, "max_hit": 25, "armor": 3,
		"melee": 49, "evasion": 60, "move_delay": 6, "aggro": 5,
		"xp": 387, "gold": [0, 0], "hostile": true, "color": "d8d4c8",
		"drops": [["raw_meat", 0.35], ["hide", 0.7]],
		"abilities": ["charge"],
	},
	"rock_golem": {
		"level": 28, "family": "golem", "name": "Rock Golem", "hp": 547, "min_hit": 17, "max_hit": 31, "armor": 10,
		"melee": 52, "evasion": 45, "move_delay": 10, "aggro": 5,
		"xp": 634, "gold": [0, 20], "hostile": true, "color": "8a8478",
		"drops": [["iron_ore", 0.8]],
		"abilities": ["crush"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.6,
	},
	"bone_guard": {
		"level": 30, "family": "undead", "name": "Bone Guard", "hp": 451, "min_hit": 13, "max_hit": 24, "armor": 9,
		"melee": 49, "evasion": 41, "move_delay": 9, "aggro": 6,
		"xp": 552, "gold": [20, 60], "hostile": true, "color": "d0c8b0",
		"drops": [["blue_potion", 0.2], ["iron_ore", 0.2], ["gravewarden_bulwark", 0.005]],
		"abilities": ["crush"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"barrow_wight": {
		"level": 30, "family": "spirit", "name": "Barrow Wight", "hp": 322, "min_hit": 15, "max_hit": 27, "armor": 4,
		"melee": 55, "evasion": 69, "move_delay": 7, "aggro": 7,
		"xp": 460, "gold": [25, 70], "hostile": true, "color": "a0b8c8", "casts": "chill",
		"drops": [["blue_potion", 0.35]],
		"abilities": ["dread_touch"], "control": 0.8,
	},
	"frost_wolf": {
		"level": 26, "family": "beast", "name": "Frost Wolf", "hp": 286, "min_hit": 14, "max_hit": 25, "armor": 2,
		"melee": 49, "evasion": 60, "move_delay": 7, "aggro": 6,
		"xp": 387, "gold": [0, 10], "hostile": true, "color": "c8d4e0",
		"drops": [["raw_meat", 0.35], ["hide", 0.6], ["red_potion", 0.12]],
		"abilities": ["fury", "frost_bite"],
	},
	"snow_troll": {
		"level": 30, "family": "troll", "name": "Snow Troll", "hp": 580, "min_hit": 18, "max_hit": 32, "armor": 5,
		"melee": 55, "evasion": 48, "move_delay": 8, "aggro": 5,
		"xp": 689, "gold": [10, 40], "hostile": true, "color": "8a9aa8",
		"drops": [["red_potion", 0.3], ["hide", 0.4], ["trollbone_club", 0.005], ["troll_heart_amulet", 0.005]],
		"abilities": ["crush"], "attack_delay": CREATURE_ATTACK_SLOW, "regen": 6,
	},
	"frost_slime": {
		"level": 30, "family": "slime", "name": "Frost Slime", "hp": 837, "min_hit": 7, "max_hit": 12, "armor": 3,
		"melee": 44, "evasion": 123, "move_delay": 10, "aggro": 4,
		"xp": 643, "gold": [0, 10], "hostile": true, "color": "a8d8f0",
		"drops": [["blue_potion", 0.2], ["gelshield", 0.005]],
		"abilities": ["frost_bite"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"frost_wisp": {
		"level": 30, "family": "wisp", "name": "Frost Wisp", "hp": 258, "min_hit": 6, "max_hit": 11, "armor": 0,
		"melee": 27, "evasion": 75, "move_delay": 7, "aggro": 8,
		"xp": 552, "gold": [0, 16], "hostile": true, "color": "b8e0ff", "casts": "frost_bolt",
		"drops": [["blue_potion", 0.35], ["wisplight_staff", 0.005]],
		"control": 0.8, "ward": 30,
	},
	"walrus": {
		"level": 32, "family": "beast", "name": "Walrus", "hp": 476, "min_hit": 14, "max_hit": 25, "armor": 6,
		"melee": 52, "evasion": 44, "move_delay": 10, "aggro": 4,
		"xp": 596, "gold": [0, 0], "hostile": true, "color": "8a6a54",
		"drops": [["hide", 0.8], ["raw_fish", 0.5]],
		"abilities": ["charge"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"snow_leopard": {
		"level": 32, "family": "feline", "name": "Snow Leopard", "hp": 289, "min_hit": 15, "max_hit": 28, "armor": 2,
		"melee": 63, "evasion": 102, "move_delay": 6, "aggro": 6,
		"xp": 547, "gold": [0, 0], "hostile": true, "color": "e0e0d8",
		"drops": [["hide", 0.7], ["stalker_claws", 0.005]],
		"abilities": ["pounce", "rend"], "attack_delay": CREATURE_ATTACK_FAST,
	},
	"rime_skeleton": {
		"level": 33, "family": "undead", "name": "Rime Skeleton", "hp": 349, "min_hit": 16, "max_hit": 28, "armor": 7,
		"melee": 59, "evasion": 75, "move_delay": 9, "aggro": 6,
		"xp": 516, "gold": [15, 50], "hostile": true, "color": "cfe0ec",
		"drops": [["blue_potion", 0.2], ["iron_ore", 0.2], ["gravewarden_bulwark", 0.005]],
		"abilities": ["frost_bite"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"snow_warg": {
		"level": 34, "family": "beast", "name": "Snow Warg", "hp": 358, "min_hit": 16, "max_hit": 29, "armor": 3,
		"melee": 60, "evasion": 77, "move_delay": 6, "aggro": 7,
		"xp": 535, "gold": [0, 0], "hostile": true, "color": "e8ecf0",
		"drops": [["hide", 0.8]],
		"abilities": ["fury", "frost_bite"],
	},
	"rime_crawler": {
		"level": 37, "family": "arachnid", "name": "Rime Crawler", "hp": 384, "min_hit": 17, "max_hit": 30, "armor": 4,
		"melee": 65, "evasion": 83, "move_delay": 6, "aggro": 6,
		"xp": 592, "gold": [0, 0], "hostile": true, "color": "9ab8c8",
		"drops": [["silk", 0.6]],
		"abilities": ["venom_2", "frost_bite"],
	},
	"polar_bear": {
		"level": 40, "family": "beast", "name": "Polar Bear", "hp": 738, "min_hit": 21, "max_hit": 38, "armor": 8,
		"melee": 68, "evasion": 63, "move_delay": 7, "aggro": 5,
		"xp": 976, "gold": [0, 0], "hostile": true, "color": "f0f0ec",
		"drops": [["hide", 1.0], ["red_potion", 0.2]],
		"abilities": ["rend", "charge"],
	},
	"frost_giant": {
		"level": 40, "family": "giant", "name": "Frost Giant", "hp": 738, "min_hit": 21, "max_hit": 38, "armor": 9,
		"melee": 68, "evasion": 63, "move_delay": 9, "aggro": 7,
		"xp": 976, "gold": [40, 110], "hostile": true, "color": "a0c0d8", "casts": "thrown_rock",
		"drops": [["blue_potion", 0.3], ["iron_ore", 0.5], ["rime_heart", 0.1], ["giantsplitter", 0.005]],
		"abilities": ["crush"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.6,
	},
	"ice_golem": {
		"level": 42, "family": "golem", "name": "Ice Golem", "hp": 769, "min_hit": 22, "max_hit": 39, "armor": 14,
		"melee": 71, "evasion": 66, "move_delay": 10, "aggro": 5,
		"xp": 1036, "gold": [0, 30], "hostile": true, "color": "b0d8f0",
		"drops": [["iron_ore", 1.0], ["rime_heart", 0.15], ["golemheart_plate", 0.005]],
		"abilities": ["crush", "frost_bite"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.6,
	},
	"winter_shaman": {
		"level": 42, "family": "humanoid", "name": "Winter Shaman", "hp": 342, "min_hit": 7, "max_hit": 13, "armor": 3,
		"melee": 36, "evasion": 103, "move_delay": 8, "aggro": 8,
		"xp": 829, "gold": [40, 120], "hostile": true, "color": "d8e8f8", "casts": "frost_bolt",
		"drops": [["blue_potion", 0.4], ["bluebell", 0.3]],
		"abilities": ["frost_rain"], "control": 0.8, "ward": 20,
	},
	"rime_hound": {
		"level": 44, "family": "beast", "name": "Rime Hound", "hp": 444, "min_hit": 18, "max_hit": 34, "armor": 5,
		"melee": 74, "evasion": 98, "move_delay": 6, "aggro": 7,
		"xp": 731, "gold": [0, 0], "hostile": true, "color": "9ad0f0",
		"drops": [["hide", 0.8]],
		"abilities": ["fury", "frost_bite"], "attack_delay": CREATURE_ATTACK_FAST,
	},
	"ice_wyvern": {
		"level": 44, "family": "drake", "name": "Ice Wyvern", "hp": 444, "min_hit": 18, "max_hit": 34, "armor": 6,
		"melee": 74, "evasion": 98, "move_delay": 6, "aggro": 8,
		"xp": 731, "gold": [30, 90], "hostile": true, "color": "a0d8f8",
		"drops": [["blue_potion", 0.4], ["red_potion", 0.4], ["drakescale_mail", 0.005]],
		"abilities": ["frost_rain"], "control": 0.4, "shrug": 0.65,
	},
	"banshee": {
		"level": 45, "family": "spirit", "name": "Banshee", "hp": 453, "min_hit": 19, "max_hit": 34, "armor": 4,
		"melee": 75, "evasion": 100, "move_delay": 7, "aggro": 8,
		"xp": 751, "gold": [30, 90], "hostile": true, "color": "e0e8f0", "casts": "chill",
		"drops": [["blue_potion", 0.4], ["wailing_shroud", 0.005], ["wailing_lantern", 0.005]],
		"abilities": ["dread_touch", "venom_3"], "control": 0.8,
	},
	"rime_wyrm": {
		"level": 50, "family": "drake", "boss": true, "name": "Rime Wyrm", "hp": 1979, "min_hit": 26, "max_hit": 47, "armor": 14,
		"melee": 98, "evasion": 121, "move_delay": 7, "aggro": 9,
		"xp": 4264, "gold": [300, 600], "hostile": true, "color": "80c0f0",
		"drops": [["blue_potion", 1.0], ["wyrmbone_bow", 0.04], ["wyrmscale_hauberk", 0.04], ["rime_heart", 1.0]],
		"abilities": ["frost_rain", "charge", "frost_bite"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.4, "shrug": 0.65,
	},
	"war_hound": {
		"level": 28, "family": "beast", "name": "War Hound", "hp": 304, "min_hit": 14, "max_hit": 26, "armor": 3,
		"melee": 52, "evasion": 64, "move_delay": 6, "aggro": 7,
		"xp": 423, "gold": [0, 0], "hostile": true, "color": "6a5a4a",
		"drops": [["hide", 0.6]],
		"abilities": ["fury"],
	},
	"deserter": {
		"level": 31, "family": "humanoid", "name": "Deserter", "hp": 331, "min_hit": 15, "max_hit": 27, "armor": 6,
		"melee": 56, "evasion": 71, "move_delay": 8, "aggro": 7,
		"xp": 478, "gold": [25, 70], "hostile": true, "color": "7a6a5a",
		"drops": [["red_potion", 0.3], ["iron_ore", 0.2]],
		"abilities": ["rend"],
	},
	"sand_cobra": {
		"level": 30, "family": "serpent", "name": "Sand Cobra", "hp": 274, "min_hit": 15, "max_hit": 27, "armor": 2,
		"melee": 60, "evasion": 96, "move_delay": 6, "aggro": 6,
		"xp": 506, "gold": [0, 0], "hostile": true, "color": "c8a060",
		"drops": [["red_potion", 0.12], ["basilisk_eye_circlet", 0.005]],
		"abilities": ["venom_2"],
	},
	"giant_scorpion": {
		"level": 32, "family": "arachnid", "name": "Giant Scorpion", "hp": 476, "min_hit": 14, "max_hit": 25, "armor": 9,
		"melee": 52, "evasion": 44, "move_delay": 8, "aggro": 5,
		"xp": 596, "gold": [0, 0], "hostile": true, "color": "8a5a2a",
		"drops": [["red_potion", 0.15]],
		"abilities": ["venom_2", "crush"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"cinder_hound": {
		"level": 35, "family": "beast", "name": "Cinder Hound", "hp": 367, "min_hit": 16, "max_hit": 29, "armor": 4,
		"melee": 62, "evasion": 79, "move_delay": 6, "aggro": 7,
		"xp": 554, "gold": [0, 0], "hostile": true, "color": "8a3a2a",
		"drops": [["hide", 0.6]],
		"abilities": ["fury", "burn"],
	},
	"dune_stalker": {
		"level": 35, "family": "feline", "name": "Dune Stalker", "hp": 312, "min_hit": 16, "max_hit": 29, "armor": 3,
		"melee": 68, "evasion": 111, "move_delay": 6, "aggro": 7,
		"xp": 609, "gold": [0, 0], "hostile": true, "color": "d0a860",
		"drops": [["hide", 0.8], ["stalker_claws", 0.005]],
		"abilities": ["pounce", "rend"], "attack_delay": CREATURE_ATTACK_FAST,
	},
	"basilisk": {
		"level": 36, "family": "serpent", "name": "Basilisk", "hp": 375, "min_hit": 16, "max_hit": 30, "armor": 6,
		"melee": 63, "evasion": 81, "move_delay": 8, "aggro": 6,
		"xp": 573, "gold": [0, 30], "hostile": true, "color": "6a8a4a",
		"drops": [["red_potion", 0.2], ["hide", 0.5], ["basilisk_eye_circlet", 0.005]],
		"abilities": ["venom_2", "stone_gaze"],
	},
	"dune_rhino": {
		"level": 36, "family": "beast", "name": "Dune Rhino", "hp": 676, "min_hit": 20, "max_hit": 36, "armor": 10,
		"melee": 63, "evasion": 57, "move_delay": 7, "aggro": 5,
		"xp": 860, "gold": [0, 0], "hostile": true, "color": "9a8a7a",
		"drops": [["raw_meat", 0.35], ["hide", 1.0]],
		"abilities": ["charge"],
	},
	"tomb_mummy": {
		"level": 37, "family": "undead", "name": "Tomb Mummy", "hp": 538, "min_hit": 15, "max_hit": 27, "armor": 6,
		"melee": 58, "evasion": 50, "move_delay": 10, "aggro": 6,
		"xp": 711, "gold": [30, 90], "hostile": true, "color": "c8b890",
		"drops": [["blue_potion", 0.3], ["silk", 0.3], ["grave_salt", 0.15]],
		"abilities": ["dread_touch"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.8,
	},
	"salamander": {
		"level": 38, "family": "reptile", "name": "Salamander", "hp": 393, "min_hit": 17, "max_hit": 31, "armor": 5,
		"melee": 66, "evasion": 85, "move_delay": 7, "aggro": 6,
		"xp": 612, "gold": [0, 0], "hostile": true, "color": "d0602a",
		"drops": [["red_potion", 0.2], ["salamander_helm", 0.005]],
		"abilities": ["burn"],
	},
	"fire_imp": {
		"level": 40, "family": "demon", "name": "Fire Imp", "hp": 349, "min_hit": 17, "max_hit": 32, "armor": 4,
		"melee": 75, "evasion": 125, "move_delay": 6, "aggro": 8,
		"xp": 716, "gold": [20, 60], "hostile": true, "color": "e04a2a", "casts": "fire_bolt",
		"drops": [["blue_potion", 0.3], ["infernal_brand", 0.005]],
		"attack_delay": CREATURE_ATTACK_FAST, "control": 0.8, "shrug": 0.2,
	},
	"magma_golem": {
		"level": 42, "family": "golem", "name": "Magma Golem", "hp": 769, "min_hit": 22, "max_hit": 39, "armor": 13,
		"melee": 71, "evasion": 66, "move_delay": 10, "aggro": 5,
		"xp": 1036, "gold": [0, 40], "hostile": true, "color": "a03a1a",
		"drops": [["iron_ore", 1.0], ["obsidian_shard", 0.15], ["golemheart_plate", 0.005]],
		"abilities": ["crush", "burn"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.6,
	},
	"ash_giant": {
		"level": 44, "family": "giant", "name": "Ash Giant", "hp": 800, "min_hit": 22, "max_hit": 40, "armor": 10,
		"melee": 74, "evasion": 69, "move_delay": 9, "aggro": 7,
		"xp": 1096, "gold": [50, 140], "hostile": true, "color": "6a6a6a", "casts": "thrown_rock",
		"drops": [["blue_potion", 0.3], ["iron_ore", 0.5], ["giantsplitter", 0.005]],
		"abilities": ["crush"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.6,
	},
	"drake": {
		"level": 44, "family": "drake", "name": "Drake", "hp": 444, "min_hit": 18, "max_hit": 34, "armor": 7,
		"melee": 74, "evasion": 98, "move_delay": 6, "aggro": 8,
		"xp": 731, "gold": [40, 110], "hostile": true, "color": "c04a2a",
		"drops": [["blue_potion", 0.4], ["red_potion", 0.4], ["dragon_scale", 0.15], ["drakescale_mail", 0.005]],
		"abilities": ["fire_rain", "burn"], "control": 0.4, "shrug": 0.65,
	},
	"flame_wraith": {
		"level": 46, "family": "spirit", "name": "Flame Wraith", "hp": 461, "min_hit": 19, "max_hit": 34, "armor": 5,
		"melee": 76, "evasion": 102, "move_delay": 7, "aggro": 8,
		"xp": 771, "gold": [40, 110], "hostile": true, "color": "f0a040", "casts": "fire_bolt",
		"drops": [["blue_potion", 0.4], ["wailing_shroud", 0.005]],
		"abilities": ["dread_touch", "burn"], "control": 0.8,
	},
	"elder_drake": {
		"level": 48, "family": "drake", "name": "Elder Drake", "hp": 1052, "min_hit": 23, "max_hit": 42, "armor": 10,
		"melee": 91, "evasion": 117, "move_delay": 7, "aggro": 8,
		"xp": 2029, "gold": [80, 200], "hostile": true, "color": "a02a1a",
		"drops": [["blue_potion", 0.6], ["hide", 0.5], ["dragon_scale", 0.15], ["drakescale_mail", 0.005]],
		"abilities": ["fire_rain", "charge", "burn"], "control": 0.4, "shrug": 0.65,
	},
	"infernal": {
		"level": 49, "family": "demon", "name": "Infernal", "hp": 486, "min_hit": 20, "max_hit": 36, "armor": 9,
		"melee": 80, "evasion": 108, "move_delay": 7, "aggro": 8,
		"xp": 832, "gold": [60, 160], "hostile": true, "color": "701a1a", "casts": "fire_bolt",
		"drops": [["blue_potion", 0.5], ["infernal_brand", 0.005], ["ember_seal", 0.005]],
		"abilities": ["burn", "dread_touch"], "control": 0.6, "shrug": 0.4,
	},
	"ashen_dragon": {
		"level": 54, "family": "drake", "boss": true, "name": "Ashen Dragon", "hp": 2111, "min_hit": 27, "max_hit": 49, "armor": 16,
		"melee": 104, "evasion": 130, "move_delay": 7, "aggro": 9,
		"xp": 4680, "gold": [500, 900], "hostile": true, "color": "5a4a4a",
		"drops": [["blue_potion", 1.0], ["ashen_dragonplate", 0.04], ["cinderwing_axe", 0.04], ["dragon_scale", 1.0]],
		"abilities": ["fire_rain", "charge", "burn"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.4, "shrug": 0.8,
	},
	"cutthroat": {
		"level": 44, "family": "pirate", "name": "Cutthroat", "hp": 444, "min_hit": 18, "max_hit": 34, "armor": 6,
		"melee": 74, "evasion": 98, "move_delay": 7, "aggro": 7,
		"xp": 731, "gold": [50, 130], "hostile": true, "color": "7a2a3a",
		"drops": [["red_potion", 0.4], ["silk", 0.2], ["corsair_cutlass", 0.005]],
		"abilities": ["rend"],
	},
	"reef_crab": {
		"level": 44, "family": "crustacean", "name": "Reef Crab", "hp": 622, "min_hit": 17, "max_hit": 30, "armor": 14,
		"melee": 66, "evasion": 59, "move_delay": 9, "aggro": 4,
		"xp": 877, "gold": [0, 0], "hostile": true, "color": "d06a4a",
		"drops": [["raw_fish", 0.5]],
		"abilities": ["crush"], "attack_delay": CREATURE_ATTACK_SLOW,
	},
	"powder_gunner": {
		"level": 45, "family": "pirate", "name": "Powder Gunner", "hp": 362, "min_hit": 7, "max_hit": 14, "armor": 4,
		"melee": 37, "evasion": 110, "move_delay": 8, "aggro": 8,
		"xp": 901, "gold": [60, 150], "hostile": true, "color": "4a3a3a", "casts": "powder_shot",
		"drops": [["arrow", 0.5], ["blue_potion", 0.3], ["corsair_cutlass", 0.005]],
	},
	"siren": {
		"level": 46, "family": "sea folk", "name": "Siren", "hp": 461, "min_hit": 19, "max_hit": 34, "armor": 4,
		"melee": 76, "evasion": 102, "move_delay": 7, "aggro": 8,
		"xp": 771, "gold": [50, 150], "hostile": true, "color": "70c0c0", "casts": "chill",
		"drops": [["blue_potion", 0.5], ["raw_fish", 0.4], ["abyssal_pearl", 0.15], ["sirenscale_leathers", 0.005], ["tideglass_ring", 0.005]],
		"abilities": ["siren_song"], "control": 0.6, "shrug": 0.4,
	},
	"sea_serpent": {
		"level": 47, "family": "serpent", "name": "Sea Serpent", "hp": 845, "min_hit": 23, "max_hit": 42, "armor": 8,
		"melee": 78, "evasion": 73, "move_delay": 7, "aggro": 6,
		"xp": 1187, "gold": [0, 0], "hostile": true, "color": "3a7a8a",
		"drops": [["red_potion", 0.4], ["abyssal_pearl", 0.1]],
		"abilities": ["venom_3", "frost_bite"],
	},
	"corsair_captain": {
		"level": 48, "family": "pirate", "name": "Corsair Captain", "hp": 1052, "min_hit": 23, "max_hit": 42, "armor": 10,
		"melee": 91, "evasion": 117, "move_delay": 7, "aggro": 8,
		"xp": 2029, "gold": [150, 400], "hostile": true, "color": "5a1a2a",
		"drops": [["blue_potion", 0.6], ["gold_ore", 0.5], ["corsair_cutlass", 0.03], ["captain_sabre", 0.04], ["corsair_buckler", 0.04], ["banner_thread", 1.0]],
		"abilities": ["rally", "rend"], "control": 0.6,
	},
	"drowned_one": {
		"level": 50, "family": "undead", "name": "Drowned One", "hp": 693, "min_hit": 18, "max_hit": 33, "armor": 10,
		"melee": 73, "evasion": 66, "move_delay": 8, "aggro": 7,
		"xp": 1023, "gold": [60, 160], "hostile": true, "color": "4a6a7a",
		"drops": [["blue_potion", 0.4], ["grave_salt", 0.15]],
		"abilities": ["dread_touch", "frost_bite"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.6,
	},
	"leviathan": {
		"level": 55, "family": "sea folk", "boss": true, "name": "Leviathan", "hp": 2144, "min_hit": 27, "max_hit": 50, "armor": 18,
		"melee": 105, "evasion": 133, "move_delay": 8, "aggro": 9,
		"xp": 4785, "gold": [600, 1100], "hostile": true, "color": "2a4a6a",
		"drops": [["blue_potion", 1.0], ["leviathan_hide", 0.04], ["abyssal_cowl", 0.04], ["abyssal_pearl", 1.0]],
		"abilities": ["frost_rain", "crush", "siren_song"], "attack_delay": CREATURE_ATTACK_SLOW, "control": 0.4, "shrug": 0.8,
	},
	# Faction soldiers (docs/FACTIONS.md). "side" makes them friends of their
	# side and enemies of the other: they attack and can be attacked only by
	# characters of the other side, and pay faction points when killed.
	"concord_guard": {
		"level": 40, "family": "humanoid", "side": "concord", "name": "Concord Guard", "hp": 2400, "min_hit": 30, "max_hit": 48, "armor": 12,
		"melee": 120, "evasion": 90, "move_delay": 6, "aggro": 8,
		"xp": 600, "gold": [0, 0], "hostile": false, "color": "3a5aa8",
		"drops": [],
		"idle": "Move along, citizen.",
	},
	"concord_patrol": {
		"level": 18, "family": "humanoid", "side": "concord", "name": "Concord Patrol", "hp": 240, "min_hit": 9, "max_hit": 17, "armor": 6,
		"melee": 38, "evasion": 34, "move_delay": 7, "aggro": 7,
		"xp": 160, "gold": [10, 30], "hostile": false, "color": "4a6ab0",
		"drops": [["red_potion", 0.3], ["iron_ore", 0.15], ["highwayman_sabre", 0.005]],
		"idle": "The roads are watched. Travel safe.",
	},
	"ember_raider": {
		"level": 26, "family": "humanoid", "side": "host", "name": "Ember Raider", "hp": 420, "min_hit": 13, "max_hit": 24, "armor": 7,
		"melee": 52, "evasion": 48, "move_delay": 7, "aggro": 8,
		"xp": 260, "gold": [20, 60], "hostile": false, "color": "a03a2a",
		"drops": [["red_potion", 0.3], ["iron_ore", 0.15]],
		"abilities": ["rend"],
		"idle": "The Host remembers who stands aside.",
	},
	"concord_soldier": {
		"level": 30, "family": "humanoid", "side": "concord", "name": "Concord Soldier", "hp": 520, "min_hit": 15, "max_hit": 27, "armor": 9,
		"melee": 58, "evasion": 54, "move_delay": 7, "aggro": 8,
		"xp": 300, "gold": [30, 70], "hostile": false, "color": "3a5ab0",
		"drops": [["red_potion", 0.3], ["iron_ore", 0.15]],
		"abilities": ["rend"],
		"idle": "Hold the line.",
	},
	"ember_soldier": {
		"level": 30, "family": "humanoid", "side": "host", "name": "Ember Soldier", "hp": 520, "min_hit": 15, "max_hit": 27, "armor": 9,
		"melee": 58, "evasion": 54, "move_delay": 7, "aggro": 8,
		"xp": 300, "gold": [30, 70], "hostile": false, "color": "a02a1a",
		"drops": [["red_potion", 0.3], ["iron_ore", 0.15]],
		"abilities": ["burn"],
		"idle": "Ash to ash.",
	},
	"warlord": {
		"name": "Warlord", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "recruiter": "ember_host", "color": "8a1a1a",
		"idle": "The Host takes only those who have bled for it.",
	},
	"concord_captain": {
		"level": 36, "family": "humanoid", "side": "concord", "name": "Concord Captain", "hp": 1300, "min_hit": 20, "max_hit": 36, "armor": 11,
		"melee": 75, "evasion": 66, "move_delay": 7, "aggro": 8,
		"xp": 900, "gold": [80, 200], "hostile": false, "color": "2a4aa0", "points": 100,
		"drops": [["blue_potion", 0.5], ["bronze_ore", 0.3], ["banner_thread", 0.1]],
		"abilities": ["rally", "rend"], "control": 0.6,
		"idle": "Report to the fort, soldier.",
	},
	"ember_captain": {
		"level": 36, "family": "humanoid", "side": "host", "name": "Ember Captain", "hp": 1300, "min_hit": 20, "max_hit": 36, "armor": 11,
		"melee": 75, "evasion": 66, "move_delay": 7, "aggro": 8,
		"xp": 900, "gold": [80, 200], "hostile": false, "color": "901a10", "points": 100,
		"drops": [["blue_potion", 0.5], ["bronze_ore", 0.3], ["banner_thread", 0.1]],
		"abilities": ["rally", "burn"], "control": 0.6,
		"idle": "Burn bright, die young.",
	},
	"concord_general": {
		"level": 48, "family": "humanoid", "side": "concord", "name": "General Varrow", "hp": 5200, "min_hit": 34, "max_hit": 58, "armor": 15,
		"melee": 110, "evasion": 90, "move_delay": 7, "aggro": 9,
		"xp": 6000, "gold": [400, 800], "hostile": false, "color": "1a3a90", "points": 300, "respawn": 24000,
		"drops": [["blue_potion", 1.0], ["silver_ore", 1.0], ["lightbringer_maul", 0.04], ["marshal_greathelm", 0.04], ["banner_thread", 1.0]],
		"abilities": ["rally", "charge", "rend"], "control": 0.4, "shrug": 0.5,
		"idle": "The Concord endures.",
	},
	"ember_general": {
		"level": 48, "family": "humanoid", "side": "host", "name": "Pyre-General Sorn", "hp": 5200, "min_hit": 34, "max_hit": 58, "armor": 15,
		"melee": 110, "evasion": 90, "move_delay": 7, "aggro": 9,
		"xp": 6000, "gold": [400, 800], "hostile": false, "color": "701010", "points": 300, "respawn": 24000,
		"drops": [["blue_potion", 1.0], ["silver_ore", 1.0], ["pyre_vestments", 0.04], ["cinderfists", 0.04], ["banner_thread", 1.0]],
		"abilities": ["rally", "fire_rain", "burn"], "control": 0.4, "shrug": 0.5,
		"idle": "Everything burns in the end.",
	},
	"host_guard": {
		"level": 40, "family": "humanoid", "side": "host", "name": "Host Guard", "hp": 2400, "min_hit": 30, "max_hit": 48, "armor": 12,
		"melee": 120, "evasion": 90, "move_delay": 6, "aggro": 8,
		"xp": 600, "gold": [0, 0], "hostile": false, "color": "8a1a1a",
		"drops": [],
		"idle": "Cinderfall burns for no one.",
	},
	"merchant": {
		"name": "Merchant", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "vendor": true, "color": "d9b23c",
	},
	"warden": {
		"name": "Warden", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "2f6b4f",
		"quests": ["wolves", "pack", "smithy", "bandits", "brood", "set_sail"],
		"idle": "Valemoor sleeps easier because of you.",
	},
	"smith": {
		"name": "Smith", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "crafter": true, "color": "5a5148",
		"quests": ["ore"],
		"idle": "The forge is yours.",
	},
	# The trainer at each city's training grounds (PLAN 7.3a): the same first
	# quests everywhere.
	# Artisans (PLAN 7.3): each works one trade ("trade"), like the smith.
	"carpenter": {
		"name": "Carpenter", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "crafter": true, "trade": "carpentry", "color": "8a6a40",
		"idle": "Good wood, straight grain. That is the whole secret.",
	},
	"tailor": {
		"name": "Tailor", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "crafter": true, "trade": "tailoring", "color": "9a5a7a",
		"idle": "Hides and silk, and I will dress you for the road.",
	},
	"alchemist": {
		"name": "Alchemist", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "crafter": true, "trade": "alchemy", "color": "5a8a7a",
		"idle": "Redleaf for the blood, bluebell for the mind.",
	},
	"cook": {
		"name": "Cook", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "crafter": true, "trade": "cooking", "color": "b08050",
		"idle": "Nobody fights well on an empty stomach.",
	},
	# Quest-givers of the new towns and the factions' quartermasters.
	"ranger": {
		"name": "Ranger", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "4a6a3a",
		"quests": ["sw_weavers", "sw_wraiths", "sw_rootwarden", "sw_foreman"],
		"idle": "Southwood keeps its secrets. Fewer of them now.",
	},
	"steward": {
		"name": "Steward", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "3a3040",
		"quests": ["br_drakes", "br_infernals", "br_sand_king", "br_matriarch"],
		"idle": "Blackreach stands because people like you go out there.",
	},
	"concord_quartermaster": {
		"name": "Quartermaster", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "3a5a9a",
		"quests": ["fq_concord_captain", "fq_concord_soldiers"],
		"idle": "The Dawn Guard thanks you. There is always more to do.",
	},
	"host_quartermaster": {
		"name": "Quartermaster", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "8a2a1a",
		"quests": ["fq_host_captain", "fq_host_soldiers"],
		"idle": "Ash to ash. Come back when your blade is thirsty.",
	},
	# The stable master sells horses ("sells": a list of its own).
	"stable_master": {
		"name": "Stable Master", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "vendor": true, "color": "8a6a3a",
		"sells": ["riding_horse", "war_horse", "destrier"],
		"idle": "A good horse gets you there and back. Not into town, mind.",
	},
	# The magician (docs/ITEMS.md I7): sells the scrolls, and shows each
	# class only those it may learn (World.shop_list).
	"magician": {
		"name": "Magician", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "vendor": true, "mage_shop": true, "color": "5b4fd0",
		"sells": ["scroll_mend", "scroll_firebolt", "scroll_greater_mend", "scroll_purify", "scroll_cure_poison", "scroll_release", "scroll_frost_shard", "scroll_arc_bolt", "scroll_snare", "scroll_bind", "scroll_thunderclap", "scroll_ember_lash", "scroll_second_skin", "scroll_envenom", "scroll_blind", "scroll_hailfall", "scroll_sunwrath", "scroll_glacial_maw", "scroll_revive", "scroll_veil", "scroll_homeward_gate", "scroll_immolate", "scroll_cataclysm", "scroll_restore", "scroll_hallowed_ground", "scroll_blessed_edge", "scroll_font_of_life", "scroll_oathguard", "warding_knot"],
		"idle": "Every spell worth knowing was written down once. Read it, and it is yours.",
	},
	"shipwright": {
		"name": "Shipwright", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "vendor": true, "color": "4a6a8a",
		"sells": ["rowboat", "sloop", "galleon"],
		"idle": "Coasts and lakes in a rowboat. The open sea wants a real ship, one day.",
	},
	"trainer": {
		"name": "Trainer", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "4f6b2f",
		"quests": ["g_wolves", "g_pack", "g_bandits", "g_brood"],
		"idle": "You are ready for the world beyond the grounds. Go well.",
	},
	"castaway_elder": {
		"name": "Old Corrin", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "8a7a5a",
		"quests": ["shore", "to_valemoor"],
		"idle": "The sea gives, the sea takes. Mind the crabs.",
	},
	"marshal": {
		"name": "Marshal", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "3a5a9a",
		"quests": ["crypt"], "recruiter": "dawn_guard",
		"idle": "Thornhold stands. For now.",
	},
	"north_smith": {
		"name": "Smith", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "crafter": true, "color": "6a6a74",
		"idle": "Cold iron rings truest.",
	},
	"free_speaker": {
		"name": "Free Speaker", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "renounce": true, "color": "9a9aa6",
		"idle": "No crown, no host. Only the road.",
	},
	"pardoner": {
		"name": "Keeper of the Dawn Shrine", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "pardon": true, "color": "e8d890",
		"idle": "The Dawn keeps no grudges against those who keep faith.",
	},
	# A town priest (IAO's Sacerdote): brings ghosts back to life, for free,
	# and mends the living for gold like the healer.
	# Cinderfall's keeper of the pardon, for renegades who left the Host.
	"ember_confessor": {
		"name": "Ember Confessor", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "pardon": true, "pardons": "host", "color": "b0402a",
		"idle": "The fire forgives those who return to it.",
	},
	"priest": {
		"name": "Priest", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "healer": true, "color": "f0e8c8",
		"idle": "Walk in the light.",
	},
	"healer": {
		"name": "Healer", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "healer": true, "color": "e0d8b0",
		"idle": "Rest easy. You are whole.",
	},
	"harbour_master": {
		"name": "Harbour Master", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "harbour": true, "color": "28467a",
		"idle": "Ships sail to the Mainland from here.",
	},
	# Townsfolk (docs/PEOPLE.md 3.2): they walk town errands, never fight,
	# and step aside for you.
	# The Caravan event's wagon (FACTIONS 7): it rolls, it does not fight.
	"caravan": {
		"level": 30, "family": "humanoid", "side": "concord", "name": "Supply Caravan", "hp": 2500, "min_hit": 0, "max_hit": 0, "armor": 12,
		"melee": 0, "evasion": 10, "move_delay": 8, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "8a6a3a", "drops": [], "respawn": 99999999, "event_only": true,
	},
	# The Host's supply wagon for the Caravan event (FACTIONS 7).
	"host_caravan": {
		"level": 30, "family": "humanoid", "side": "host", "name": "Host Supply Wagon", "hp": 2500, "min_hit": 0, "max_hit": 0, "armor": 12,
		"melee": 0, "evasion": 10, "move_delay": 8, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "color": "6a3a2a", "drops": [], "respawn": 99999999, "event_only": true,
	},
	"citizen": {
		"name": "Citizen", "hp": 30, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 8, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "townsfolk": true, "color": "a08a6a",
	},
	"porter": {
		"name": "Porter", "hp": 40, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 9, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "townsfolk": true, "color": "7a6040",
	},
	"fisher": {
		"name": "Fisher", "hp": 30, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 8, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "townsfolk": true, "color": "4a7a8a",
	},
	"child": {
		"name": "Child", "hp": 15, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 7, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "townsfolk": true, "color": "c0a080",
	},
	"banker": {
		"name": "Banker", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "banker": true, "color": "7a4fb5",
	},
}

const BANK_STACKS := 40

const SLOTS: Array[String] = ["weapon", "shield", "helmet", "armor", "ring", "amulet"]
## Gear families by slot (docs/ITEMS.md 3.3). Each piece of gear has one
## ("family"); a class lists the families it may use per slot ("gear").
const FAMILIES := {
	"weapon": ["sword", "axe", "mace", "dagger", "knife", "knuckles", "staff", "bow"],
	"shield": ["shield", "great_shield"],
	"helmet": ["helm", "cap", "circlet"],
	"armor": ["plate", "mail", "leather", "robe"],
	"ring": ["ring"],
	"amulet": ["amulet"],
}
const MAX_STACKS := 20
## Quick slots on the bar along the bottom of the view (keys 1 to 9, then 0).
const HOTBAR_SLOTS := 10
## How far the character sees for the purposes of filling in the map.
const SIGHT := 9

## Item logic:
##   weapons         min_hit / max_hit, rolled on every swing
##   armor, helmets  min_def / max_def, rolled when a blow lands on that part
##   shields         min_def / max_def (added to the body roll) and a block chance
##   any gear        "melee" / "evasion" add to attack / evasion power,
##                   "spell_bonus" adds that many percent to spell damage,
##                   "family" says which classes may use it (FAMILIES, CLASSES "gear"),
##                   "level" is the character level needed to equip it,
##                   "magic_resist" removes that many percent of magic damage
##   weapons         "knuckles": the wearer fights unarmed (Brawling skill);
##                   "stab": a chance, by class, of a much harder blow;
##                   "bane": a family of creature it hits a quarter harder
##   weapons         "look" picks the sprite drawn in the hand (default: sword)
const ITEMS := {
	# Faction gear (docs/FACTIONS.md 5.4): permanent, never sold or dropped,
	# worn only by members of its army at the rank it asks.
	"dawn_sword_1": {"name": "Dawnblade I", "slot": "weapon", "gear": "sword_dawn_1", "min_hit": 7, "max_hit": 11, "melee": 9, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"dawn_sword_2": {"name": "Dawnblade II", "slot": "weapon", "gear": "sword_dawn_2", "min_hit": 7, "max_hit": 12, "melee": 9, "level": 45, "army": "dawn_guard", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"dawn_sword_3": {"name": "Dawnblade III", "slot": "weapon", "gear": "sword_dawn_3", "min_hit": 7, "max_hit": 12, "melee": 10, "level": 45, "army": "dawn_guard", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"dawn_sword_4": {"name": "Dawnblade IV", "slot": "weapon", "gear": "sword_dawn_4", "min_hit": 8, "max_hit": 12, "melee": 10, "level": 45, "army": "dawn_guard", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"dawn_sword_5": {"name": "Dawnblade V", "slot": "weapon", "gear": "sword_dawn_5", "min_hit": 8, "max_hit": 13, "melee": 10, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"dawn_knuckles_1": {"look": "knuckles", "knuckles": true, "name": "Dawn Fists I", "slot": "weapon", "gear": "fists_dawn_1", "min_hit": 4, "max_hit": 8, "melee": 7, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"dawn_knuckles_2": {"look": "knuckles", "knuckles": true, "name": "Dawn Fists II", "slot": "weapon", "gear": "fists_dawn_2", "min_hit": 5, "max_hit": 8, "melee": 7, "level": 45, "army": "dawn_guard", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"dawn_knuckles_3": {"look": "knuckles", "knuckles": true, "name": "Dawn Fists III", "slot": "weapon", "gear": "fists_dawn_3", "min_hit": 5, "max_hit": 8, "melee": 7, "level": 45, "army": "dawn_guard", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"dawn_knuckles_4": {"look": "knuckles", "knuckles": true, "name": "Dawn Fists IV", "slot": "weapon", "gear": "fists_dawn_4", "min_hit": 5, "max_hit": 9, "melee": 8, "level": 45, "army": "dawn_guard", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"dawn_knuckles_5": {"look": "knuckles", "knuckles": true, "name": "Dawn Fists V", "slot": "weapon", "gear": "fists_dawn_5", "min_hit": 5, "max_hit": 9, "melee": 8, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"dawn_dagger_1": {"look": "dagger", "stab": true, "name": "Dawn Fang I", "slot": "weapon", "gear": "dagger_dawn_1", "min_hit": 4, "max_hit": 7, "melee": 7, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"dawn_dagger_2": {"look": "dagger", "stab": true, "name": "Dawn Fang II", "slot": "weapon", "gear": "dagger_dawn_2", "min_hit": 5, "max_hit": 7, "melee": 7, "level": 45, "army": "dawn_guard", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"dawn_dagger_3": {"look": "dagger", "stab": true, "name": "Dawn Fang III", "slot": "weapon", "gear": "dagger_dawn_3", "min_hit": 5, "max_hit": 7, "melee": 7, "level": 45, "army": "dawn_guard", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"dawn_dagger_4": {"look": "dagger", "stab": true, "name": "Dawn Fang IV", "slot": "weapon", "gear": "dagger_dawn_4", "min_hit": 5, "max_hit": 8, "melee": 8, "level": 45, "army": "dawn_guard", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"dawn_dagger_5": {"look": "dagger", "stab": true, "name": "Dawn Fang V", "slot": "weapon", "gear": "dagger_dawn_5", "min_hit": 5, "max_hit": 8, "melee": 8, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"dawn_staff_1": {"look": "staff", "name": "Dawn Staff I", "slot": "weapon", "gear": "staff_dawn_1", "min_hit": 1, "max_hit": 3, "spell_bonus": 16, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"dawn_staff_2": {"look": "staff", "name": "Dawn Staff II", "slot": "weapon", "gear": "staff_dawn_2", "min_hit": 1, "max_hit": 3, "spell_bonus": 17, "level": 45, "army": "dawn_guard", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"dawn_staff_3": {"look": "staff", "name": "Dawn Staff III", "slot": "weapon", "gear": "staff_dawn_3", "min_hit": 1, "max_hit": 4, "spell_bonus": 18, "level": 45, "army": "dawn_guard", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"dawn_staff_4": {"look": "staff", "name": "Dawn Staff IV", "slot": "weapon", "gear": "staff_dawn_4", "min_hit": 1, "max_hit": 4, "spell_bonus": 19, "level": 45, "army": "dawn_guard", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"dawn_staff_5": {"look": "staff", "name": "Dawn Staff V", "slot": "weapon", "gear": "staff_dawn_5", "min_hit": 1, "max_hit": 4, "spell_bonus": 20, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"dawn_bow_1": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Dawn Bow I", "slot": "weapon", "gear": "bow_dawn_1", "min_hit": 4, "max_hit": 8, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"dawn_bow_2": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Dawn Bow II", "slot": "weapon", "gear": "bow_dawn_2", "min_hit": 5, "max_hit": 8, "level": 45, "army": "dawn_guard", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"dawn_bow_3": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Dawn Bow III", "slot": "weapon", "gear": "bow_dawn_3", "min_hit": 5, "max_hit": 8, "level": 45, "army": "dawn_guard", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"dawn_bow_4": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Dawn Bow IV", "slot": "weapon", "gear": "bow_dawn_4", "min_hit": 5, "max_hit": 9, "level": 45, "army": "dawn_guard", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"dawn_bow_5": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Dawn Bow V", "slot": "weapon", "gear": "bow_dawn_5", "min_hit": 5, "max_hit": 9, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"dawn_plate_1": {"name": "Dawn Plate", "slot": "armor", "gear": "plate_dawn_1", "min_def": 7, "max_def": 11, "evasion": -8, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "plate", "source": "army", "line": "army"},
	"dawn_robe_1": {"name": "Dawn Vestment", "slot": "armor", "gear": "robe_dawn_1", "min_def": 2, "max_def": 3, "spell_bonus": 14, "magic_resist": 10, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "robe", "source": "army", "line": "army"},
	"dawn_plate_2": {"name": "Radiant Plate", "slot": "armor", "gear": "plate_dawn_2", "min_def": 7, "max_def": 12, "evasion": -8, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "plate", "source": "army", "line": "army"},
	"dawn_robe_2": {"name": "Radiant Vestment", "slot": "armor", "gear": "robe_dawn_2", "min_def": 3, "max_def": 4, "spell_bonus": 18, "magic_resist": 14, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "robe", "source": "army", "line": "army"},
	"dawn_mail_1": {"name": "Dawn Mail", "slot": "armor", "gear": "mail_dawn_1", "min_def": 6, "max_def": 9, "evasion": -4, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "mail", "source": "army", "line": "army"},
	"dawn_mail_2": {"name": "Radiant Mail", "slot": "armor", "gear": "mail_dawn_2", "min_def": 6, "max_def": 10, "evasion": -4, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "mail", "source": "army", "line": "army"},
	"dawn_leather_1": {"name": "Dawn Leathers", "slot": "armor", "gear": "leather_dawn_1", "min_def": 4, "max_def": 6, "evasion": 4, "level": 45, "army": "dawn_guard", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "leather", "source": "army", "line": "army"},
	"dawn_leather_2": {"name": "Radiant Leathers", "slot": "armor", "gear": "leather_dawn_2", "min_def": 4, "max_def": 7, "evasion": 4, "level": 45, "army": "dawn_guard", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "leather", "source": "army", "line": "army"},
	"ember_sword_1": {"name": "Emberblade I", "slot": "weapon", "gear": "sword_ember_1", "min_hit": 7, "max_hit": 11, "melee": 9, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"ember_sword_2": {"name": "Emberblade II", "slot": "weapon", "gear": "sword_ember_2", "min_hit": 7, "max_hit": 12, "melee": 9, "level": 50, "army": "ember_host", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"ember_sword_3": {"name": "Emberblade III", "slot": "weapon", "gear": "sword_ember_3", "min_hit": 7, "max_hit": 12, "melee": 10, "level": 50, "army": "ember_host", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"ember_sword_4": {"name": "Emberblade IV", "slot": "weapon", "gear": "sword_ember_4", "min_hit": 8, "max_hit": 12, "melee": 10, "level": 50, "army": "ember_host", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"ember_sword_5": {"name": "Emberblade V", "slot": "weapon", "gear": "sword_ember_5", "min_hit": 8, "max_hit": 13, "melee": 10, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "sword", "source": "army", "line": "army"},
	"ember_knuckles_1": {"look": "knuckles", "knuckles": true, "name": "Ember Fists I", "slot": "weapon", "gear": "fists_ember_1", "min_hit": 4, "max_hit": 8, "melee": 7, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"ember_knuckles_2": {"look": "knuckles", "knuckles": true, "name": "Ember Fists II", "slot": "weapon", "gear": "fists_ember_2", "min_hit": 5, "max_hit": 8, "melee": 7, "level": 50, "army": "ember_host", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"ember_knuckles_3": {"look": "knuckles", "knuckles": true, "name": "Ember Fists III", "slot": "weapon", "gear": "fists_ember_3", "min_hit": 5, "max_hit": 8, "melee": 7, "level": 50, "army": "ember_host", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"ember_knuckles_4": {"look": "knuckles", "knuckles": true, "name": "Ember Fists IV", "slot": "weapon", "gear": "fists_ember_4", "min_hit": 5, "max_hit": 9, "melee": 8, "level": 50, "army": "ember_host", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"ember_knuckles_5": {"look": "knuckles", "knuckles": true, "name": "Ember Fists V", "slot": "weapon", "gear": "fists_ember_5", "min_hit": 5, "max_hit": 9, "melee": 8, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "knuckles", "source": "army", "line": "army"},
	"ember_dagger_1": {"look": "dagger", "stab": true, "name": "Ember Fang I", "slot": "weapon", "gear": "dagger_ember_1", "min_hit": 4, "max_hit": 7, "melee": 7, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"ember_dagger_2": {"look": "dagger", "stab": true, "name": "Ember Fang II", "slot": "weapon", "gear": "dagger_ember_2", "min_hit": 5, "max_hit": 7, "melee": 7, "level": 50, "army": "ember_host", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"ember_dagger_3": {"look": "dagger", "stab": true, "name": "Ember Fang III", "slot": "weapon", "gear": "dagger_ember_3", "min_hit": 5, "max_hit": 7, "melee": 7, "level": 50, "army": "ember_host", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"ember_dagger_4": {"look": "dagger", "stab": true, "name": "Ember Fang IV", "slot": "weapon", "gear": "dagger_ember_4", "min_hit": 5, "max_hit": 8, "melee": 8, "level": 50, "army": "ember_host", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"ember_dagger_5": {"look": "dagger", "stab": true, "name": "Ember Fang V", "slot": "weapon", "gear": "dagger_ember_5", "min_hit": 5, "max_hit": 8, "melee": 8, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "dagger", "source": "army", "line": "army"},
	"ember_staff_1": {"look": "staff", "name": "Ember Staff I", "slot": "weapon", "gear": "staff_ember_1", "min_hit": 1, "max_hit": 3, "spell_bonus": 16, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"ember_staff_2": {"look": "staff", "name": "Ember Staff II", "slot": "weapon", "gear": "staff_ember_2", "min_hit": 1, "max_hit": 3, "spell_bonus": 17, "level": 50, "army": "ember_host", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"ember_staff_3": {"look": "staff", "name": "Ember Staff III", "slot": "weapon", "gear": "staff_ember_3", "min_hit": 1, "max_hit": 4, "spell_bonus": 18, "level": 50, "army": "ember_host", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"ember_staff_4": {"look": "staff", "name": "Ember Staff IV", "slot": "weapon", "gear": "staff_ember_4", "min_hit": 1, "max_hit": 4, "spell_bonus": 19, "level": 50, "army": "ember_host", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"ember_staff_5": {"look": "staff", "name": "Ember Staff V", "slot": "weapon", "gear": "staff_ember_5", "min_hit": 1, "max_hit": 4, "spell_bonus": 20, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "staff", "source": "army", "line": "army"},
	"ember_bow_1": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Ember Bow I", "slot": "weapon", "gear": "bow_ember_1", "min_hit": 4, "max_hit": 8, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"ember_bow_2": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Ember Bow II", "slot": "weapon", "gear": "bow_ember_2", "min_hit": 5, "max_hit": 8, "level": 50, "army": "ember_host", "rank": 4, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"ember_bow_3": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Ember Bow III", "slot": "weapon", "gear": "bow_ember_3", "min_hit": 5, "max_hit": 8, "level": 50, "army": "ember_host", "rank": 8, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"ember_bow_4": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Ember Bow IV", "slot": "weapon", "gear": "bow_ember_4", "min_hit": 5, "max_hit": 9, "level": 50, "army": "ember_host", "rank": 11, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"ember_bow_5": {"look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "name": "Ember Bow V", "slot": "weapon", "gear": "bow_ember_5", "min_hit": 5, "max_hit": 9, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "bow", "source": "army", "line": "army"},
	"ember_plate_1": {"name": "Ember Plate", "slot": "armor", "gear": "plate_ember_1", "min_def": 7, "max_def": 11, "evasion": -8, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "plate", "source": "army", "line": "army"},
	"ember_robe_1": {"name": "Ember Robe", "slot": "armor", "gear": "robe_ember_1", "min_def": 2, "max_def": 3, "spell_bonus": 14, "magic_resist": 10, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "robe", "source": "army", "line": "army"},
	"ember_plate_2": {"name": "Ashen Plate", "slot": "armor", "gear": "plate_ember_2", "min_def": 7, "max_def": 12, "evasion": -8, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "plate", "source": "army", "line": "army"},
	"ember_robe_2": {"name": "Ashen Robe", "slot": "armor", "gear": "robe_ember_2", "min_def": 3, "max_def": 4, "spell_bonus": 18, "magic_resist": 14, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "robe", "source": "army", "line": "army"},
	"ember_mail_1": {"name": "Ember Mail", "slot": "armor", "gear": "mail_ember_1", "min_def": 6, "max_def": 9, "evasion": -4, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "mail", "source": "army", "line": "army"},
	"ember_mail_2": {"name": "Ashen Mail", "slot": "armor", "gear": "mail_ember_2", "min_def": 6, "max_def": 10, "evasion": -4, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "mail", "source": "army", "line": "army"},
	"ember_leather_1": {"name": "Ember Leathers", "slot": "armor", "gear": "leather_ember_1", "min_def": 4, "max_def": 6, "evasion": 4, "level": 50, "army": "ember_host", "rank": 1, "permanent": true, "no_sell": true, "price": 0,
		"family": "leather", "source": "army", "line": "army"},
	"ember_leather_2": {"name": "Ashen Leathers", "slot": "armor", "gear": "leather_ember_2", "min_def": 4, "max_def": 7, "evasion": 4, "level": 50, "army": "ember_host", "rank": 15, "permanent": true, "no_sell": true, "price": 0,
		"family": "leather", "source": "army", "line": "army"},
	"red_potion": {"name": "Red potion", "heal": 35, "price": 20, "source": "shop"},
	"blue_potion": {"name": "Blue potion", "mana": 30, "price": 25, "source": "shop"},
	# Trades (PLAN 7.3): the alchemist's stronger potions (no antidote:
	# Cure Poison does that, owner, FIXES F9), the cook's food, the herbalist's herbs, and thrown weapons.
	"greater_red_potion": {"name": "Greater red potion", "heal": 90, "price": 80, "source": "craft"},
	"greater_blue_potion": {"name": "Greater blue potion", "mana": 75, "price": 90, "source": "craft"},
	# Scrolls teach a spell (docs/AI.md H2): any class with mana may read
	# them, from the spell's level. Every merchant sells them.
	# Scrolls (docs/ITEMS.md I7): sold by the magician; who may learn one is
	# its spell's "who" (Combat.spell_classes, SPELLS S0).
	"scroll_cure_poison": {"name": "Scroll of Cure Poison", "teaches": "cure_poison", "price": 100, "source": "shop"},
	"scroll_release": {"name": "Scroll of Release", "teaches": "release", "price": 1500, "source": "shop"},
	"scroll_mend": {"name": "Scroll of Mend", "teaches": "mend", "price": 60, "source": "shop"},
	"scroll_firebolt": {"name": "Scroll of Firebolt", "teaches": "firebolt", "price": 250, "source": "shop"},
	"scroll_greater_mend": {"name": "Scroll of Greater Mend", "teaches": "greater_mend", "price": 400, "source": "shop"},
	"scroll_purify": {"name": "Scroll of Purify", "teaches": "purify", "price": 1200, "source": "shop"},
	"scroll_frost_shard": {"name": "Scroll of Frost Shard", "teaches": "frost_shard", "price": 600, "source": "shop"},
	"scroll_arc_bolt": {"name": "Scroll of Arc Bolt", "teaches": "arc_bolt", "price": 1200, "source": "shop"},
	"scroll_snare": {"name": "Scroll of Snare", "teaches": "snare", "price": 2500, "source": "shop"},
	"scroll_bind": {"name": "Scroll of Bind", "teaches": "bind", "price": 3000, "source": "shop"},
	"scroll_thunderclap": {"name": "Scroll of Thunderclap", "teaches": "thunderclap", "price": 4000, "source": "shop"},
	"scroll_ember_lash": {"name": "Scroll of Ember Lash", "teaches": "ember_lash", "price": 2500, "source": "shop"},
	"scroll_second_skin": {"name": "Scroll of Second Skin", "teaches": "second_skin", "price": 9000, "source": "shop"},
	"scroll_envenom": {"name": "Scroll of Envenom", "teaches": "envenom", "price": 2000, "source": "shop"},
	"scroll_blind": {"name": "Scroll of Blind", "teaches": "blind", "price": 3500, "source": "shop"},
	"scroll_hailfall": {"name": "Scroll of Hailfall", "teaches": "hailfall", "price": 5000, "source": "shop"},
	"scroll_sunwrath": {"name": "Scroll of Sunwrath", "teaches": "sunwrath", "price": 7500, "source": "shop"},
	"scroll_glacial_maw": {"name": "Scroll of Glacial Maw", "teaches": "glacial_maw", "price": 8000, "source": "shop"},
	"scroll_revive": {"name": "Scroll of Revive", "teaches": "revive", "price": 6000, "source": "shop"},
	"scroll_veil": {"name": "Scroll of Veil", "teaches": "veil", "price": 7500, "source": "shop"},
	"scroll_homeward_gate": {"name": "Scroll of Homeward Gate", "teaches": "homeward_gate", "price": 10000, "source": "shop"},
	"scroll_immolate": {"name": "Scroll of Immolate", "teaches": "immolate", "price": 9000, "source": "shop"},
	"scroll_cataclysm": {"name": "Scroll of Cataclysm", "teaches": "cataclysm", "price": 10000, "source": "shop"},
	"scroll_restore": {"name": "Scroll of Restore", "teaches": "restore", "price": 4000, "source": "shop"},
	"scroll_hallowed_ground": {"name": "Scroll of Hallowed Ground", "teaches": "hallowed_ground", "price": 9500, "source": "shop"},
	"scroll_blessed_edge": {"name": "Scroll of Blessed Edge", "teaches": "blessed_edge", "price": 1500, "source": "shop"},
	"scroll_font_of_life": {"name": "Scroll of Font of Life", "teaches": "font_of_life", "price": 6000, "source": "shop"},
	"scroll_oathguard": {"name": "Scroll of Oathguard", "teaches": "oathguard", "price": 7500, "source": "shop"},
	# The Warding Knot (docs/ITEMS.md 3.8, I8): carried in the bag, it saves
	# everything once on a death that would drop your things, and breaks.
	"warding_knot": {"name": "Warding Knot", "saves_on_death": true, "price": 10000, "source": "shop"},
	"redleaf": {"name": "Redleaf", "price": 5, "source": "material"},
	"bluebell": {"name": "Bluebell", "price": 6, "source": "material"},
	"sunroot": {"name": "Sunroot", "price": 30, "source": "material"},
	"raw_meat": {"name": "Raw meat", "heal": 6, "price": 4, "source": "material"},
	"cooked_fish": {"name": "Cooked fish", "heal": 30, "stamina": 25, "price": 15, "source": "craft"},
	"roast_meat": {"name": "Roast meat", "heal": 40, "stamina": 35, "price": 18, "source": "craft"},
	"hunters_stew": {"name": "Hunter's stew", "heal": 30, "stamina": 60, "effect": "well_fed", "effect_ticks": 2400, "price": 40, "source": "craft"},
	"sickle": {"name": "Sickle", "price": 30, "source": "shop"},
	# Horses (PLAN 7.10): kept in the bag (never dropped), ridden with J.
	# "speed" scales the time a step takes; "hit" and "def" are the full
	# bonuses, reached with Riding 100 (half at 0).
	"riding_horse": {"name": "Riding horse", "mount": true, "permanent": true, "level": 10, "price": 5000, "speed": 0.7, "hit": 1, "def": 1, "source": "shop"},
	"war_horse": {"name": "War horse", "mount": true, "permanent": true, "level": 25, "price": 15000, "speed": 0.62, "hit": 2, "def": 3, "source": "shop"},
	"destrier": {"name": "Destrier", "mount": true, "permanent": true, "level": 40, "price": 40000, "speed": 0.55, "hit": 4, "def": 4, "source": "shop"},
	# Boats (PLAN 7.10 M2): carried in the bag (never dropped); walk into the
	# water to board, onto land to leave it. "speed" scales a stroke's time.
	"rowboat": {"name": "Rowboat", "boat": true, "permanent": true, "level": 5, "price": 3000, "speed": 1.0, "source": "shop"},
	# Ships (PLAN 7.10 M3): for the open sea too, from a dock. "nav": the
	# Navigation they need.
	"sloop": {"name": "Sloop", "boat": true, "ship": true, "permanent": true, "level": 15, "nav": 20, "price": 12000, "speed": 0.85, "source": "shop"},
	"galleon": {"name": "Galleon", "boat": true, "ship": true, "permanent": true, "level": 30, "nav": 50, "price": 40000, "speed": 0.7, "source": "shop"},
	"throwing_knife": {"name": "Throwing knife", "throw": true, "min_hit": 2, "max_hit": 5, "range": 5, "price": 3, "bundle": 10, "source": "shop"},
	"throwing_axe": {"name": "Throwing axe", "throw": true, "min_hit": 4, "max_hit": 8, "range": 4, "level": 10, "price": 10, "bundle": 5, "source": "craft"},
	"rusty_sword": {"name": "Rusty sword", "slot": "weapon", "gear": "sword_rusty", "min_hit": 2, "max_hit": 3, "price": 40, "family": "sword", "source": "kit", "line": "plain"},
	"iron_sword": {"level": 4, "name": "Iron sword", "slot": "weapon", "gear": "sword_iron", "min_hit": 4, "max_hit": 7, "melee": 5, "price": 160,
		"family": "sword", "source": "shop", "line": "plain"},
	"oak_staff": {"look": "staff", "name": "Oak staff", "slot": "weapon", "gear": "staff_oak", "min_hit": 1, "max_hit": 2, "spell_bonus": 15, "price": 140,
		"family": "staff", "source": "shop", "line": "plain"},
	"wooden_shield": {"name": "Wooden shield", "slot": "shield", "gear": "round_wood", "min_def": 1, "max_def": 2, "price": 70,
		"family": "shield", "source": "shop", "line": "plain"},
	"leather_cap": {"name": "Leather cap", "slot": "helmet", "gear": "cap_leather", "min_def": 1, "max_def": 3, "price": 35, "family": "cap", "source": "shop", "line": "plain"},
	"leather_armor": {"name": "Leather armor", "slot": "armor", "gear": "leather_plain", "min_def": 1, "max_def": 3, "price": 90, "family": "leather", "source": "shop", "line": "plain"},
	"chain_mail": {"level": 6, "name": "Chain mail", "slot": "armor", "gear": "mail_plain", "min_def": 3, "max_def": 6, "evasion": -5, "price": 260,
		"family": "mail", "source": "shop", "line": "plain"},
	"steel_sword": {"level": 10, "name": "Steel sword", "slot": "weapon", "gear": "sword_fine", "min_hit": 6, "max_hit": 10, "melee": 8, "price": 420,
		"family": "sword", "source": "shop", "line": "plain"},
	"hatchet": {"name": "Hatchet", "price": 30, "source": "shop"},
	"pickaxe": {"name": "Pickaxe", "price": 30, "source": "shop"},
	"fishing_rod": {"name": "Fishing rod", "price": 30, "source": "shop"},
	"wood": {"name": "Wood", "price": 4, "source": "material"},
	"iron_ore": {"name": "Iron ore", "price": 8, "source": "material"},
	"bronze_ore": {"name": "Bronze ore", "price": 25, "source": "material"},
	"silver_ore": {"name": "Silver ore", "price": 70, "source": "material"},
	"gold_ore": {"name": "Gold ore", "price": 180, "source": "material"},
	"raw_fish": {"name": "Fish", "heal": 12, "price": 6, "source": "material"},
	# Ranged weapons need "ammo" in the bag; one piece is used per shot and
	# its own damage roll is added to the bow's.
	"short_bow": {"look": "bow", "name": "Short bow", "slot": "weapon", "gear": "bow_short", "min_hit": 2, "max_hit": 4, "ranged": true, "range": 6,
		"ammo": "arrow", "price": 90, "family": "bow", "source": "shop", "line": "plain"},
	"long_bow": {"level": 6, "look": "bow", "name": "Long bow", "slot": "weapon", "gear": "bow_long", "min_hit": 4, "max_hit": 7, "ranged": true, "range": 8,
		"ammo": "arrow", "price": 280, "family": "bow", "source": "shop", "line": "plain"},
	"arrow": {"name": "Arrow", "min_hit": 1, "max_hit": 2, "price": 1, "bundle": 20, "no_sell": true, "source": "shop"},
	"dagger": {"stab": true, "look": "dagger", "name": "Dagger", "slot": "weapon", "gear": "dagger_iron", "min_hit": 2, "max_hit": 4, "melee": 8, "price": 70, "family": "knife", "source": "shop", "line": "plain"},
	"war_axe": {"level": 8, "look": "axe", "name": "War axe", "slot": "weapon", "gear": "axe_war", "min_hit": 5, "max_hit": 9, "price": 300,
		"family": "axe", "source": "shop", "line": "plain"},
	"iron_helm": {"level": 5, "name": "Iron helm", "slot": "helmet", "gear": "helm_iron", "min_def": 2, "max_def": 5, "price": 150,
		"family": "helm", "source": "shop", "line": "plain"},
	"warded_circlet": {"level": 6, "name": "Warded circlet", "slot": "helmet", "gear": "circlet_warded", "min_def": 0, "max_def": 1, "magic_resist": 12, "price": 220, "family": "circlet", "source": "shop", "line": "plain"},
	"tower_shield": {"level": 8, "name": "Tower shield", "slot": "shield", "gear": "tower_iron", "min_def": 2, "max_def": 4, "evasion": -3, "price": 240,
		"family": "great_shield", "source": "shop", "line": "plain"},
	"mage_robe": {"level": 4, "name": "Mage robe", "slot": "armor", "gear": "robe_plain", "min_def": 1, "max_def": 2, "spell_bonus": 10, "magic_resist": 6,
		"price": 200, "family": "robe", "source": "shop", "line": "plain"},
	"plate_armor": {"level": 12, "name": "Plate armor", "slot": "armor", "gear": "plate_fine", "min_def": 5, "max_def": 9, "evasion": -10, "price": 600,
		"family": "plate", "source": "shop", "line": "plain"},
	"blessed_mace": {"look": "axe", "name": "Blessed mace", "slot": "weapon", "gear": "mace_blessed", "min_hit": 3, "max_hit": 6, "bane": "undead",
		"level": 3, "price": 190, "family": "mace", "source": "shop", "line": "plain"},
	"twin_blades": {"look": "dagger", "name": "Twin blades", "slot": "weapon", "gear": "blades_twin", "min_hit": 4, "max_hit": 6, "melee": 6, "stab": true,
		"level": 5, "price": 230, "family": "dagger", "source": "shop", "line": "plain"},
	"leather_wraps": {"look": "knuckles", "knuckles": true, "name": "Leather wraps", "slot": "weapon", "gear": "fists_wraps", "min_hit": 1, "max_hit": 2,
		"price": 25, "family": "knuckles", "source": "kit", "line": "plain"},
	"iron_knuckles": {"look": "knuckles", "knuckles": true, "name": "Iron knuckles", "slot": "weapon", "gear": "fists_iron", "min_hit": 3, "max_hit": 5,
		"level": 4, "price": 120, "family": "knuckles", "source": "shop", "line": "plain"},
	"spiked_knuckles": {"look": "knuckles", "knuckles": true, "name": "Spiked knuckles", "slot": "weapon", "gear": "fists_spiked", "min_hit": 3, "max_hit": 5,
		"melee": 4, "level": 8, "price": 280, "family": "knuckles", "source": "shop", "line": "plain"},
	# Higher tiers (Phase W step 5): small steps above level 12 and below the
	# armies' gear, sold in the better towns (docs/WORLD.md Phase W).
	"knight_sword": {"level": 22, "name": "Knight's sword", "slot": "weapon", "gear": "sword_knight", "min_hit": 6, "max_hit": 11, "melee": 9, "price": 1100, "family": "sword", "source": "shop", "line": "plain"},
	"runed_sword": {"level": 35, "name": "Runed sword", "slot": "weapon", "gear": "sword_runed", "min_hit": 7, "max_hit": 11, "melee": 10, "price": 2600, "family": "sword", "source": "shop", "line": "plain"},
	"battle_axe": {"level": 22, "look": "axe", "name": "Battle axe", "slot": "weapon", "gear": "axe_battle", "min_hit": 6, "max_hit": 10, "price": 1000, "family": "axe", "source": "shop", "line": "plain"},
	"great_axe": {"level": 35, "look": "axe", "name": "Great axe", "slot": "weapon", "gear": "axe_great", "min_hit": 6, "max_hit": 11, "price": 2400, "family": "axe", "source": "shop", "line": "plain"},
	"assassin_blades": {"look": "dagger", "name": "Assassin's blades", "slot": "weapon", "gear": "blades_assassin", "min_hit": 5, "max_hit": 7, "melee": 8, "stab": true, "level": 22, "price": 1000, "family": "dagger", "source": "shop", "line": "plain"},
	"shadow_blades": {"look": "dagger", "name": "Shadow blades", "slot": "weapon", "gear": "blades_shadow", "min_hit": 5, "max_hit": 8, "melee": 9, "stab": true, "level": 35, "price": 2400, "family": "dagger", "source": "shop", "line": "plain"},
	"studded_cestus": {"look": "knuckles", "knuckles": true, "name": "Studded cestus", "slot": "weapon", "gear": "fists_studded", "min_hit": 4, "max_hit": 7, "melee": 7, "level": 22, "price": 1000, "family": "knuckles", "source": "shop", "line": "plain"},
	"dragonbone_cestus": {"look": "knuckles", "knuckles": true, "name": "Dragonbone cestus", "slot": "weapon", "gear": "fists_dragonbone", "min_hit": 5, "max_hit": 7, "melee": 8, "level": 35, "price": 2400, "family": "knuckles", "source": "shop", "line": "plain"},
	"composite_bow": {"level": 22, "look": "bow", "name": "Composite bow", "slot": "weapon", "gear": "bow_composite", "min_hit": 5, "max_hit": 8, "ranged": true, "range": 8, "ammo": "arrow", "price": 1000, "family": "bow", "source": "shop", "line": "plain"},
	"war_bow": {"level": 35, "look": "bow", "name": "War bow", "slot": "weapon", "gear": "bow_war", "min_hit": 5, "max_hit": 9, "ranged": true, "range": 9, "ammo": "arrow", "price": 2400, "family": "bow", "source": "shop", "line": "plain"},
	"holy_mace": {"look": "axe", "name": "Holy mace", "slot": "weapon", "gear": "mace_holy", "min_hit": 4, "max_hit": 7, "melee": 4, "bane": "undead", "level": 22, "price": 900, "family": "mace", "source": "shop", "line": "plain"},
	"sanctified_mace": {"look": "axe", "name": "Sanctified mace", "slot": "weapon", "gear": "mace_sanctified", "min_hit": 5, "max_hit": 8, "melee": 5, "bane": "undead", "level": 35, "price": 2200, "family": "mace", "source": "shop", "line": "plain"},
	"ash_staff": {"level": 22, "look": "staff", "name": "Ash staff", "slot": "weapon", "gear": "staff_ash", "min_hit": 1, "max_hit": 3, "spell_bonus": 22, "price": 1000, "family": "staff", "source": "shop", "line": "plain"},
	"runed_staff": {"level": 35, "look": "staff", "name": "Runed staff", "slot": "weapon", "gear": "staff_runed", "min_hit": 2, "max_hit": 3, "spell_bonus": 28, "price": 2400, "family": "staff", "source": "shop", "line": "plain"},
	"full_plate": {"level": 25, "name": "Full plate", "slot": "armor", "gear": "plate_full", "min_def": 6, "max_def": 10, "evasion": -10, "price": 1600, "family": "plate", "source": "shop", "line": "plain"},
	"runed_plate": {"level": 38, "name": "Runed plate", "slot": "armor", "gear": "plate_runed", "min_def": 6, "max_def": 11, "evasion": -10, "price": 3200, "family": "plate", "source": "shop", "line": "plain"},
	"scale_mail": {"level": 22, "name": "Scale mail", "slot": "armor", "gear": "mail_scale", "min_def": 4, "max_def": 7, "evasion": -5, "price": 1000, "family": "mail", "source": "shop", "line": "plain"},
	"studded_leather": {"level": 20, "name": "Studded leather", "slot": "armor", "gear": "leather_studded", "min_def": 2, "max_def": 4, "price": 700, "family": "leather", "source": "shop", "line": "plain"},
	"shadow_leather": {"level": 35, "name": "Shadow leather", "slot": "armor", "gear": "leather_shadow", "min_def": 3, "max_def": 5, "evasion": 3, "price": 2200, "family": "leather", "source": "shop", "line": "plain"},
	"silk_robe": {"level": 22, "name": "Silk robe", "slot": "armor", "gear": "robe_silk", "min_def": 1, "max_def": 3, "spell_bonus": 15, "magic_resist": 9, "price": 1000, "family": "robe", "source": "shop", "line": "plain"},
	"archmage_robe": {"level": 38, "name": "Archmage's robe", "slot": "armor", "gear": "robe_archmage", "min_def": 2, "max_def": 3, "spell_bonus": 20, "magic_resist": 12, "price": 2800, "family": "robe", "source": "shop", "line": "plain"},
	"great_helm": {"level": 25, "name": "Great helm", "slot": "helmet", "gear": "helm_great", "min_def": 3, "max_def": 6, "price": 1100, "family": "helm", "source": "shop", "line": "plain"},
	"runed_circlet": {"level": 30, "name": "Runed circlet", "slot": "helmet", "gear": "circlet_runed", "min_def": 1, "max_def": 2, "magic_resist": 18, "price": 1600, "family": "circlet", "source": "shop", "line": "plain"},
	"kite_shield": {"level": 22, "name": "Kite shield", "slot": "shield", "gear": "kite_cross", "min_def": 2, "max_def": 5, "evasion": -2, "price": 1000, "family": "great_shield", "source": "shop", "line": "plain"},
	"steel_cestus": {"look": "knuckles", "knuckles": true, "name": "Steel cestus", "slot": "weapon", "gear": "fists_cestus", "min_hit": 4, "max_hit": 7,
		"melee": 6, "level": 12, "price": 480, "family": "knuckles", "source": "shop", "line": "plain"},
	"hide": {"name": "Hide", "price": 6, "source": "material"},
	"silk": {"name": "Spider silk", "price": 10, "source": "material"},
	# Found gear (docs/ITEMS.md I5): signatures, one per creature family,
	# and tier 6, from the bosses. Dropped only.
	"greypelt_jerkin": {"name": "Greypelt Jerkin", "slot": "armor", "gear": "leather_greypelt", "min_def": 2, "max_def": 4, "evasion": 3, "price": 70, "family": "leather", "source": "drop", "line": "signature"},
	"broodfang": {"name": "Broodfang", "slot": "weapon", "gear": "dagger_broodfang", "look": "dagger", "stab": true, "min_hit": 5, "max_hit": 7, "melee": 8, "evasion": 3, "level": 8, "price": 560, "family": "dagger", "source": "drop", "line": "signature"},
	"hermit_shell_helm": {"name": "Hermit's Shell Helm", "slot": "helmet", "gear": "helm_hermit_shell", "min_def": 3, "max_def": 6, "magic_resist": 6, "level": 10, "price": 700, "family": "helm", "source": "drop", "line": "signature"},
	"highwayman_sabre": {"name": "Highwayman's Sabre", "slot": "weapon", "gear": "sabre_highwayman", "min_hit": 6, "max_hit": 11, "melee": 9, "evasion": 3, "level": 10, "price": 700, "family": "sword", "source": "drop", "line": "signature"},
	"carapace_buckler": {"name": "Carapace Buckler", "slot": "shield", "gear": "buckler_carapace", "min_def": 2, "max_def": 4, "magic_resist": 5, "level": 12, "price": 840, "family": "shield", "source": "drop", "line": "signature"},
	"gnawbone_knuckles": {"name": "Gnawbone Knuckles", "slot": "weapon", "gear": "fists_gnawbone", "look": "knuckles", "knuckles": true, "min_hit": 4, "max_hit": 7, "melee": 7, "evasion": 3, "level": 12, "price": 840, "family": "knuckles", "source": "drop", "line": "signature"},
	"toadskin_cap": {"name": "Toadskin Cap", "slot": "helmet", "gear": "cap_toadskin", "min_def": 2, "max_def": 4, "magic_resist": 6, "level": 14, "price": 980, "family": "cap", "source": "drop", "line": "signature"},
	"gelshield": {"name": "Gelshield", "slot": "shield", "gear": "gelshield", "aura": {"shape": "bubble", "colour": "5fd8ff"}, "min_def": 2, "max_def": 3, "magic_resist": 8, "level": 20, "price": 1400, "family": "shield", "source": "drop", "line": "signature"},
	"wisplight_staff": {"name": "Wisplight Staff", "slot": "weapon", "gear": "staff_wisplight", "aura": {"shape": "burst", "colour": "e0ff70"}, "look": "staff", "min_hit": 2, "max_hit": 3, "spell_bonus": 28, "magic_resist": 6, "level": 20, "price": 1400, "family": "staff", "source": "drop", "line": "signature"},
	"thornwood_bow": {"name": "Thornwood Bow", "slot": "weapon", "gear": "bow_thornwood", "aura": {"shape": "light", "colour": "6ee05a"}, "look": "bow", "ranged": true, "range": 9, "ammo": "arrow", "min_hit": 5, "max_hit": 9, "evasion": 3, "level": 20, "price": 1400, "family": "bow", "source": "drop", "line": "signature"},
	"trollbone_club": {"name": "Trollbone Club", "slot": "weapon", "gear": "club_trollbone", "aura": {"shape": "ring", "colour": "8fd3ff"}, "look": "axe", "min_hit": 5, "max_hit": 8, "melee": 5, "magic_resist": 6, "level": 22, "price": 1540, "family": "mace", "source": "drop", "line": "signature"},
	"gravewarden_bulwark": {"name": "Gravewarden's Bulwark", "slot": "shield", "gear": "bulwark_gravewarden", "aura": {"shape": "bubble", "colour": "a6f5b8"}, "min_def": 3, "max_def": 5, "evasion": -2, "magic_resist": 6, "level": 24, "price": 1680, "family": "great_shield", "source": "drop", "line": "signature"},
	"stalker_claws": {"name": "Stalker's Claws", "slot": "weapon", "gear": "fists_stalker", "aura": {"shape": "sparks", "colour": "ffe7b0"}, "look": "knuckles", "knuckles": true, "min_hit": 5, "max_hit": 7, "melee": 8, "evasion": 4, "level": 25, "price": 1750, "family": "knuckles", "source": "drop", "line": "signature"},
	"basilisk_eye_circlet": {"name": "Basilisk Eye Circlet", "slot": "helmet", "gear": "circlet_basilisk", "min_def": 1, "max_def": 2, "magic_resist": 18, "evasion": 3, "level": 28, "price": 1960, "family": "circlet", "source": "drop", "line": "signature"},
	"salamander_helm": {"name": "Salamander Helm", "slot": "helmet", "gear": "helm_salamander", "min_def": 4, "max_def": 7, "magic_resist": 8, "level": 30, "price": 2100, "family": "helm", "source": "drop", "line": "signature"},
	"golemheart_plate": {"name": "Golemheart Plate", "slot": "armor", "gear": "plate_golemheart", "min_def": 6, "max_def": 11, "evasion": -10, "magic_resist": 6, "level": 32, "price": 2240, "family": "plate", "source": "drop", "line": "signature"},
	"giantsplitter": {"name": "Giantsplitter", "slot": "weapon", "gear": "axe_giantsplitter", "aura": {"shape": "ring", "colour": "e6a25a"}, "look": "axe", "min_hit": 6, "max_hit": 11, "bane": "giant", "level": 34, "price": 2380, "family": "axe", "source": "drop", "line": "signature"},
	"wailing_shroud": {"name": "Shroud of the Wailing", "slot": "armor", "gear": "robe_wailing", "min_def": 2, "max_def": 4, "spell_bonus": 24, "magic_resist": 15, "evasion": 3, "level": 36, "price": 2520, "family": "robe", "source": "drop", "line": "signature"},
	"infernal_brand": {"name": "Infernal Brand", "slot": "weapon", "gear": "staff_infernal", "aura": {"shape": "embers", "colour": "c84bff"}, "look": "staff", "min_hit": 2, "max_hit": 4, "spell_bonus": 34, "magic_resist": 6, "level": 40, "price": 2800, "family": "staff", "source": "drop", "line": "signature"},
	"drakescale_mail": {"name": "Drakescale Mail", "slot": "armor", "gear": "mail_drakescale", "min_def": 5, "max_def": 9, "evasion": -4, "magic_resist": 8, "level": 40, "price": 2800, "family": "mail", "source": "drop", "line": "signature"},
	"corsair_cutlass": {"name": "Corsair's Cutlass", "slot": "weapon", "gear": "cutlass_corsair", "aura": {"shape": "sparks", "colour": "46f0d2"}, "min_hit": 8, "max_hit": 12, "melee": 10, "evasion": 3, "level": 40, "price": 2800, "family": "sword", "source": "drop", "line": "signature"},
	"sirenscale_leathers": {"name": "Sirenscale Leathers", "slot": "armor", "gear": "leather_sirenscale", "min_def": 4, "max_def": 6, "evasion": 3, "magic_resist": 6, "level": 40, "price": 2800, "family": "leather", "source": "drop", "line": "signature"},
	"sand_king_crown": {"name": "Crown of the Sand King", "slot": "helmet", "gear": "crown_sand_king", "min_def": 1, "max_def": 3, "magic_resist": 22, "evasion": 4, "level": 45, "price": 4000, "family": "circlet", "source": "drop", "line": "boss"},
	"sceptre_of_dunes": {"name": "Sceptre of Dunes", "slot": "weapon", "gear": "staff_dunes", "aura": {"shape": "burst", "colour": "ffcc4d"}, "look": "staff", "min_hit": 2, "max_hit": 4, "spell_bonus": 38, "magic_resist": 8, "level": 45, "price": 4000, "family": "staff", "source": "drop", "line": "boss"},
	"obsidian_fang": {"name": "Obsidian Fang", "slot": "weapon", "gear": "dagger_obsidian", "aura": {"shape": "sparks", "colour": "ff4fd0"}, "look": "dagger", "stab": true, "min_hit": 6, "max_hit": 9, "melee": 10, "evasion": 4, "level": 45, "price": 4000, "family": "dagger", "source": "drop", "line": "boss"},
	"obsidian_aegis": {"name": "Obsidian Aegis", "slot": "shield", "gear": "aegis_obsidian", "aura": {"shape": "bubble", "colour": "a35cff"}, "min_def": 3, "max_def": 6, "evasion": -2, "magic_resist": 8, "level": 45, "price": 4000, "family": "great_shield", "source": "drop", "line": "boss"},
	"wyrmbone_bow": {"name": "Wyrmbone Bow", "slot": "weapon", "gear": "bow_wyrmbone", "aura": {"shape": "sparks", "colour": "b8e6ff"}, "look": "bow", "ranged": true, "range": 9, "ammo": "arrow", "min_hit": 5, "max_hit": 10, "evasion": 3, "level": 45, "price": 4000, "family": "bow", "source": "drop", "line": "boss"},
	"wyrmscale_hauberk": {"name": "Wyrmscale Hauberk", "slot": "armor", "gear": "mail_wyrmscale", "min_def": 6, "max_def": 10, "evasion": -4, "magic_resist": 10, "level": 45, "price": 4000, "family": "mail", "source": "drop", "line": "boss"},
	"ashen_dragonplate": {"name": "Ashen Dragonplate", "slot": "armor", "gear": "plate_ashen_dragon", "min_def": 7, "max_def": 12, "evasion": -8, "magic_resist": 10, "level": 45, "price": 4000, "family": "plate", "source": "drop", "line": "boss"},
	"cinderwing_axe": {"name": "Cinderwing Axe", "slot": "weapon", "gear": "axe_cinderwing", "aura": {"shape": "embers", "colour": "ff8f2e"}, "look": "axe", "min_hit": 7, "max_hit": 12, "bane": "drake", "level": 45, "price": 4000, "family": "axe", "source": "drop", "line": "boss"},
	"leviathan_hide": {"name": "Leviathan Hide", "slot": "armor", "gear": "leather_leviathan", "min_def": 4, "max_def": 7, "evasion": 4, "magic_resist": 8, "level": 45, "price": 4000, "family": "leather", "source": "drop", "line": "boss"},
	"abyssal_cowl": {"name": "Abyssal Cowl", "slot": "helmet", "gear": "cowl_abyssal", "min_def": 3, "max_def": 5, "magic_resist": 10, "level": 45, "price": 4000, "family": "cap", "source": "drop", "line": "boss"},
	"lightbringer_maul": {"name": "Lightbringer Maul", "slot": "weapon", "gear": "maul_lightbringer", "aura": {"shape": "ring", "colour": "fff0a0"}, "look": "axe", "min_hit": 6, "max_hit": 9, "melee": 6, "bane": "undead", "magic_resist": 6, "level": 45, "price": 4000, "family": "mace", "source": "drop", "line": "boss"},
	"marshal_greathelm": {"name": "Marshal's Greathelm", "slot": "helmet", "gear": "helm_marshal", "min_def": 4, "max_def": 8, "magic_resist": 6, "level": 45, "price": 4000, "family": "helm", "source": "drop", "line": "boss"},
	"pyre_vestments": {"name": "Pyre Vestments", "slot": "armor", "gear": "robe_pyre", "min_def": 3, "max_def": 4, "spell_bonus": 28, "magic_resist": 18, "evasion": 3, "level": 45, "price": 4000, "family": "robe", "source": "drop", "line": "boss"},
	"cinderfists": {"name": "Cinderfists", "slot": "weapon", "gear": "fists_cinder", "aura": {"shape": "embers", "colour": "ff3324"}, "look": "knuckles", "knuckles": true, "min_hit": 5, "max_hit": 9, "melee": 8, "evasion": 3, "level": 45, "price": 4000, "family": "knuckles", "source": "drop", "line": "boss"},
	"captain_sabre": {"name": "Captain's Sabre", "slot": "weapon", "gear": "sabre_captain", "aura": {"shape": "light", "colour": "ffb84a"}, "min_hit": 8, "max_hit": 13, "melee": 10, "evasion": 3, "level": 45, "price": 4000, "family": "sword", "source": "drop", "line": "boss"},
	"corsair_buckler": {"name": "Corsair's Buckler", "slot": "shield", "gear": "buckler_corsair", "aura": {"shape": "light", "colour": "2f9bff"}, "min_def": 3, "max_def": 5, "evasion": 4, "level": 45, "price": 4000, "family": "shield", "source": "drop", "line": "boss"},
	# Rare materials (ITEMS 3.4): dropped only, for the finest recipes.
	"grave_salt": {"name": "Grave salt", "price": 150, "source": "drop"},
	"obsidian_shard": {"name": "Obsidian shard", "price": 150, "source": "drop"},
	"rime_heart": {"name": "Rime heart", "price": 150, "source": "drop"},
	"dragon_scale": {"name": "Dragon scale", "price": 150, "source": "drop"},
	"abyssal_pearl": {"name": "Abyssal pearl", "price": 150, "source": "drop"},
	"banner_thread": {"name": "War-banner thread", "price": 150, "source": "drop"},
	# The shop line filled (docs/ITEMS.md I4): a sold piece of every family
	# at every tier.
	"broadsword": {"name": "Broadsword", "slot": "weapon", "gear": "sword_broad", "min_hit": 7, "max_hit": 11, "melee": 10, "level": 30, "price": 1850, "family": "sword", "source": "shop", "line": "plain"},
	"bearded_axe": {"name": "Bearded axe", "slot": "weapon", "gear": "axe_bearded", "look": "axe", "min_hit": 6, "max_hit": 10, "level": 12, "price": 650, "family": "axe", "source": "shop", "line": "plain"},
	"broad_axe": {"name": "Broad axe", "slot": "weapon", "gear": "axe_broad", "look": "axe", "min_hit": 6, "max_hit": 11, "level": 30, "price": 1700, "family": "axe", "source": "shop", "line": "plain"},
	"flanged_mace": {"name": "Flanged mace", "slot": "weapon", "gear": "mace_flanged", "look": "axe", "min_hit": 4, "max_hit": 7, "bane": "undead", "level": 12, "price": 545, "family": "mace", "source": "shop", "line": "plain"},
	"wardens_mace": {"name": "Warden's mace", "slot": "weapon", "gear": "mace_warden", "look": "axe", "min_hit": 5, "max_hit": 8, "melee": 5, "bane": "undead", "level": 30, "price": 1550, "family": "mace", "source": "shop", "line": "plain"},
	"paired_dirks": {"name": "Paired dirks", "slot": "weapon", "gear": "dirks_paired", "look": "dagger", "stab": true, "min_hit": 5, "max_hit": 7, "melee": 7, "level": 12, "price": 615, "family": "dagger", "source": "shop", "line": "plain"},
	"stilettos": {"name": "Stilettos", "slot": "weapon", "gear": "stilettos", "look": "dagger", "stab": true, "min_hit": 5, "max_hit": 8, "melee": 9, "level": 30, "price": 1700, "family": "dagger", "source": "shop", "line": "plain"},
	"bronze_cestus": {"name": "Bronze cestus", "slot": "weapon", "gear": "fists_bronze", "look": "knuckles", "knuckles": true, "min_hit": 5, "max_hit": 7, "melee": 8, "level": 30, "price": 1700, "family": "knuckles", "source": "shop", "line": "plain"},
	"yew_staff": {"name": "Yew staff", "slot": "weapon", "gear": "staff_yew", "look": "staff", "min_hit": 1, "max_hit": 3, "spell_bonus": 19, "level": 12, "price": 570, "family": "staff", "source": "shop", "line": "plain"},
	"bound_staff": {"name": "Bound staff", "slot": "weapon", "gear": "staff_bound", "look": "staff", "min_hit": 2, "max_hit": 3, "spell_bonus": 25, "level": 30, "price": 1700, "family": "staff", "source": "shop", "line": "plain"},
	"hunting_bow": {"name": "Hunting bow", "slot": "weapon", "gear": "bow_hunting", "look": "bow", "ranged": true, "range": 8, "ammo": "arrow", "min_hit": 5, "max_hit": 8, "level": 12, "price": 640, "family": "bow", "source": "shop", "line": "plain"},
	"horn_bow": {"name": "Horn bow", "slot": "weapon", "gear": "bow_horn", "look": "bow", "ranged": true, "range": 9, "ammo": "arrow", "min_hit": 5, "max_hit": 9, "level": 30, "price": 1700, "family": "bow", "source": "shop", "line": "plain"},
	"banded_plate": {"name": "Banded plate", "slot": "armor", "gear": "plate_banded", "min_def": 6, "max_def": 11, "evasion": -10, "level": 30, "price": 2400, "family": "plate", "source": "shop", "line": "plain"},
	"ring_mail": {"name": "Ring mail", "slot": "armor", "gear": "mail_ring", "min_def": 4, "max_def": 7, "evasion": -5, "level": 12, "price": 630, "family": "mail", "source": "shop", "line": "plain"},
	"splint_mail": {"name": "Splint mail", "slot": "armor", "gear": "mail_splint", "min_def": 4, "max_def": 8, "evasion": -5, "level": 30, "price": 1370, "family": "mail", "source": "shop", "line": "plain"},
	"lamellar_mail": {"name": "Lamellar mail", "slot": "armor", "gear": "mail_lamellar", "min_def": 4, "max_def": 9, "evasion": -5, "level": 38, "price": 1740, "family": "mail", "source": "shop", "line": "plain"},
	"hardened_leather": {"name": "Hardened leather", "slot": "armor", "gear": "leather_hardened", "min_def": 2, "max_def": 4, "level": 12, "price": 395, "family": "leather", "source": "shop", "line": "plain"},
	"boiled_leather": {"name": "Boiled leather", "slot": "armor", "gear": "leather_boiled", "min_def": 3, "max_def": 5, "level": 30, "price": 1450, "family": "leather", "source": "shop", "line": "plain"},
	"wool_robe": {"name": "Wool robe", "slot": "armor", "gear": "robe_wool", "min_def": 1, "max_def": 3, "spell_bonus": 13, "magic_resist": 8, "level": 12, "price": 600, "family": "robe", "source": "shop", "line": "plain"},
	"scholars_robe": {"name": "Scholar's robe", "slot": "armor", "gear": "robe_scholar", "min_def": 2, "max_def": 3, "spell_bonus": 18, "magic_resist": 11, "level": 30, "price": 1900, "family": "robe", "source": "shop", "line": "plain"},
	"nasal_helm": {"name": "Nasal helm", "slot": "helmet", "gear": "helm_nasal", "min_def": 3, "max_def": 6, "level": 12, "price": 625, "family": "helm", "source": "shop", "line": "plain"},
	"barred_helm": {"name": "Barred helm", "slot": "helmet", "gear": "helm_barred", "min_def": 3, "max_def": 7, "level": 30, "price": 1575, "family": "helm", "source": "shop", "line": "plain"},
	"visored_helm": {"name": "Visored helm", "slot": "helmet", "gear": "helm_visored", "min_def": 3, "max_def": 8, "level": 38, "price": 2050, "family": "helm", "source": "shop", "line": "plain"},
	"padded_cap": {"name": "Padded cap", "slot": "helmet", "gear": "cap_padded", "min_def": 1, "max_def": 4, "level": 12, "price": 300, "family": "cap", "source": "shop", "line": "plain"},
	"hide_cap": {"name": "Hide cap", "slot": "helmet", "gear": "cap_hide", "min_def": 2, "max_def": 4, "level": 22, "price": 800, "family": "cap", "source": "shop", "line": "plain"},
	"fur_hood": {"name": "Fur hood", "slot": "helmet", "gear": "hood_fur", "min_def": 2, "max_def": 5, "level": 30, "price": 1500, "family": "cap", "source": "shop", "line": "plain"},
	"rangers_hood": {"name": "Ranger's hood", "slot": "helmet", "gear": "hood_ranger", "min_def": 3, "max_def": 5, "level": 38, "price": 2000, "family": "cap", "source": "shop", "line": "plain"},
	"copper_circlet": {"name": "Copper circlet", "slot": "helmet", "gear": "circlet_copper", "min_def": 0, "max_def": 1, "magic_resist": 14, "level": 12, "price": 700, "family": "circlet", "source": "shop", "line": "plain"},
	"bronze_circlet": {"name": "Bronze circlet", "slot": "helmet", "gear": "circlet_bronze", "min_def": 1, "max_def": 2, "magic_resist": 16, "level": 22, "price": 1200, "family": "circlet", "source": "shop", "line": "plain"},
	"gilded_circlet": {"name": "Gilded circlet", "slot": "helmet", "gear": "circlet_gilded", "min_def": 1, "max_def": 2, "magic_resist": 20, "level": 38, "price": 2200, "family": "circlet", "source": "shop", "line": "plain"},
	"iron_buckler": {"name": "Iron buckler", "slot": "shield", "gear": "buckler_iron", "min_def": 1, "max_def": 3, "level": 12, "price": 300, "family": "shield", "source": "shop", "line": "plain"},
	"round_shield": {"name": "Round shield", "slot": "shield", "gear": "shield_round", "min_def": 2, "max_def": 3, "level": 22, "price": 800, "family": "shield", "source": "shop", "line": "plain"},
	"steel_buckler": {"name": "Steel buckler", "slot": "shield", "gear": "buckler_steel", "min_def": 2, "max_def": 4, "level": 30, "price": 1500, "family": "shield", "source": "shop", "line": "plain"},
	"runed_buckler": {"name": "Runed buckler", "slot": "shield", "gear": "buckler_runed", "min_def": 3, "max_def": 4, "level": 38, "price": 2000, "family": "shield", "source": "shop", "line": "plain"},
	"heater_shield": {"name": "Heater shield", "slot": "shield", "gear": "shield_heater", "min_def": 2, "max_def": 5, "evasion": -3, "level": 12, "price": 620, "family": "great_shield", "source": "shop", "line": "plain"},
	"pavise": {"name": "Pavise", "slot": "shield", "gear": "pavise", "min_def": 2, "max_def": 6, "evasion": -2, "level": 30, "price": 1380, "family": "great_shield", "source": "shop", "line": "plain"},
	"runed_tower_shield": {"name": "Runed tower shield", "slot": "shield", "gear": "tower_runed", "min_def": 2, "max_def": 7, "evasion": -2, "level": 38, "price": 1760, "family": "great_shield", "source": "shop", "line": "plain"},
	# The fine line (docs/ITEMS.md I4): crafted only, a piece of every family
	# at tiers 2 to 5, better made than the shop's.
	"blackened_sword": {"name": "Blackened sword", "slot": "weapon", "gear": "sword_blackened", "min_hit": 6, "max_hit": 10, "melee": 9, "level": 10, "price": 670, "family": "sword", "source": "craft", "line": "fine"},
	"brass_bound_sword": {"name": "Brass-bound sword", "slot": "weapon", "gear": "sword_brass", "min_hit": 6, "max_hit": 11, "melee": 10, "level": 22, "price": 1760, "family": "sword", "source": "craft", "line": "fine"},
	"silver_chased_sword": {"name": "Silver-chased sword", "slot": "weapon", "gear": "sword_silver", "min_hit": 7, "max_hit": 11, "melee": 11, "level": 30, "price": 2960, "family": "sword", "source": "craft", "line": "fine"},
	"masterwork_sword": {"name": "Masterwork sword", "slot": "weapon", "gear": "sword_masterwork", "aura": {"shape": "light", "colour": "7a5cff"}, "min_hit": 7, "max_hit": 11, "melee": 11, "level": 35, "price": 4160, "family": "sword", "source": "craft", "line": "fine"},
	"blackened_axe": {"name": "Blackened axe", "slot": "weapon", "gear": "axe_blackened", "look": "axe", "min_hit": 6, "max_hit": 10, "melee": 2, "level": 12, "price": 1040, "family": "axe", "source": "craft", "line": "fine"},
	"brass_bound_axe": {"name": "Brass-bound axe", "slot": "weapon", "gear": "axe_brass", "look": "axe", "min_hit": 6, "max_hit": 10, "melee": 2, "level": 22, "price": 1600, "family": "axe", "source": "craft", "line": "fine"},
	"silver_chased_axe": {"name": "Silver-chased axe", "slot": "weapon", "gear": "axe_silver", "look": "axe", "min_hit": 6, "max_hit": 11, "melee": 2, "level": 30, "price": 2720, "family": "axe", "source": "craft", "line": "fine"},
	"masterwork_axe": {"name": "Masterwork axe", "slot": "weapon", "gear": "axe_masterwork", "aura": {"shape": "ring", "colour": "7a5cff"}, "look": "axe", "min_hit": 6, "max_hit": 11, "melee": 2, "level": 35, "price": 3840, "family": "axe", "source": "craft", "line": "fine"},
	"blackened_mace": {"name": "Blackened mace", "slot": "weapon", "gear": "mace_blackened", "look": "axe", "min_hit": 4, "max_hit": 7, "melee": 1, "bane": "undead", "level": 12, "price": 870, "family": "mace", "source": "craft", "line": "fine"},
	"brass_bound_mace": {"name": "Brass-bound mace", "slot": "weapon", "gear": "mace_brass", "look": "axe", "min_hit": 4, "max_hit": 7, "melee": 5, "bane": "undead", "level": 22, "price": 1440, "family": "mace", "source": "craft", "line": "fine"},
	"silver_chased_mace": {"name": "Silver-chased mace", "slot": "weapon", "gear": "mace_silver", "look": "axe", "min_hit": 5, "max_hit": 8, "melee": 6, "bane": "undead", "level": 30, "price": 2480, "family": "mace", "source": "craft", "line": "fine"},
	"masterwork_mace": {"name": "Masterwork mace", "slot": "weapon", "gear": "mace_masterwork", "aura": {"shape": "light", "colour": "e8fcff"}, "look": "axe", "min_hit": 5, "max_hit": 8, "melee": 6, "bane": "undead", "level": 35, "price": 3520, "family": "mace", "source": "craft", "line": "fine"},
	"blackened_blades": {"name": "Blackened blades", "slot": "weapon", "gear": "blades_blackened", "look": "dagger", "stab": true, "min_hit": 5, "max_hit": 7, "melee": 8, "level": 12, "price": 980, "family": "dagger", "source": "craft", "line": "fine"},
	"brass_bound_blades": {"name": "Brass-bound blades", "slot": "weapon", "gear": "blades_brass", "look": "dagger", "stab": true, "min_hit": 5, "max_hit": 7, "melee": 9, "level": 22, "price": 1600, "family": "dagger", "source": "craft", "line": "fine"},
	"silver_chased_blades": {"name": "Silver-chased blades", "slot": "weapon", "gear": "blades_silver", "look": "dagger", "stab": true, "min_hit": 5, "max_hit": 8, "melee": 10, "level": 30, "price": 2720, "family": "dagger", "source": "craft", "line": "fine"},
	"masterwork_blades": {"name": "Masterwork blades", "slot": "weapon", "gear": "blades_masterwork", "aura": {"shape": "sparks", "colour": "7a5cff"}, "look": "dagger", "stab": true, "min_hit": 5, "max_hit": 8, "melee": 10, "level": 35, "price": 3840, "family": "dagger", "source": "craft", "line": "fine"},
	"blackened_knuckles": {"name": "Blackened knuckles", "slot": "weapon", "gear": "fists_blackened", "look": "knuckles", "knuckles": true, "min_hit": 4, "max_hit": 7, "melee": 7, "level": 12, "price": 770, "family": "knuckles", "source": "craft", "line": "fine"},
	"brass_bound_knuckles": {"name": "Brass-bound knuckles", "slot": "weapon", "gear": "fists_brass", "look": "knuckles", "knuckles": true, "min_hit": 4, "max_hit": 7, "melee": 8, "level": 22, "price": 1600, "family": "knuckles", "source": "craft", "line": "fine"},
	"silver_chased_knuckles": {"name": "Silver-chased knuckles", "slot": "weapon", "gear": "fists_silver", "look": "knuckles", "knuckles": true, "min_hit": 5, "max_hit": 7, "melee": 9, "level": 30, "price": 2720, "family": "knuckles", "source": "craft", "line": "fine"},
	"masterwork_knuckles": {"name": "Masterwork knuckles", "slot": "weapon", "gear": "fists_masterwork", "aura": {"shape": "sparks", "colour": "e8fcff"}, "look": "knuckles", "knuckles": true, "min_hit": 5, "max_hit": 7, "melee": 9, "level": 35, "price": 3840, "family": "knuckles", "source": "craft", "line": "fine"},
	"blackwood_staff": {"name": "Blackwood staff", "slot": "weapon", "gear": "staff_blackened", "look": "staff", "min_hit": 1, "max_hit": 3, "spell_bonus": 20, "level": 12, "price": 910, "family": "staff", "source": "craft", "line": "fine"},
	"brass_bound_staff": {"name": "Brass-bound staff", "slot": "weapon", "gear": "staff_brass", "look": "staff", "min_hit": 1, "max_hit": 3, "spell_bonus": 23, "level": 22, "price": 1600, "family": "staff", "source": "craft", "line": "fine"},
	"silver_inlaid_staff": {"name": "Silver-inlaid staff", "slot": "weapon", "gear": "staff_silver", "look": "staff", "min_hit": 2, "max_hit": 3, "spell_bonus": 26, "level": 30, "price": 2720, "family": "staff", "source": "craft", "line": "fine"},
	"masterwork_staff": {"name": "Masterwork staff", "slot": "weapon", "gear": "staff_masterwork", "aura": {"shape": "burst", "colour": "c8ffe8"}, "look": "staff", "min_hit": 2, "max_hit": 3, "spell_bonus": 29, "level": 35, "price": 3840, "family": "staff", "source": "craft", "line": "fine"},
	"blackwood_bow": {"name": "Blackwood bow", "slot": "weapon", "gear": "bow_blackened", "look": "bow", "ranged": true, "range": 9, "ammo": "arrow", "min_hit": 5, "max_hit": 8, "level": 12, "price": 1020, "family": "bow", "source": "craft", "line": "fine"},
	"brass_bound_bow": {"name": "Brass-bound bow", "slot": "weapon", "gear": "bow_brass", "look": "bow", "ranged": true, "range": 9, "ammo": "arrow", "min_hit": 5, "max_hit": 8, "level": 22, "price": 1600, "family": "bow", "source": "craft", "line": "fine"},
	"silver_inlaid_bow": {"name": "Silver-inlaid bow", "slot": "weapon", "gear": "bow_silver", "look": "bow", "ranged": true, "range": 10, "ammo": "arrow", "min_hit": 5, "max_hit": 9, "level": 30, "price": 2720, "family": "bow", "source": "craft", "line": "fine"},
	"masterwork_bow": {"name": "Masterwork bow", "slot": "weapon", "gear": "bow_masterwork", "aura": {"shape": "light", "colour": "ff9ce6"}, "look": "bow", "ranged": true, "range": 10, "ammo": "arrow", "min_hit": 5, "max_hit": 9, "level": 35, "price": 3840, "family": "bow", "source": "craft", "line": "fine"},
	"blackened_plate": {"name": "Blackened plate", "slot": "armor", "gear": "plate_blackened", "min_def": 5, "max_def": 9, "evasion": -9, "level": 12, "price": 960, "family": "plate", "source": "craft", "line": "fine"},
	"brass_bound_plate": {"name": "Brass-bound plate", "slot": "armor", "gear": "plate_brass", "min_def": 6, "max_def": 10, "evasion": -9, "level": 25, "price": 2560, "family": "plate", "source": "craft", "line": "fine"},
	"silver_chased_plate": {"name": "Silver-chased plate", "slot": "armor", "gear": "plate_silver", "min_def": 6, "max_def": 11, "evasion": -9, "level": 30, "price": 3840, "family": "plate", "source": "craft", "line": "fine"},
	"masterwork_plate": {"name": "Masterwork plate", "slot": "armor", "gear": "plate_masterwork", "min_def": 6, "max_def": 11, "evasion": -9, "level": 38, "price": 5120, "family": "plate", "source": "craft", "line": "fine"},
	"blackened_mail": {"name": "Blackened mail", "slot": "armor", "gear": "mail_blackened", "min_def": 4, "max_def": 7, "evasion": -4, "level": 12, "price": 1010, "family": "mail", "source": "craft", "line": "fine"},
	"brass_bound_mail": {"name": "Brass-bound mail", "slot": "armor", "gear": "mail_brass", "min_def": 4, "max_def": 7, "evasion": -4, "level": 22, "price": 1600, "family": "mail", "source": "craft", "line": "fine"},
	"silver_chased_mail": {"name": "Silver-chased mail", "slot": "armor", "gear": "mail_silver", "min_def": 4, "max_def": 8, "evasion": -4, "level": 30, "price": 2190, "family": "mail", "source": "craft", "line": "fine"},
	"masterwork_mail": {"name": "Masterwork mail", "slot": "armor", "gear": "mail_masterwork", "min_def": 4, "max_def": 9, "evasion": -4, "level": 38, "price": 2780, "family": "mail", "source": "craft", "line": "fine"},
	"dark_dyed_leathers": {"name": "Dark-dyed leathers", "slot": "armor", "gear": "leather_blackened", "min_def": 2, "max_def": 4, "evasion": 1, "level": 12, "price": 630, "family": "leather", "source": "craft", "line": "fine"},
	"brass_stitched_leathers": {"name": "Brass-stitched leathers", "slot": "armor", "gear": "leather_brass", "min_def": 2, "max_def": 4, "evasion": 1, "level": 20, "price": 1120, "family": "leather", "source": "craft", "line": "fine"},
	"silver_threaded_leathers": {"name": "Silver-threaded leathers", "slot": "armor", "gear": "leather_silver", "min_def": 3, "max_def": 5, "evasion": 1, "level": 30, "price": 2320, "family": "leather", "source": "craft", "line": "fine"},
	"masterwork_leathers": {"name": "Masterwork leathers", "slot": "armor", "gear": "leather_masterwork", "min_def": 3, "max_def": 5, "evasion": 4, "level": 35, "price": 3520, "family": "leather", "source": "craft", "line": "fine"},
	"dark_dyed_robe": {"name": "Dark-dyed robe", "slot": "armor", "gear": "robe_blackened", "min_def": 1, "max_def": 3, "spell_bonus": 14, "magic_resist": 8, "level": 12, "price": 960, "family": "robe", "source": "craft", "line": "fine"},
	"brass_stitched_robe": {"name": "Brass-stitched robe", "slot": "armor", "gear": "robe_brass", "min_def": 1, "max_def": 3, "spell_bonus": 16, "magic_resist": 10, "level": 22, "price": 1600, "family": "robe", "source": "craft", "line": "fine"},
	"silver_threaded_robe": {"name": "Silver-threaded robe", "slot": "armor", "gear": "robe_silver", "min_def": 2, "max_def": 3, "spell_bonus": 19, "magic_resist": 11, "level": 30, "price": 3040, "family": "robe", "source": "craft", "line": "fine"},
	"masterwork_robe": {"name": "Masterwork robe", "slot": "armor", "gear": "robe_masterwork", "min_def": 2, "max_def": 3, "spell_bonus": 21, "magic_resist": 12, "level": 38, "price": 4480, "family": "robe", "source": "craft", "line": "fine"},
	"blackened_helm": {"name": "Blackened helm", "slot": "helmet", "gear": "helm_blackened", "min_def": 3, "max_def": 6, "evasion": 1, "level": 12, "price": 1000, "family": "helm", "source": "craft", "line": "fine"},
	"brass_bound_helm": {"name": "Brass-bound helm", "slot": "helmet", "gear": "helm_brass", "min_def": 3, "max_def": 6, "evasion": 1, "level": 25, "price": 1760, "family": "helm", "source": "craft", "line": "fine"},
	"silver_chased_helm": {"name": "Silver-chased helm", "slot": "helmet", "gear": "helm_silver", "min_def": 3, "max_def": 7, "evasion": 1, "level": 30, "price": 2520, "family": "helm", "source": "craft", "line": "fine"},
	"masterwork_helm": {"name": "Masterwork helm", "slot": "helmet", "gear": "helm_masterwork", "min_def": 3, "max_def": 8, "evasion": 1, "level": 38, "price": 3280, "family": "helm", "source": "craft", "line": "fine"},
	"dark_dyed_hood": {"name": "Dark-dyed hood", "slot": "helmet", "gear": "hood_blackened", "min_def": 1, "max_def": 4, "evasion": 1, "level": 12, "price": 480, "family": "cap", "source": "craft", "line": "fine"},
	"brass_stitched_hood": {"name": "Brass-stitched hood", "slot": "helmet", "gear": "hood_brass", "min_def": 2, "max_def": 4, "evasion": 1, "level": 22, "price": 1280, "family": "cap", "source": "craft", "line": "fine"},
	"silver_threaded_hood": {"name": "Silver-threaded hood", "slot": "helmet", "gear": "hood_silver", "min_def": 2, "max_def": 5, "evasion": 1, "level": 30, "price": 2400, "family": "cap", "source": "craft", "line": "fine"},
	"masterwork_hood": {"name": "Masterwork hood", "slot": "helmet", "gear": "hood_masterwork", "min_def": 3, "max_def": 5, "evasion": 1, "level": 38, "price": 3200, "family": "cap", "source": "craft", "line": "fine"},
	"dark_dyed_circlet": {"name": "Dark-dyed circlet", "slot": "helmet", "gear": "circlet_blackened", "min_def": 0, "max_def": 1, "magic_resist": 15, "level": 12, "price": 1120, "family": "circlet", "source": "craft", "line": "fine"},
	"brass_stitched_circlet": {"name": "Brass-stitched circlet", "slot": "helmet", "gear": "circlet_brass", "min_def": 1, "max_def": 2, "magic_resist": 17, "level": 22, "price": 1920, "family": "circlet", "source": "craft", "line": "fine"},
	"silver_threaded_circlet": {"name": "Silver-threaded circlet", "slot": "helmet", "gear": "circlet_silver", "min_def": 1, "max_def": 2, "magic_resist": 19, "level": 30, "price": 2560, "family": "circlet", "source": "craft", "line": "fine"},
	"masterwork_circlet": {"name": "Masterwork circlet", "slot": "helmet", "gear": "circlet_masterwork", "min_def": 1, "max_def": 2, "magic_resist": 21, "level": 38, "price": 3520, "family": "circlet", "source": "craft", "line": "fine"},
	"blackened_buckler": {"name": "Blackened buckler", "slot": "shield", "gear": "buckler_blackened", "min_def": 1, "max_def": 3, "evasion": 1, "level": 12, "price": 480, "family": "shield", "source": "craft", "line": "fine"},
	"brass_bound_buckler": {"name": "Brass-bound buckler", "slot": "shield", "gear": "buckler_brass", "min_def": 2, "max_def": 3, "evasion": 1, "level": 22, "price": 1280, "family": "shield", "source": "craft", "line": "fine"},
	"silver_chased_buckler": {"name": "Silver-chased buckler", "slot": "shield", "gear": "buckler_silver", "min_def": 2, "max_def": 4, "evasion": 1, "level": 30, "price": 2400, "family": "shield", "source": "craft", "line": "fine"},
	"masterwork_buckler": {"name": "Masterwork buckler", "slot": "shield", "gear": "buckler_masterwork", "aura": {"shape": "light", "colour": "ff4a4a"}, "min_def": 3, "max_def": 4, "evasion": 1, "level": 38, "price": 3200, "family": "shield", "source": "craft", "line": "fine"},
	"blackened_tower_shield": {"name": "Blackened tower shield", "slot": "shield", "gear": "tower_blackened", "min_def": 2, "max_def": 5, "evasion": -2, "level": 12, "price": 990, "family": "great_shield", "source": "craft", "line": "fine"},
	"brass_bound_tower_shield": {"name": "Brass-bound tower shield", "slot": "shield", "gear": "tower_brass", "min_def": 2, "max_def": 5, "evasion": -1, "level": 22, "price": 1600, "family": "great_shield", "source": "craft", "line": "fine"},
	"silver_chased_tower_shield": {"name": "Silver-chased tower shield", "slot": "shield", "gear": "tower_silver", "min_def": 2, "max_def": 6, "evasion": -1, "level": 30, "price": 2210, "family": "great_shield", "source": "craft", "line": "fine"},
	"masterwork_tower_shield": {"name": "Masterwork tower shield", "slot": "shield", "gear": "tower_masterwork", "aura": {"shape": "bubble", "colour": "ff7a20"}, "min_def": 2, "max_def": 7, "evasion": -1, "level": 38, "price": 2820, "family": "great_shield", "source": "craft", "line": "fine"},
	# Jewellery (docs/ITEMS.md I6): rings and amulets raise attributes
	# ("attrs"); every class may wear them.
	"silver_band": {"name": "Silver band", "slot": "ring", "attrs": {"strength": 1}, "level": 10, "price": 400, "family": "ring", "source": "craft", "line": "fine"},
	"twisted_silver_ring": {"name": "Twisted silver ring", "slot": "ring", "attrs": {"agility": 1}, "level": 10, "price": 400, "family": "ring", "source": "craft", "line": "fine"},
	"gold_signet": {"name": "Gold signet", "slot": "ring", "attrs": {"charisma": 2}, "level": 25, "price": 1200, "family": "ring", "source": "craft", "line": "fine"},
	"silver_pendant": {"name": "Silver pendant", "slot": "amulet", "attrs": {"constitution": 1}, "level": 15, "price": 600, "family": "amulet", "source": "craft", "line": "fine"},
	"gold_locket": {"name": "Gold locket", "slot": "amulet", "attrs": {"intelligence": 1, "constitution": 1}, "level": 30, "price": 1600, "family": "amulet", "source": "craft", "line": "fine"},
	"tideglass_ring": {"name": "Tideglass ring", "slot": "ring", "attrs": {"agility": 2}, "magic_resist": 6, "level": 40, "price": 2800, "family": "ring", "source": "drop", "line": "signature"},
	"ember_seal": {"name": "Ember seal", "slot": "ring", "attrs": {"strength": 2, "constitution": 1}, "magic_resist": 5, "level": 42, "price": 3000, "family": "ring", "source": "drop", "line": "signature"},
	"troll_heart_amulet": {"name": "Troll-heart amulet", "slot": "amulet", "attrs": {"constitution": 2}, "level": 25, "price": 1800, "family": "amulet", "source": "drop", "line": "signature"},
	"wailing_lantern": {"name": "Wailing lantern", "slot": "amulet", "attrs": {"intelligence": 2}, "magic_resist": 8, "level": 40, "price": 2800, "family": "amulet", "source": "drop", "line": "signature"},
	"sun_kings_medallion": {"name": "Sun King's medallion", "slot": "amulet", "attrs": {"charisma": 2, "intelligence": 1}, "magic_resist": 6, "level": 45, "price": 4000, "family": "amulet", "source": "drop", "line": "boss"},
}

## What the smith can forge: materials consumed and Smithing skill required.
const RECIPES := {
	"arrow": {"needs": {"wood": 1}, "trade": "carpentry", "skill": 0, "makes": 15},
	# Alchemy (the alchemist): herbs into potions.
	"red_potion": {"needs": {"redleaf": 2}, "trade": "alchemy", "skill": 0, "makes": 2},
	"blue_potion": {"needs": {"bluebell": 2}, "trade": "alchemy", "skill": 5, "makes": 2},
	"greater_red_potion": {"needs": {"redleaf": 3, "sunroot": 1}, "trade": "alchemy", "skill": 30},
	"greater_blue_potion": {"needs": {"bluebell": 3, "sunroot": 1}, "trade": "alchemy", "skill": 35},
	# Cooking (the cook): fish and meat.
	"cooked_fish": {"needs": {"raw_fish": 1}, "trade": "cooking", "skill": 0},
	"roast_meat": {"needs": {"raw_meat": 1}, "trade": "cooking", "skill": 5},
	"hunters_stew": {"needs": {"raw_meat": 2, "raw_fish": 1, "redleaf": 1}, "trade": "cooking", "skill": 25},
	# Thrown weapons (the smith).
	"throwing_knife": {"needs": {"iron_ore": 1}, "trade": "smithing", "skill": 3, "makes": 10},
	"throwing_axe": {"needs": {"iron_ore": 2, "wood": 1}, "trade": "smithing", "skill": 12, "makes": 5},
	# The fine line (docs/ITEMS.md I4): the artisans' own pieces, crafted only.
	"blackened_sword": {"needs": {"iron_ore": 8, "wood": 1}, "trade": "smithing", "skill": 10},
	"brass_bound_sword": {"needs": {"bronze_ore": 6, "iron_ore": 4, "wood": 1}, "trade": "smithing", "skill": 30},
	"silver_chased_sword": {"needs": {"bronze_ore": 4, "silver_ore": 4, "wood": 1}, "trade": "smithing", "skill": 48},
	"masterwork_sword": {"needs": {"silver_ore": 6, "gold_ore": 2, "wood": 1, "obsidian_shard": 1}, "trade": "smithing", "skill": 65},
	"blackened_axe": {"needs": {"iron_ore": 8, "wood": 2}, "trade": "smithing", "skill": 10},
	"brass_bound_axe": {"needs": {"bronze_ore": 6, "iron_ore": 4, "wood": 2}, "trade": "smithing", "skill": 30},
	"silver_chased_axe": {"needs": {"bronze_ore": 4, "silver_ore": 4, "wood": 2}, "trade": "smithing", "skill": 48},
	"masterwork_axe": {"needs": {"silver_ore": 6, "gold_ore": 2, "wood": 2, "obsidian_shard": 1}, "trade": "smithing", "skill": 65},
	"blackened_mace": {"needs": {"iron_ore": 8, "wood": 1}, "trade": "smithing", "skill": 10},
	"brass_bound_mace": {"needs": {"bronze_ore": 6, "iron_ore": 4, "wood": 1}, "trade": "smithing", "skill": 30},
	"silver_chased_mace": {"needs": {"bronze_ore": 4, "silver_ore": 4, "wood": 1}, "trade": "smithing", "skill": 48},
	"masterwork_mace": {"needs": {"silver_ore": 6, "gold_ore": 2, "wood": 1, "rime_heart": 1}, "trade": "smithing", "skill": 65},
	"blackened_blades": {"needs": {"iron_ore": 4}, "trade": "smithing", "skill": 0},
	"brass_bound_blades": {"needs": {"bronze_ore": 3, "iron_ore": 2}, "trade": "smithing", "skill": 30},
	"silver_chased_blades": {"needs": {"bronze_ore": 2, "silver_ore": 2}, "trade": "smithing", "skill": 48},
	"masterwork_blades": {"needs": {"silver_ore": 3, "gold_ore": 1, "obsidian_shard": 1}, "trade": "smithing", "skill": 65},
	"blackened_knuckles": {"needs": {"iron_ore": 4, "hide": 1}, "trade": "smithing", "skill": 10},
	"brass_bound_knuckles": {"needs": {"bronze_ore": 3, "iron_ore": 2, "hide": 1}, "trade": "smithing", "skill": 30},
	"silver_chased_knuckles": {"needs": {"bronze_ore": 2, "silver_ore": 2, "hide": 1}, "trade": "smithing", "skill": 48},
	"masterwork_knuckles": {"needs": {"silver_ore": 3, "gold_ore": 1, "hide": 1, "rime_heart": 1}, "trade": "smithing", "skill": 65},
	"blackwood_staff": {"needs": {"wood": 8, "iron_ore": 2}, "trade": "carpentry", "skill": 0},
	"brass_bound_staff": {"needs": {"wood": 10, "bronze_ore": 3}, "trade": "carpentry", "skill": 30},
	"silver_inlaid_staff": {"needs": {"wood": 12, "bronze_ore": 2, "silver_ore": 2}, "trade": "carpentry", "skill": 48},
	"masterwork_staff": {"needs": {"wood": 14, "silver_ore": 3, "gold_ore": 1, "grave_salt": 1}, "trade": "carpentry", "skill": 65},
	"blackwood_bow": {"needs": {"wood": 8, "iron_ore": 2, "silk": 2}, "trade": "carpentry", "skill": 10},
	"brass_bound_bow": {"needs": {"wood": 10, "bronze_ore": 3, "silk": 4}, "trade": "carpentry", "skill": 30},
	"silver_inlaid_bow": {"needs": {"wood": 12, "bronze_ore": 2, "silver_ore": 2, "silk": 5}, "trade": "carpentry", "skill": 48},
	"masterwork_bow": {"needs": {"wood": 14, "silver_ore": 3, "gold_ore": 1, "silk": 6, "abyssal_pearl": 1}, "trade": "carpentry", "skill": 65},
	"blackened_plate": {"needs": {"iron_ore": 20, "hide": 2}, "trade": "smithing", "skill": 10},
	"brass_bound_plate": {"needs": {"bronze_ore": 15, "iron_ore": 10, "hide": 2}, "trade": "smithing", "skill": 30},
	"silver_chased_plate": {"needs": {"bronze_ore": 10, "silver_ore": 10, "hide": 2}, "trade": "smithing", "skill": 48},
	"masterwork_plate": {"needs": {"silver_ore": 15, "gold_ore": 5, "hide": 2, "dragon_scale": 1}, "trade": "smithing", "skill": 70},
	"blackened_mail": {"needs": {"iron_ore": 16, "hide": 1}, "trade": "smithing", "skill": 10},
	"brass_bound_mail": {"needs": {"bronze_ore": 12, "iron_ore": 8, "hide": 1}, "trade": "smithing", "skill": 30},
	"silver_chased_mail": {"needs": {"bronze_ore": 8, "silver_ore": 8, "hide": 1}, "trade": "smithing", "skill": 48},
	"masterwork_mail": {"needs": {"silver_ore": 12, "gold_ore": 4, "hide": 1, "dragon_scale": 1}, "trade": "smithing", "skill": 70},
	"dark_dyed_leathers": {"needs": {"hide": 9, "iron_ore": 3}, "trade": "tailoring", "skill": 10},
	"brass_stitched_leathers": {"needs": {"hide": 12, "bronze_ore": 3}, "trade": "tailoring", "skill": 30},
	"silver_threaded_leathers": {"needs": {"hide": 15, "silver_ore": 3}, "trade": "tailoring", "skill": 48},
	"masterwork_leathers": {"needs": {"hide": 18, "gold_ore": 3, "abyssal_pearl": 1}, "trade": "tailoring", "skill": 65},
	"dark_dyed_robe": {"needs": {"silk": 9, "iron_ore": 3}, "trade": "tailoring", "skill": 10},
	"brass_stitched_robe": {"needs": {"silk": 12, "bronze_ore": 3}, "trade": "tailoring", "skill": 30},
	"silver_threaded_robe": {"needs": {"silk": 15, "silver_ore": 3}, "trade": "tailoring", "skill": 48},
	"masterwork_robe": {"needs": {"silk": 18, "gold_ore": 3, "grave_salt": 1}, "trade": "tailoring", "skill": 65},
	"blackened_helm": {"needs": {"iron_ore": 8, "hide": 1}, "trade": "smithing", "skill": 10},
	"brass_bound_helm": {"needs": {"bronze_ore": 6, "iron_ore": 4, "hide": 1}, "trade": "smithing", "skill": 30},
	"silver_chased_helm": {"needs": {"bronze_ore": 4, "silver_ore": 4, "hide": 1}, "trade": "smithing", "skill": 48},
	"masterwork_helm": {"needs": {"silver_ore": 6, "gold_ore": 2, "hide": 1, "rime_heart": 1}, "trade": "smithing", "skill": 65},
	"dark_dyed_hood": {"needs": {"hide": 3, "iron_ore": 1}, "trade": "tailoring", "skill": 0},
	"brass_stitched_hood": {"needs": {"hide": 4, "bronze_ore": 1}, "trade": "tailoring", "skill": 30},
	"silver_threaded_hood": {"needs": {"hide": 5, "silver_ore": 1}, "trade": "tailoring", "skill": 48},
	"masterwork_hood": {"needs": {"hide": 6, "gold_ore": 1, "banner_thread": 1}, "trade": "tailoring", "skill": 65},
	"dark_dyed_circlet": {"needs": {"silk": 2, "iron_ore": 1}, "trade": "tailoring", "skill": 10},
	"brass_stitched_circlet": {"needs": {"silk": 3, "bronze_ore": 1}, "trade": "tailoring", "skill": 30},
	"silver_threaded_circlet": {"needs": {"silk": 4, "silver_ore": 1}, "trade": "tailoring", "skill": 48},
	"masterwork_circlet": {"needs": {"silk": 5, "gold_ore": 1, "grave_salt": 1}, "trade": "tailoring", "skill": 65},
	"blackened_buckler": {"needs": {"iron_ore": 8, "wood": 2}, "trade": "smithing", "skill": 10},
	"brass_bound_buckler": {"needs": {"bronze_ore": 6, "iron_ore": 4, "wood": 2}, "trade": "smithing", "skill": 30},
	"silver_chased_buckler": {"needs": {"bronze_ore": 4, "silver_ore": 4, "wood": 2}, "trade": "smithing", "skill": 48},
	"masterwork_buckler": {"needs": {"silver_ore": 6, "gold_ore": 2, "wood": 2, "banner_thread": 1}, "trade": "smithing", "skill": 65},
	"blackened_tower_shield": {"needs": {"iron_ore": 12, "wood": 3}, "trade": "smithing", "skill": 10},
	"brass_bound_tower_shield": {"needs": {"bronze_ore": 9, "iron_ore": 6, "wood": 3}, "trade": "smithing", "skill": 30},
	"silver_chased_tower_shield": {"needs": {"bronze_ore": 6, "silver_ore": 6, "wood": 3}, "trade": "smithing", "skill": 48},
	"masterwork_tower_shield": {"needs": {"silver_ore": 9, "gold_ore": 3, "wood": 3, "dragon_scale": 1}, "trade": "smithing", "skill": 70},
	# Jewellery (docs/ITEMS.md I6): the smith's, from silver and gold.
	"silver_band": {"needs": {"silver_ore": 2}, "trade": "smithing", "skill": 20},
	"twisted_silver_ring": {"needs": {"silver_ore": 2}, "trade": "smithing", "skill": 20},
	"gold_signet": {"needs": {"silver_ore": 2, "gold_ore": 2}, "trade": "smithing", "skill": 40},
	"silver_pendant": {"needs": {"silver_ore": 3}, "trade": "smithing", "skill": 25},
	"gold_locket": {"needs": {"silver_ore": 2, "gold_ore": 3}, "trade": "smithing", "skill": 50},
}

## kind "kill": slay `count` creatures of template `target`.
## kind "fetch": hand over `count` of item `target`.
## Quests. Kinds: "kill" (count creatures of "target"), "fetch" (bring
## "count" of item "target"), "visit" (talk to the person "target"; handed in
## there, not to the giver). "hint" is the short line on the quest card.
## The Isle's tutorial runs through them in order (docs/WORLD.md 2.1):
## Old Corrin at the camp, then the warden, the smith and the harbour master.
## Their experience is set so the Isle ends near its level 15 cap, as IAO's
## island steps do; most of a newcomer's levels come from here.
const QUESTS := {
	"shore": {
		"name": "Castaways", "kind": "kill", "target": "shore_crab", "count": 5,
		"hint": "Kill 5 shore crabs on the beach",
		"offer": "The sea spat you out with the rest of us. Prove you can hold a blade: the crabs on the shore have been at our stores. Five of them.",
		"remind": "Still crabs on the shore.",
		"done": "You'll live. Take this, and these.",
		"xp": 400, "gold": 15, "item": "red_potion",
	},
	"to_valemoor": {
		"name": "The road south", "kind": "visit", "target": "warden", "count": 1,
		"hint": "Walk south to Valemoor and find the warden",
		"offer": "There is a town to the south, Valemoor. Find its warden; he'll have work for you.",
		"remind": "Valemoor is south, past the dunes.",
		"done": "Corrin sent you? Good. I can use another blade.",
		"xp": 150, "gold": 10,
	},
	"wolves": {
		"name": "Thin the pack", "kind": "kill", "target": "wolf", "count": 5,
		"hint": "Kill 5 wolves in the fields round Valemoor",
		"offer": "Wolves are taking our sheep. Kill five of them and I will pay you.",
		"remind": "The wolves are still out there.",
		"done": "That will keep the flocks safe. Here is your pay.",
		"xp": 500, "gold": 40,
	},
	"pack": {
		"name": "Greymane", "kind": "kill", "target": "greymane", "count": 1,
		"hint": "Hunt down Greymane, the pack leader",
		"offer": "The wolves have a leader, a great grey brute we call Greymane. He grows mad when wounded. End him.",
		"remind": "Greymane still leads the pack.",
		"done": "Greymane! The shepherds will sing of this.",
		"xp": 700, "gold": 60,
	},
	"smithy": {
		"name": "Iron and fire", "kind": "visit", "target": "smith", "count": 1,
		"hint": "Talk to the smith in Valemoor",
		"offer": "You'll need better than that. Our smith will teach you to work ore and steel. Go and see the smith.",
		"remind": "The smith is in town, by the forge.",
		"done": "The warden sent you? Then let's make something of you.",
		"xp": 300, "gold": 0,
	},
	"bandits": {
		"name": "Road tax", "kind": "kill", "target": "bandit", "count": 4,
		"hint": "Kill 4 bandits in Greywood, east of Valemoor",
		"offer": "Bandits hold the roads further out. Deal with four of them.",
		"remind": "The roads are not safe yet.",
		"done": "Travellers will thank you. Take this shield.",
		"xp": 2500, "gold": 80, "item": "wooden_shield",
	},
	"brood": {
		"name": "The Broodmother", "kind": "kill", "target": "broodmother", "count": 1,
		"hint": "Kill the Broodmother at the bottom of Spider Hollow",
		"offer": "The spiders of Greywood breed from one mother, deep in Spider Hollow. Kill her and the Isle is safe.",
		"remind": "The Broodmother still lives below Greywood.",
		"done": "Then there is nothing more this Isle can teach you.",
		"xp": 5000, "gold": 200,
	},
	"set_sail": {
		"name": "Beyond the Isle", "kind": "visit", "target": "harbour_master", "count": 1,
		"hint": "Talk to the harbour master in Valemoor",
		"offer": "The Mainland is where your road goes now. The harbour master will find you a ship.",
		"remind": "The harbour master is at the quay in town.",
		"done": "Ready to sail, are you? Then answer me two things first.",
		"xp": 3000, "gold": 50,
	},
	# The training grounds' quests (one per step, the same in every city).
	"g_wolves": {
		"name": "Thin the pack", "kind": "kill", "target": "wolf", "count": 5,
		"hint": "Kill 5 wolves in the training grounds",
		"offer": "First things first: the wolves out in the fields. Kill five and come back.",
		"remind": "The wolves are still out there.",
		"done": "Good. Your blade knows what it is for now.",
		"xp": 500, "gold": 40,
	},
	"g_pack": {
		"name": "Greymane", "kind": "kill", "target": "greymane", "count": 1,
		"hint": "Hunt down Greymane, the pack leader, in the fields",
		"offer": "The pack has a leader, Greymane. He grows mad when wounded. End him.",
		"remind": "Greymane still leads the pack.",
		"done": "Greymane! Not many manage that so early.",
		"xp": 700, "gold": 60,
	},
	"g_bandits": {
		"name": "Road tax", "kind": "kill", "target": "bandit", "count": 4,
		"hint": "Kill 4 bandits in the wilds beyond the fields",
		"offer": "Bandits hold the wilds further out. Deal with four of them.",
		"remind": "The wilds are not safe yet.",
		"done": "That is a fighter's work. Take this shield.",
		"xp": 2500, "gold": 80, "item": "wooden_shield",
	},
	"g_brood": {
		"name": "The Broodmother", "kind": "kill", "target": "broodmother", "count": 1,
		"hint": "Kill the Broodmother at the bottom of the hollow in the wilds",
		"offer": "The spiders of the wilds breed from one mother, deep in the hollow. Kill her, and the grounds have nothing more to teach you.",
		"remind": "The Broodmother still lives below the wilds.",
		"done": "Then you are ready for the world. Go well.",
		"xp": 5000, "gold": 200,
	},
	# Southwatch's ranger (Southwood and its dungeons).
	"sw_weavers": {"name": "Webs in the wood", "kind": "kill", "target": "cave_weaver", "count": 8,
		"hint": "Kill 8 cave weavers in Southwood or the Rootdeep", "offer": "The weavers are spinning over every path south. Cut down eight of them.",
		"remind": "The webs are still there.", "done": "The paths are clear again. Take this.", "xp": 6000, "gold": 300},
	"sw_wraiths": {"name": "Restless dead", "kind": "kill", "target": "wraith", "count": 6,
		"hint": "Lay 6 wraiths to rest in the Rootdeep", "offer": "Wraiths walk the Rootdeep at night. Send six of them back.",
		"remind": "The dead still walk.", "done": "Quiet nights at last.", "xp": 7000, "gold": 350},
	"sw_rootwarden": {"name": "The Rootwarden", "kind": "kill", "target": "rootwarden", "count": 1,
		"hint": "Kill the Rootwarden at the bottom of the Rootdeep", "offer": "Something old grows at the bottom of the Rootdeep. It calls itself the Rootwarden. End it.",
		"remind": "The Rootwarden still grows.", "done": "The wood breathes easier. This was found near its roots.", "xp": 12000, "gold": 800, "item": "ash_staff"},
	"sw_foreman": {"name": "The Stone Foreman", "kind": "kill", "target": "stone_foreman", "count": 1,
		"hint": "Kill the Stone Foreman deep in the Highcrag Mines", "offer": "The Highcrag Mines were ours, until the Stone Foreman woke. Break it.",
		"remind": "The Foreman still works its mines.", "done": "The mines are open again. Take a share of the silver.", "xp": 14000, "gold": 900, "item": "great_helm"},
	# Blackreach's steward (the far south-east).
	"br_drakes": {"name": "Wings over the coast", "kind": "kill", "target": "drake", "count": 6,
		"hint": "Kill 6 drakes on the Obsidian Coast or in the Lava Fields", "offer": "Drakes take our fishing boats. Bring down six.",
		"remind": "The drakes still circle.", "done": "The boats go out again.", "xp": 16000, "gold": 1000},
	"br_infernals": {"name": "Fire made flesh", "kind": "kill", "target": "infernal", "count": 4,
		"hint": "Destroy 4 infernals on the Burning Shore or in the Obsidian Vault", "offer": "Infernals climb out of the Vault. Four of them, and we can breathe.",
		"remind": "The infernals still burn.", "done": "Good. The heat lifts a little.", "xp": 18000, "gold": 1200},
	"br_sand_king": {"name": "The Sand King", "kind": "kill", "target": "sand_king", "count": 1,
		"hint": "Kill the Sand King in the Sunken Tomb", "offer": "A king who will not stay dead rules the Sunken Tomb under the Dune Sea. Unmake him.",
		"remind": "The Sand King still rules.", "done": "A king no more. His circlet is yours.", "xp": 20000, "gold": 1500, "item": "runed_circlet"},
	"br_matriarch": {"name": "The Obsidian Matriarch", "kind": "kill", "target": "obsidian_matriarch", "count": 1,
		"hint": "Kill the Obsidian Matriarch at the bottom of the Obsidian Vault", "offer": "The drakes have a mother, in the Obsidian Vault. Only the strongest go down there.",
		"remind": "The Matriarch still lives.", "done": "Then you are a legend of the south. Take this blade.", "xp": 30000, "gold": 3000, "item": "runed_sword"},
	# The factions' quartermasters: points and reputation for the war
	# ("side": only for that faction; "repeat": taken again once done).
	"fq_concord_captain": {"name": "Break their line", "kind": "kill", "target": "ember_captain", "count": 1, "side": "concord",
		"hint": "Kill an Ember captain in the Marches", "offer": "An Ember captain holds the Marches. Kill him and the line breaks.",
		"remind": "The captain still stands.", "done": "Their line wavers. The Dawn remembers.", "xp": 8000, "gold": 400, "points": 120, "reputation": 60},
	"fq_concord_soldiers": {"name": "Hold the Marches", "kind": "kill", "target": "ember_soldier", "count": 5, "side": "concord", "repeat": true,
		"hint": "Kill 5 Ember soldiers", "offer": "Five Ember soldiers less in the Marches, and the road is ours for a day.",
		"remind": "The Marches are still theirs.", "done": "Well fought. Come back tomorrow, there will be more.", "xp": 3000, "gold": 200, "points": 60, "reputation": 25},
	"fq_host_captain": {"name": "Break their line", "kind": "kill", "target": "concord_captain", "count": 1, "side": "host",
		"hint": "Kill a Concord captain in the Marches", "offer": "A Concord captain holds the Marches. Kill him and the line breaks.",
		"remind": "The captain still stands.", "done": "Their line wavers. The Host remembers.", "xp": 8000, "gold": 400, "points": 120, "reputation": 60},
	"fq_host_soldiers": {"name": "Hold the Marches", "kind": "kill", "target": "concord_soldier", "count": 5, "side": "host", "repeat": true,
		"hint": "Kill 5 Concord soldiers", "offer": "Five Concord soldiers less in the Marches, and the road is ours for a day.",
		"remind": "The Marches are still theirs.", "done": "Well fought. Come back tomorrow, there will be more.", "xp": 3000, "gold": 200, "points": 60, "reputation": 25},
	"crypt": {
		"name": "What sleeps below", "kind": "kill", "target": "bone_knight", "count": 1,
		"hint": "Kill the Bone Knight in the Sunken Crypt",
		"offer": "Something stirs in the crypt outside Thornhold. Find the Bone Knight and end it.",
		"remind": "The Bone Knight still walks the crypt.",
		"done": "You have done what a company of soldiers could not.",
		"xp": 4000, "gold": 300,
	},
	"ore": {
		"name": "Feed the forge", "kind": "fetch", "target": "iron_ore", "count": 4,
		"hint": "Mine 4 iron ore and bring it to the smith",
		"offer": "Take this pickaxe. Bring me four lumps of iron ore and you may use my forge.",
		"remind": "I still need that ore. Look for the speckled rocks in the wilds.",
		"done": "Good ore. The forge is yours whenever you like.",
		"xp": 2500, "gold": 60, "gives": "pickaxe",
	},
}

## What each town's merchant sells (docs/WORLD.md 2.4), by area id. Towns
## not listed sell the Valemoor list, SHOP.
const SHOPS := {
	"thornhold": ["red_potion", "blue_potion", "arrow", "hatchet", "pickaxe", "steel_sword", "war_axe", "spiked_knuckles",
		"long_bow", "blessed_mace", "iron_helm", "chain_mail", "tower_shield", "plate_armor", "knight_sword", "battle_axe", "full_plate", "great_helm", "kite_shield", "runed_sword", "runed_plate", "sanctified_mace", "broadsword", "bearded_axe", "broad_axe", "flanged_mace", "wardens_mace", "bronze_cestus", "hunting_bow", "horn_bow", "banded_plate", "ring_mail", "splint_mail", "lamellar_mail", "nasal_helm", "barred_helm", "visored_helm", "heater_shield", "pavise", "runed_tower_shield"],
	"saltmere": ["red_potion", "blue_potion", "arrow", "fishing_rod", "dagger", "twin_blades", "short_bow", "long_bow",
		"leather_cap", "leather_armor", "chain_mail", "assassin_blades", "composite_bow", "studded_leather", "scale_mail", "steel_sword", "plate_armor", "shadow_blades", "war_bow", "shadow_leather", "broadsword", "paired_dirks", "stilettos", "hunting_bow", "horn_bow", "banded_plate", "ring_mail", "splint_mail", "lamellar_mail", "hardened_leather", "boiled_leather", "padded_cap", "hide_cap", "fur_hood", "rangers_hood"],
	"elderwood": ["red_potion", "blue_potion", "arrow", "hatchet", "short_bow", "long_bow", "oak_staff", "mage_robe",
		"warded_circlet", "steel_cestus", "leather_armor", "ash_staff", "silk_robe", "studded_cestus", "plate_armor", "runed_staff", "archmage_robe", "dragonbone_cestus", "bronze_cestus", "yew_staff", "bound_staff", "hunting_bow", "horn_bow", "banded_plate", "hardened_leather", "boiled_leather", "wool_robe", "scholars_robe", "copper_circlet", "bronze_circlet", "gilded_circlet"],
	"cinderfall": ["red_potion", "blue_potion", "arrow", "steel_sword", "war_axe", "steel_cestus", "long_bow",
		"iron_helm", "plate_armor", "tower_shield", "mage_robe", "warded_circlet", "knight_sword", "battle_axe", "full_plate", "great_helm", "kite_shield", "great_axe", "runed_plate", "archmage_robe", "broadsword", "bearded_axe", "broad_axe", "bronze_cestus", "hunting_bow", "horn_bow", "banded_plate", "wool_robe", "scholars_robe", "nasal_helm", "barred_helm", "visored_helm", "copper_circlet", "bronze_circlet", "gilded_circlet", "heater_shield", "pavise", "runed_tower_shield"],
	"black_isles": ["red_potion", "blue_potion", "arrow", "fishing_rod", "twin_blades", "dagger", "long_bow",
		"chain_mail", "warded_circlet", "steel_sword", "plate_armor", "assassin_blades", "composite_bow", "studded_leather", "shadow_blades", "war_bow", "shadow_leather", "runed_sword", "runed_plate", "broadsword", "paired_dirks", "stilettos", "hunting_bow", "horn_bow", "banded_plate", "ring_mail", "splint_mail", "lamellar_mail", "hardened_leather", "boiled_leather", "copper_circlet", "bronze_circlet", "gilded_circlet"],
	"frostmarch": ["red_potion", "blue_potion", "arrow", "hatchet", "pickaxe", "steel_sword", "war_axe", "steel_cestus",
		"long_bow", "iron_helm", "chain_mail", "plate_armor", "tower_shield", "warded_circlet", "knight_sword", "battle_axe", "studded_cestus", "composite_bow", "full_plate", "great_helm", "runed_circlet", "great_axe", "runed_plate", "war_bow", "broadsword", "bearded_axe", "broad_axe", "bronze_cestus", "hunting_bow", "horn_bow", "banded_plate", "ring_mail", "splint_mail", "lamellar_mail", "nasal_helm", "barred_helm", "visored_helm", "copper_circlet", "bronze_circlet", "gilded_circlet", "heater_shield", "pavise", "runed_tower_shield"],
	# The free towns kept for exploring sell the widest choice (PLAN 7.3a).
	"southwood": ["red_potion", "blue_potion", "arrow", "hatchet", "pickaxe", "fishing_rod", "iron_sword", "steel_sword", "war_axe", "dagger", "twin_blades", "spiked_knuckles", "steel_cestus", "short_bow", "long_bow", "blessed_mace", "oak_staff", "mage_robe", "warded_circlet", "wooden_shield", "tower_shield", "leather_cap", "iron_helm", "leather_armor", "chain_mail", "plate_armor", "knight_sword", "battle_axe", "assassin_blades", "studded_cestus", "composite_bow", "holy_mace", "ash_staff", "scale_mail", "studded_leather", "silk_robe", "kite_shield", "great_helm", "full_plate", "runed_sword", "great_axe", "shadow_blades", "dragonbone_cestus", "war_bow", "sanctified_mace", "runed_staff", "runed_plate", "shadow_leather", "archmage_robe", "runed_circlet", "broadsword", "bearded_axe", "broad_axe", "flanged_mace", "wardens_mace", "paired_dirks", "stilettos", "bronze_cestus", "yew_staff", "bound_staff", "hunting_bow", "horn_bow", "banded_plate", "ring_mail", "splint_mail", "lamellar_mail", "hardened_leather", "boiled_leather", "wool_robe", "scholars_robe", "nasal_helm", "barred_helm", "visored_helm", "padded_cap", "hide_cap", "fur_hood", "rangers_hood", "copper_circlet", "bronze_circlet", "gilded_circlet", "iron_buckler", "round_shield", "steel_buckler", "runed_buckler", "heater_shield", "pavise", "runed_tower_shield"],
	"obsidian_coast": ["red_potion", "blue_potion", "arrow", "hatchet", "pickaxe", "fishing_rod", "iron_sword", "steel_sword", "war_axe", "dagger", "twin_blades", "spiked_knuckles", "steel_cestus", "short_bow", "long_bow", "blessed_mace", "oak_staff", "mage_robe", "warded_circlet", "wooden_shield", "tower_shield", "leather_cap", "iron_helm", "leather_armor", "chain_mail", "plate_armor", "knight_sword", "battle_axe", "assassin_blades", "studded_cestus", "composite_bow", "holy_mace", "ash_staff", "scale_mail", "studded_leather", "silk_robe", "kite_shield", "great_helm", "full_plate", "runed_sword", "great_axe", "shadow_blades", "dragonbone_cestus", "war_bow", "sanctified_mace", "runed_staff", "runed_plate", "shadow_leather", "archmage_robe", "runed_circlet", "broadsword", "bearded_axe", "broad_axe", "flanged_mace", "wardens_mace", "paired_dirks", "stilettos", "bronze_cestus", "yew_staff", "bound_staff", "hunting_bow", "horn_bow", "banded_plate", "ring_mail", "splint_mail", "lamellar_mail", "hardened_leather", "boiled_leather", "wool_robe", "scholars_robe", "nasal_helm", "barred_helm", "visored_helm", "padded_cap", "hide_cap", "fur_hood", "rangers_hood", "copper_circlet", "bronze_circlet", "gilded_circlet", "iron_buckler", "round_shield", "steel_buckler", "runed_buckler", "heater_shield", "pavise", "runed_tower_shield"],
	"mirefen": ["red_potion", "blue_potion", "oak_staff", "mage_robe", "warded_circlet", "dagger", "spiked_knuckles", "steel_cestus", "plate_armor", "ash_staff", "silk_robe", "assassin_blades", "studded_leather", "runed_staff", "archmage_robe", "shadow_leather", "paired_dirks", "stilettos", "bronze_cestus", "yew_staff", "bound_staff", "banded_plate", "hardened_leather", "boiled_leather", "wool_robe", "scholars_robe", "copper_circlet", "bronze_circlet", "gilded_circlet"],
}
## What the merchant sells in Valemoor, and anywhere without a list.
const SHOP: Array[String] = [
	"red_potion", "blue_potion", "arrow", "hatchet", "pickaxe", "fishing_rod", "sickle", "throwing_knife", "dagger", "iron_knuckles", "short_bow",
	"iron_sword", "blessed_mace", "twin_blades", "oak_staff", "mage_robe", "warded_circlet",
	"wooden_shield", "leather_cap", "leather_armor", "chain_mail",
	"steel_sword", "plate_armor",
	"flanged_mace", "paired_dirks", "yew_staff", "hunting_bow", "ring_mail", "hardened_leather", "wool_robe", "padded_cap", "copper_circlet", "iron_buckler",
]

## Every spell has a "kind" (bolt, heal, cure, ward: docs/SPELLS.md S0), one
## piece of World.try_cast each; "who" may learn it ("common": every class
## with mana; a group, "half_fighters", "half_casters", "casters"; or a list
## of class ids: Combat.spell_classes); and a gate: "magic": N, the Magic
## skill, for mana spells, "level" for warrior spells. "mana_pct" costs that
## share of the caster's maximum mana instead of "mana"; "own_cooldown"
## keeps a cooldown of its own (Entity.spell_ready) instead of cast_at.
## A spell with "range" is an attack; one with "heal_min" heals; one with
## "cures" ends the effects it lists (docs/AI.md H2). "friendly": cast on a
## friend within "reach" or on oneself (H1). "learned": no class has it;
## it is learned from a scroll (Entity.learned). "through_hold": may be
## cast while held, if every effect stopping the cast is one it cures.
## A spell with "sta" is a warrior's technique (H3): paid in health
## ("hp_pct" of maximum) and stamina, no mana, its own cooldown
## (Entity.spell_ready), no Magic practice; "self_only" acts on the caster.
const SPELLS := {
	"spark": {"name": "Spark", "mana": 12, "min": 12, "max": 20, "range": 7, "cooldown": 20, "kind": "bolt", "who": "common", "magic": 0},
	# "friendly": may be cast on a friend (World.friend) within "reach" tiles
	# and in sight, else on the caster (docs/AI.md H1). Never call that key
	# "range": attack spells are told apart by having "range".
	"mend": {"name": "Mend", "mana": 15, "heal_min": 22, "heal_max": 34, "cooldown": 30, "friendly": true, "reach": 6, "learned": true, "kind": "heal", "who": "common", "magic": 0},
	"firebolt": {"name": "Firebolt", "mana": 22, "min": 22, "max": 36, "range": 7, "cooldown": 26, "learned": true, "kind": "bolt", "who": "common", "magic": 20},
	"greater_mend": {"name": "Greater Mend", "mana": 30, "heal_min": 50, "heal_max": 75, "cooldown": 40, "friendly": true, "reach": 6, "learned": true, "kind": "heal", "who": "common", "magic": 35},
	# Cures (docs/AI.md H2; owner approved names and numbers 2026-11-30).
	# Cure Poison and Release are learned from scrolls by any class with
	# mana; Purify is the cleric's alone. Gated by the Magic skill (SPELLS.md S0).
	# The common ladder (docs/SPELLS.md 4.1, S1; owner's yes 2026-12-02).
	"frost_shard": {"name": "Frost Shard", "mana": 30, "min": 32, "max": 52, "range": 7, "cooldown": 28,
		"effect": "slowed", "effect_chance": 0.5, "effect_ticks": 60, "learned": true, "kind": "bolt", "who": "common", "magic": 30},
	"arc_bolt": {"name": "Arc Bolt", "mana": 40, "min": 48, "max": 76, "range": 7, "cooldown": 30, "learned": true, "kind": "bolt", "who": "common", "magic": 40},
	"thunderclap": {"name": "Thunderclap", "mana": 55, "min": 72, "max": 112, "range": 7, "cooldown": 36, "learned": true, "kind": "bolt", "who": "common", "magic": 70},
	# "hold": puts "effect" on one target for "ticks" (apply_effect: creatures'
	# control and bosses' shorter holds apply; Bind follows the paralysis rule).
	"snare": {"name": "Snare", "mana": 40, "range": 6, "cooldown": 40, "effect": "rooted", "ticks": 80, "learned": true, "kind": "hold", "who": "common", "magic": 60},
	"bind": {"name": "Bind", "mana": 55, "range": 6, "cooldown": 60, "effect": "paralysed", "ticks": 60, "learned": true, "kind": "hold", "who": "common", "magic": 60},
	# The groups (docs/SPELLS.md 4.2-4.4, S2; owner's yes 2026-12-02).
	"ember_lash": {"name": "Ember Lash", "mana": 25, "min": 40, "max": 60, "range": 4, "cooldown": 24, "learned": true, "kind": "bolt", "who": "half_fighters", "magic": 60},
	# "ward": a helpful effect on a friend within "reach", else the caster.
	"second_skin": {"name": "Second Skin", "mana": 40, "cooldown": 40, "effect": "warded", "ticks": 600, "power": 4,
		"friendly": true, "reach": 6, "learned": true, "kind": "ward", "who": "half_fighters", "magic": 100},
	"envenom": {"name": "Envenom", "mana": 35, "range": 6, "cooldown": 30, "effect": "poisoned", "ticks": 160, "power": 8, "learned": true, "kind": "hold", "who": "half_casters", "magic": 50},
	"blind": {"name": "Blind", "mana": 60, "range": 6, "cooldown": 50, "effect": "blinded", "ticks": 120, "learned": true, "kind": "hold", "who": "half_casters", "magic": 65},
	# "area": a point in range and sight; every foe within "radius" of it.
	"hailfall": {"name": "Hailfall", "mana": 60, "min": 40, "max": 60, "range": 7, "radius": 2, "cooldown": 50,
		"effect": "slowed", "effect_chance": 1.0, "effect_ticks": 60, "learned": true, "kind": "area", "who": "half_casters", "magic": 75},
	"sunwrath": {"name": "Sunwrath", "mana": 70, "min": 90, "max": 140, "range": 7, "cooldown": 40, "learned": true, "kind": "bolt", "who": "half_casters", "magic": 90},
	"glacial_maw": {"name": "Glacial Maw", "mana": 90, "min": 110, "max": 165, "range": 7, "cooldown": 44,
		"effect": "rooted", "effect_chance": 1.0, "effect_ticks": 40, "learned": true, "kind": "bolt", "who": "casters", "magic": 90},
	# Revive, Veil, Homeward Gate (docs/SPELLS.md S3; owner's yes 2026-12-02).
	"revive": {"name": "Revive", "mana": 70, "reach": 6, "cooldown": 60, "share": 0.25, "learned": true, "kind": "revive", "who": "common", "magic": 75},
	"veil": {"name": "Veil", "mana": 60, "cooldown": 40, "effect": "veiled", "ticks": 400, "learned": true, "kind": "veil", "who": "common", "magic": 85},
	"homeward_gate": {"name": "Homeward Gate", "mana_pct": 80, "cooldown": 100, "wait": 100, "learned": true, "kind": "gate", "who": "casters", "magic": 100},
	# Signatures (docs/SPELLS.md 4.5, S5; owner's yes 2026-12-02): the mage's,
	# the cleric's (Purify below) and the paladin's of pile A.
	"immolate": {"name": "Immolate", "mana_pct": 35, "min": 120, "max": 180, "range": 7, "cooldown": 50,
		"effect": "burning", "effect_chance": 1.0, "effect_ticks": 120, "effect_power": 12, "learned": true, "kind": "bolt", "who": ["mage"], "magic": 100},
	"cataclysm": {"name": "Cataclysm", "mana": 150, "min": 180, "max": 260, "range": 7, "cooldown": 1200, "learned": true, "kind": "bolt", "who": ["mage"], "magic": 100, "own_cooldown": true},
	"restore": {"name": "Restore", "mana": 45, "heal_min": 90, "heal_max": 135, "cooldown": 30, "friendly": true, "reach": 6, "learned": true, "kind": "heal", "who": ["cleric"], "magic": 65},
	# "aura": a ward on every teammate within "reach" (the caster too; alone,
	# the caster only).
	"hallowed_ground": {"name": "Hallowed Ground", "mana": 90, "cooldown": 600, "reach": 5, "effect": "blessed", "ticks": 600, "power": 20,
		"learned": true, "kind": "aura", "who": ["cleric"], "magic": 100, "own_cooldown": true},
	# A ward may ready the next blow ("next_blow": Entity.next_blow): Blessed
	# Edge's that lands disarms its target for "blow_ticks".
	"blessed_edge": {"name": "Blessed Edge", "mana_pct": 25, "cooldown": 200, "next_blow": "disarm", "ticks": 200, "blow_ticks": 60,
		"learned": true, "kind": "ward", "who": ["paladin"], "magic": 0, "level": 10, "own_cooldown": true},
	"font_of_life": {"name": "Font of Life", "mana_pct": 25, "cooldown": 1200, "heal_pct": 33, "friendly": true, "reach": 6, "learned": true, "kind": "heal", "who": ["paladin"], "magic": 75, "own_cooldown": true},
	# "effects": several on the caster at once, each [effect, ticks, power].
	"oathguard": {"name": "Oathguard", "mana": 60, "cooldown": 600, "effects": [["warded", 400, 4], ["blessed", 400, 20]],
		"learned": true, "kind": "ward", "who": ["paladin"], "magic": 85, "own_cooldown": true},
	"cure_poison": {"name": "Cure Poison", "mana": 12, "cooldown": 20,
		"friendly": true, "reach": 6, "cures": ["poisoned"], "learned": true, "kind": "cure", "who": "common", "magic": 10},
	"purify": {"name": "Purify", "mana": 35, "cooldown": 40,
		"friendly": true, "reach": 6, "heal_min": 30, "heal_max": 45,
		"cures": ["bleeding", "burning", "poisoned", "slowed"], "learned": true, "kind": "cure", "who": ["cleric"], "magic": 25},
	"release": {"name": "Release", "mana": 20, "cooldown": 30,
		"friendly": true, "reach": 6, "cures": ["paralysed", "rooted", "slowed"],
		"through_hold": true, "learned": true, "kind": "cure", "who": "common", "magic": 45},
	# Warrior techniques (H3; decided by the owner): warrior, gladiator, hunter.
	"break_free": {"name": "Break Free", "level": 8, "hp_pct": 10, "sta": 25, "cooldown": 200,
		"cures": ["paralysed", "rooted", "slowed", "poisoned", "bleeding", "burning"],
		"through_hold": true, "self_only": true, "kind": "cure", "who": ["warrior", "gladiator", "hunter"], "own_cooldown": true},
	"frenzy": {"name": "Frenzy", "level": 12, "hp_pct": 4, "sta": 25, "cooldown": 600,
		"effect": "frenzy", "ticks": 200, "self_only": true, "kind": "ward", "who": ["warrior", "gladiator", "hunter"], "own_cooldown": true},
	# Beyond the two (docs/SPELLS.md 4.6, S4; owner's yes 2026-12-02). "heal_pct"
	# heals that share of maximum health; "next_blow" readies the next blow
	# or shot for "ticks" (Entity.next_blow); "creatures_only" holds never
	# touch a character.
	"second_wind": {"name": "Second Wind", "level": 16, "sta": 40, "cooldown": 1200, "heal_pct": 20, "self_only": true, "kind": "heal", "who": ["warrior", "gladiator", "hunter"], "own_cooldown": true},
	"pin": {"name": "Pin", "level": 20, "hp_pct": 5, "sta": 20, "cooldown": 300, "range": 5, "effect": "rooted", "ticks": 80, "creatures_only": true, "kind": "hold", "who": ["warrior", "gladiator", "hunter"], "own_cooldown": true},
	"war_cry": {"name": "War Cry", "level": 32, "hp_pct": 10, "sta": 30, "cooldown": 1200, "effect": "war_cry", "ticks": 200, "self_only": true, "kind": "ward", "who": ["warrior"], "own_cooldown": true},
	"eclipse_fist": {"name": "Eclipse Fist", "level": 32, "hp_pct": 10, "sta": 30, "cooldown": 600, "next_blow": "eclipse", "ticks": 200, "self_only": true, "kind": "blow", "who": ["gladiator"], "own_cooldown": true},
	"piercing_shot": {"name": "Piercing Shot", "level": 32, "hp_pct": 10, "sta": 30, "cooldown": 600, "next_blow": "pierce", "ticks": 200, "self_only": true, "kind": "blow", "who": ["hunter"], "own_cooldown": true},
}

## Bestiary marks (IAO's bronze, silver and gold): the kills of one kind of
## creature needed for each, and the gold paid once on reaching it, per
## level of the creature. Bosses and mini-bosses use BOSS_MARKS; a creature
## may set its own "marks" (docs/CREATURES.md 3.5).
const BESTIARY_TIERS := [[10, "Bronze", 5], [50, "Silver", 20], [250, "Gold", 60]]
const BOSS_MARKS := [1, 5, 20]
## One-time challenges against each kind of creature (IAO's, less "alone",
## which a single-player game always meets). Each pays its experience again.
const FEAT_FAST_TICKS := 300
const FEAT_SPREE_KILLS := 10
const FEAT_SPREE_TICKS := 12000
const FEATS := {"fast": "killed within fifteen seconds", "clean": "killed without being hurt", "spree": "ten killed in ten minutes"}
const STAB_MULTIPLIER := 1.6
## War Cry's damage while it lasts (SPELLS S4).
const WAR_CRY_DAMAGE := 1.2
const BANE_MULTIPLIER := 1.25

## Status effects. Each blocks some actions while it lasts.
##   "harmful": shortened by the target's control share and can be shrugged off.
##   "dot": deals its power in damage every second.
##   "slow": cooldowns after moving and attacking are this many times longer.
##   "haste": cooldowns after attacking are this many times as long (< 1).
##   "icon": the colour of its badge over the health bar.
const EFFECTS := {
	"paralysed": {"name": "Paralysed", "blocks": ["move", "attack", "cast", "shoot", "gather"], "harmful": true, "icon": "e6d24a"},
	"steadied": {"name": "Steadied", "blocks": []},
	# From the cook's stew: health back each second, stamina twice as fast.
	"well_fed": {"name": "Well fed", "blocks": [], "regen": 1, "icon": "e0b050"},
	"poisoned": {"name": "Poisoned", "blocks": [], "harmful": true, "dot": true, "icon": "6fcf4a"},
	"bleeding": {"name": "Bleeding", "blocks": [], "harmful": true, "dot": true, "icon": "d8423a"},
	"slowed": {"name": "Slowed", "blocks": [], "harmful": true, "slow": 1.5, "icon": "7ab8f0"},
	"stone": {"name": "Turned to stone", "blocks": ["move", "attack", "cast", "shoot", "gather"], "harmful": true, "icon": "a8a39a"},
	"dread": {"name": "Dread", "blocks": ["attack", "cast", "shoot"], "harmful": true, "icon": "9a5ad0"},
	# SPELLS S2: blinded halves hit chance and spell range (Combat.hit_chance,
	# Combat.spell_reach); warded adds its power to the armour a blow meets
	# (Combat.absorb).
	"blinded": {"name": "Blinded", "blocks": [], "harmful": true, "icon": "9a9aa8"},
	"warded": {"name": "Warded", "blocks": [], "icon": "c8b060"},
	# Veiled (SPELLS S3): hidden for its time, through walking and blows
	# taken; the caster's own attack or harmful spell ends it.
	"veiled": {"name": "Veiled", "blocks": [], "icon": "7a7aa8"},
	# War Cry (SPELLS S4): blows and shots a fifth harder (Combat._melee_damage).
	"war_cry": {"name": "War Cry", "blocks": [], "icon": "d06030"},
	# SPELLS S5: blessed adds its power to a character's magic resistance
	# (Combat.resist); disarmed cannot strike or shoot.
	"blessed": {"name": "Blessed", "blocks": [], "icon": "f0e0a0"},
	"disarmed": {"name": "Disarmed", "blocks": ["attack", "shoot"], "harmful": true, "icon": "a07050"},
	"rooted": {"name": "Rooted", "blocks": ["move"], "harmful": true, "icon": "8a6a3a"},
	"dazed": {"name": "Dazed", "blocks": ["move", "attack", "cast", "shoot", "gather"], "harmful": true, "icon": "f0f0f0"},
	"fury": {"name": "Fury", "blocks": [], "haste": 0.7},
	# A warrior's Frenzy (docs/AI.md H3): blows and shots a third faster.
	"frenzy": {"name": "Frenzy", "blocks": [], "haste": 0.67, "icon": "e04a3a"},
	"burning": {"name": "Burning", "blocks": [], "harmful": true, "dot": true, "icon": "f08a3a"},
}
## Creature roles (docs/CREATURES.md 3.1) and creature attack speeds, in ticks
## between blows (characters swing every 16, the gladiator every 12).
const CREATURE_ATTACK_FAST := 12
const CREATURE_ATTACK_NORMAL := 16
const CREATURE_ATTACK_SLOW := 21

## Creature spells and abilities. Owner's rule (2026-11-30): these are
## separate from the characters' SPELLS and never shared (docs/CREATURES.md
## 3.2). Kinds:
##   "bolt": a ranged attack from where the creature stands (as "casts" in NPCS).
##   "on_hit": a chance on each landed melee blow to put "effect" on the
##     target for "ticks", with "power" (damage per second for a dot).
##     "stacks": how many times its power can add up.
##   "fury": below half health, the creature goes into a fury (faster blows).
##   "charge": runs in a straight line at a target 2 to "range" tiles away,
##     knocks it back a tile and dazes it.
##   "pounce": leaps at a target 2 to "range" tiles away along a row or
##     column, landing next to it; its next blow cannot be blocked.
##   "rain": marks a 5x5 patch ("radius" 2) round the target for "warn"
##     ticks, then strikes it: damage less "falloff" per tile from the centre,
##     and "effect" (a magic attack: the Resistance skill helps).
##   A "bolt" may carry "effect" with "effect_chance" and "effect_ticks".
##   "rally": gives every other creature of its family within "range" the
##     "effect" (a fury) for "ticks".
##   "pull": draws a target in sight within "range" up to "pull" tiles
##     toward the creature, then puts "effect" on it (a siren's song).
##   "gaze": in sight within "range", a warning for "warn" ticks, then the
##     target turns to stone for "ticks" if it is still in sight.
## "cooldown" is in ticks.
const CREATURE_SPELLS := {
	"hex": {"name": "Hex", "kind": "bolt", "min": 14, "max": 24, "range": 6, "cooldown": 40},
	"chill": {"name": "Chill", "kind": "bolt", "min": 22, "max": 36, "range": 6, "cooldown": 45},
	"arrow_shot": {"name": "Arrow", "kind": "bolt", "min": 10, "max": 16, "range": 7, "cooldown": 40, "physical": true},
	"venom_1": {"name": "Venom", "kind": "on_hit", "chance": 0.25, "effect": "poisoned", "ticks": 100, "power": 2},
	"venom_2": {"name": "Venom", "kind": "on_hit", "chance": 0.3, "effect": "poisoned", "ticks": 100, "power": 5},
	"venom_3": {"name": "Venom", "kind": "on_hit", "chance": 0.35, "effect": "poisoned", "ticks": 100, "power": 10},
	"rend": {"name": "Rend", "kind": "on_hit", "chance": 0.25, "effect": "bleeding", "ticks": 80, "power": 3, "stacks": 2},
	"root": {"name": "Root", "kind": "on_hit", "chance": 0.2, "effect": "rooted", "ticks": 60, "power": 0},
	"fury": {"name": "Fury", "kind": "fury", "effect": "fury", "ticks": 200},
	"charge": {"name": "Charge", "kind": "charge", "range": 4, "cooldown": 200, "effect": "dazed", "ticks": 20},
	"pounce": {"name": "Pounce", "kind": "pounce", "range": 3, "cooldown": 120},
	"crush": {"name": "Crush", "kind": "on_hit", "chance": 0.2, "effect": "dazed", "ticks": 20, "power": 0},
	"dread_touch": {"name": "Dread", "kind": "on_hit", "chance": 0.2, "effect": "dread", "ticks": 40, "power": 0},
	"wisp_bolt": {"name": "Wisp Light", "kind": "bolt", "min": 16, "max": 26, "range": 6, "cooldown": 40},
	"frost_bite": {"name": "Frost Bite", "kind": "on_hit", "chance": 0.25, "effect": "slowed", "ticks": 60, "power": 0},
	"frost_bolt": {"name": "Frost Bolt", "kind": "bolt", "min": 24, "max": 38, "range": 6, "cooldown": 45, "effect": "slowed", "effect_chance": 0.5, "effect_ticks": 60},
	"thrown_rock": {"name": "Thrown Rock", "kind": "bolt", "min": 30, "max": 48, "range": 5, "cooldown": 80, "physical": true, "effect": "dazed", "effect_chance": 0.3, "effect_ticks": 20},
	"frost_rain": {"name": "Frost Rain", "kind": "rain", "range": 6, "radius": 2, "warn": 20, "cooldown": 240, "min": 40, "max": 60, "falloff": 0.15, "effect": "slowed", "ticks": 60},
	"burn": {"name": "Burn", "kind": "on_hit", "chance": 0.25, "effect": "burning", "ticks": 80, "power": 8},
	"fire_bolt": {"name": "Fire Bolt", "kind": "bolt", "min": 30, "max": 48, "range": 6, "cooldown": 45, "effect": "burning", "effect_chance": 0.4, "effect_ticks": 60, "effect_power": 6},
	"fire_rain": {"name": "Fire Rain", "kind": "rain", "range": 6, "radius": 2, "warn": 20, "cooldown": 240, "min": 55, "max": 80, "falloff": 0.15, "effect": "burning", "ticks": 80, "power": 8},
	"powder_shot": {"name": "Powder Shot", "kind": "bolt", "min": 40, "max": 62, "range": 7, "cooldown": 60, "physical": true},
	"rally": {"name": "Rally", "kind": "rally", "range": 5, "cooldown": 300, "effect": "fury", "ticks": 160},
	"siren_song": {"name": "Siren Song", "kind": "pull", "range": 6, "cooldown": 260, "pull": 2, "effect": "dazed", "ticks": 15},
	"stone_gaze": {"name": "Stone Gaze", "kind": "gaze", "range": 5, "cooldown": 300, "warn": 20, "effect": "stone", "ticks": 40},
}
## Fighting unarmed (no weapon, or knuckles) for a class with no "unarmed" mod.
const UNARMED_MOD_DEFAULT := 0.6
## Paralysing blows: 5%, plus a fifth of a point per point of Brawling (the
## main driver: +20% at 100), plus a fifth of a point per level above the
## first (a slight push: +3.8% at level 20), never above PARALYSE_CAP.
## Paralysis lasts three seconds.
const PARALYSE_BASE := 0.05
const PARALYSE_PER_SKILL := 0.002
const PARALYSE_PER_LEVEL := 0.002
const PARALYSE_CAP := 0.35

## Shield block: a blow that would land is stopped. 5%, plus a fifth of a
## point per point of Shields skill, plus a fifth of a point per level above
## the first, times the class's shield aptitude ("mods.shield"), never above
## BLOCK_CAP.
const BLOCK_BASE := 0.05
const BLOCK_PER_SKILL := 0.002
const BLOCK_PER_LEVEL := 0.002
const BLOCK_CAP := 0.4
## Characters gain this much attack and evasion power per level above the first.
const LEVEL_POWER := 1.0
## Each level the attacker is above the defender adds this to its chance to
## land a blow (and each level below takes it away), up to LEVEL_GAP_CAP.
const LEVEL_GAP_PER_LEVEL := 0.01
const LEVEL_GAP_CAP := 0.1

## The highest character level. Skill caps reach 100 here (see Combat.skill_cap).
const MAX_LEVEL := 50
## A newcomer cannot pass this level before sailing from the Isle of First
## Light (IAO's island cap, docs/WORLD.md 2.1).
const ISLE_LEVEL_CAP := 15
## Who fights whom (docs/PEOPLE.md 6). A fighter switches target only when
## another passes the current one's threat by this share (in melee range /
## at range). Threat fades by THREAT_DECAY at each decision; standing in
## aggro range adds THREAT_NEAR. Decisions come every DECISION_TICKS.
## Threat is kept in hundredths, as whole numbers, so a saved world loads to
## the exact same values (decimals lose their last digit through JSON).
const THREAT_SWITCH_MELEE_PCT := 110
const THREAT_SWITCH_RANGED_PCT := 130
const THREAT_DECAY_PCT := 95
const THREAT_NEAR := 50
## A beast does not start a fight with a character this many levels above
## it (docs/AI.md G1; tunable). Struck, it fights back.
const AGGRO_LEVEL_GAP := 10
## Healing someone a creature or soldier is fighting draws its threat on
## the healer: a heal counts as this share of the same amount of damage
## (docs/AI.md H1; tunable).
const THREAT_HEAL_PCT := 50
const DECISION_TICKS := 10
## Far zones (docs/SPEED.md S5): zones more than NEAR_EXITS exits from the
## player's run every FAR_EVERY ticks.
const FAR_EVERY := 4
const NEAR_EXITS := 1
## Zones this many exits or more from the player's run in outline (S7).
const OUTLINE_EXITS := 4
## Ticks between two things one adventurer or townsperson says.
const SPEAK_EVERY := 20 * 20
## Teams (docs/AI.md T1): at most this many members; experience shared
## within this many tiles (T2); "Team up" is yes from this score (tunable);
## a member this far from its place drops what it does to catch up.
const TEAM_MAX := 4
const TEAM_XP_RANGE := 15
const TEAM_ACCEPT := 0.35
const TEAM_LEASH := 12
## Attack tokens a character hands out: so many at once in melee and at
## range; a token lasts TOKEN_TICKS unless renewed by attacking.
const MELEE_TOKENS := 3
const RANGED_TOKENS := 2
const TOKEN_TICKS := 60
## What adventurers say (docs/PEOPLE.md 4.3), our own words, by situation.
## "{side}" becomes their side's greeting word.
const SPEECH := {
	"greet": ["Well met.", "{side} keep you!", "Good hunting.", "Watch yourself out there."],
	"out_of_potions": ["Out of potions again...", "Last potion gone.", "I need to restock."],
	"flee": ["Too many!", "I'm out of here!", "Not today!"],
	"event": ["To the crossing!", "For the {side}, to the Border!", "The Border needs us."],
	"taunt": ["Run back to your towers!", "This road is mine.", "You picked the wrong path.", "{side} take you!", "Your purse or your life!"],
	"assist": ["Hold on, I'm coming!", "I've got your back!", "Over here, beast!"],
	"help": ["Help me, over here!", "A hand, anyone?"],
	"level": ["Finally, another level!", "Stronger every day.", "Level up!"],
	"kill": ["Down you go.", "Another one.", "Too easy."],
	"loot_bag": ["Mine!", "Finders keepers.", "Somebody's bad day..."],
	"died": ["Ugh...", "Not again..."],
	"shop": ["Potions, please. Lots of them.", "The usual, and quick.", "What will you give me for these?", "Fill my bag, merchant."],
	"to_town": ["Back to town for supplies.", "Time to sell this lot.", "I need potions."],
	"town": ["Lovely day for it.", "Have you seen the price of bread?", "Mind the cart!", "They say wolves are bold this year.",
		"Fresh fish! Well, fresh this morning.", "Watch where you step, traveller.", "Another adventurer, another tale."],
	# Teams (docs/AI.md T1): answers to "Team up", and why one leaves.
	"team_yes": ["Lead on.", "Gladly. Where to?", "Two blades are better than one."],
	"team_no_side": ["Not with your colours.", "We don't march under the same banner.", "Find your own kind."],
	"team_no_taken": ["I already ride with others.", "My company is full of friends already.", "Sorry, I'm spoken for."],
	"team_no_full": ["Your band is big enough.", "Four's plenty. Ask me another time.", "No room for one more, friend."],
	"team_no_busy": ["Not now, I'm busy.", "Ask me later.", "Can't you see I'm in a hurry?"],
	"team_no_leaving": ["I'm about to turn in.", "Not tonight, I'm heading off soon.", "My lamp's nearly out. Another day."],
	"team_no_sociable": ["I hunt alone.", "Thanks, but I work better on my own.", "I keep my own company."],
	"team_no_level": ["We'd only slow each other down.", "You're not the right match for where I'm headed.", "Find someone nearer your strength."],
	"team_no_memory": ["After what you did? No.", "I remember you. No.", "Not you. Not again."],
	"team_leave_session": ["Time for me to rest. Farewell.", "I'm done for today. Good luck.", "That's me finished. Safe roads."],
	"team_leave_band": ["This place isn't for me. I'm off.", "I can't do any good here. Farewell.", "This ground is wrong for me. Good luck."],
	"team_leave_side": ["You've turned your coat. We're done.", "I don't ride with turncoats.", "Our roads part here."],
	"team_leave_memory": ["I've had enough of you.", "You keep leaving me to die. I'm out.", "That's the last time. Goodbye."],
	"team_leave_gone": ["No sign of our leader. I'm going.", "Waited long enough. Farewell.", "Nobody's coming back. I'm off."],
	"team_leave_dismissed": ["As you wish. Safe travels.", "Fair enough. Look after yourself.", "Until next time, then."],
	"team_leave_betrayal": ["Traitor!", "You'd strike your own? Get away from us!", "That's it, you're out!"],
	"team_wait": ["Wait for me!", "Hold on, I'm coming!", "Not so fast!"],
	"team_ask": ["Anyone for a hunt?", "Fancy some company?", "Looking for a partner."],
	"team_ready": ["Ready when you are.", "Good to go.", "Let's move."],
	"team_potions": ["I'm nearly out.", "Low on potions here.", "I need to restock soon."],
	"team_hold": ["I'll wait here.", "Holding here.", "I'll stay put."],
	"team_follow": ["Right behind you.", "Lead the way.", "Coming."],
}
const TOWNSFOLK: Array[String] = ["citizen", "citizen", "porter", "fisher", "child"]
## A town errand: where townsfolk go, how likely, and how long they stay (s).
const ERRANDS := {
	"merchant": {"weight": 3, "stay": [3, 6]}, "banker": {"weight": 1, "stay": [3, 5]},
	"healer": {"weight": 1, "stay": [3, 5]}, "fountain": {"weight": 3, "stay": [6, 20]},
	"bench": {"weight": 3, "stay": [8, 25]}, "gate": {"weight": 2, "stay": [4, 12]},
}
const SIDE_WORDS := {"concord": "Dawn", "unsworn": "The road", "host": "Ash"}
## Faction points (docs/FACTIONS.md 5.1): a soldier pays SOLDIER_POINTS_BASE
## plus a third of its level, at most SOLDIER_POINTS_MAX. Nothing for victims
## below POINTS_MIN_LEVEL or more than POINTS_LEVEL_GAP levels below the
## killer; a quarter for one of the killer's own side.
const SOLDIER_POINTS_BASE := 10
const SOLDIER_POINTS_MAX := 20
const POINTS_MIN_LEVEL := 13
const POINTS_LEVEL_GAP := 5
const POINTS_OWN_SIDE := 0.25
## Owner's rule (2026-11-30), for you and adventurers alike: dying where
## things are lost drops all carried gold below this amount; a purse of
## this much or more is kept whole.
const GOLD_KEPT_FROM := 10000
## Reputation (FACTIONS 8): benefits grow from REPUTATION_FROM to
## REPUTATION_FULL (up to +20% when selling, 8% off when buying); a Legend
## of one's side from LEGEND_REPUTATION.
const REPUTATION_FROM := 100
const REPUTATION_FULL := 2000
const LEGEND_REPUTATION := 1500
## Changing sides (docs/FACTIONS.md 6). Renouncing the Concord: from
## RENOUNCE_LEVEL, for RENOUNCE_GOLD, at Eldergrove. The pardon back: a wait of
## PARDON_TICKS of play, PARDON_PER_KILL more for each Concord soldier killed
## since renouncing, at most PARDON_MAX_TICKS; or PARDON_GOLD_PER_HOUR per
## hour left. The wallet left behind loses SIDE_CHANGE_LOSS[n] on the n-th
## change (the last value for every change after).
const RENOUNCE_LEVEL := 25
const RENOUNCE_GOLD := 3000
const PARDON_TICKS := 2 * 3600 * 20
const PARDON_PER_KILL := 5 * 60 * 20
const PARDON_MAX_TICKS := 10 * 3600 * 20
const PARDON_GOLD_PER_HOUR := 1000
const SIDE_CHANGE_LOSS := [0.15, 0.25, 0.35, 0.45, 0.55, 0.60]
## Armies (docs/FACTIONS.md 5): who may join, at what level and points, the
## points each further rank asks, the experience they pay, and the titles.
const ARMIES := {
	"dawn_guard": {"name": "the Dawn Guard", "side": "concord", "level": 45, "points": 2000, "recruiter": "marshal", "prefix": "dawn"},
	"ember_host": {"name": "the Ember Host", "side": "host", "level": 45, "points": 2000, "recruiter": "warlord", "prefix": "ember"},
}
const RANK_STEP := 350
const MAX_RANK := 15
const JOIN_XP := 6000
const RANK_XP := 2000
## Weapon tiers come at these ranks; armour at ranks 1 and 15.
const WEAPON_TIER_RANKS: Array[int] = [1, 4, 8, 11, 15]
const ARMOUR_TIER_RANKS: Array[int] = [1, 15]
const RANKS := {
	"dawn_guard": ["Sworn Blade", "Shieldbearer", "Sergeant", "Lieutenant", "Captain", "Vanguard", "Warden of the Dawn",
		"Knight", "Knight-Errant", "Crown Guard", "Herald of Light", "High Knight", "Lord Protector", "Paragon", "Dawnbringer"],
	"ember_host": ["Cinderborn", "Raider", "Flamecaller", "Reaver", "Warlord's Hand", "Scorcher", "Ashbringer",
		"Cinder Knight", "Herald of Ash", "Pyre Marshal", "Soulburner", "Harbinger", "Lord of Embers", "Prince of Ruin", "Ashen Sovereign"],
}
## Where each side may sail from the Isle (docs/FACTIONS.md 4), by area id
## (Eldergrove is in Elderwood, Duskwater in Mirefen). Towns not
## built yet are skipped; if a side has none, every Mainland harbour is offered.
## The two factions you can start in (FACTIONS 11), and their towns of
## origin; the Unsworn are renegades, made in play, never chosen.
const SIDE_HOMES := {"concord": ["thornhold", "saltmere"], "host": ["cinderfall"]}
const SIDE_NAMES := {"concord": "the Concord", "host": "the Ember Host", "unsworn": "no one: a renegade"}
## The cities you may start from (PLAN 7.3a): each faction's own towns;
## the free towns are kept for exploring.
## The training grounds' creatures dressed for each city (PLAN 7.3a): the
## same templates and strength everywhere, another name and colour. The
## tint is laid over the sprite. Thornhold's grounds keep the plain ones.
const REGION_SKINS := {
	"grounds_saltmere": {
		"rat": {"name": "Dock Rat", "tint": "c9b89a"}, "giant_rat": {"name": "Wharf Rat", "tint": "c9b89a"},
		"beetle": {"name": "Sand Beetle", "tint": "e6d29a"}, "wolf": {"name": "Marsh Wolf", "tint": "9fb89a"},
		"greymane": {"name": "Brinefang", "tint": "9fc0c9"}, "adder": {"name": "Mud Adder", "tint": "a89a7a"},
		"boar": {"name": "Bog Boar", "tint": "9fa88a"}, "bandit": {"name": "Wrecker", "tint": "a0b4c8"},
		"bandit_archer": {"name": "Wrecker Archer", "tint": "a0b4c8"}, "spider": {"name": "Marsh Spider", "tint": "9fb89a"},
	},
	"grounds_cinderfall": {
		"rat": {"name": "Ash Rat", "tint": "a89a9a"}, "giant_rat": {"name": "Soot Rat", "tint": "8a8080"},
		"beetle": {"name": "Coal Beetle", "tint": "7a6a6a"}, "wolf": {"name": "Ember Wolf", "tint": "e0a080"},
		"greymane": {"name": "Blackmane", "tint": "8a6a60"}, "adder": {"name": "Ash Adder", "tint": "c8a090"},
		"boar": {"name": "Cinder Boar", "tint": "c89a80"}, "bandit": {"name": "Scavenger", "tint": "d0a890"},
		"bandit_archer": {"name": "Scavenger Archer", "tint": "d0a890"}, "spider": {"name": "Ash Spider", "tint": "b09088"},
	},
}
const ORIGIN_CITIES := {
	"thornhold": {"name": "Thornhold", "faction": "concord", "about": "The Concord's capital, seat of the Dawn Guard."},
	"saltmere": {"name": "Saltmere", "faction": "concord", "about": "The Concord's port of trade on the southern coast."},
	"cinderfall": {"name": "Cinderfall", "faction": "host", "about": "The Ember Host's town among the ash and lava."},
}
const GENDERS := {"male": {"name": "Male"}, "female": {"name": "Female"}}
## Heads to pick from per race and gender (art for them comes later).
const HEADS := 4
const FACTIONS := {
	"concord": {"name": "The Concord", "about": "The knights' realm: the Dawn Guard, Thornhold and Saltmere. Enemies of the Host and of renegades."},
	"host": {"name": "The Ember Host", "about": "The warband of the ash lands: Cinderfall. Enemies of the Concord and of renegades."},
}
## Magic resistance: half a point of damage removed per point of Resistance
## (the main driver: 50% at 100), plus a fifth of a point per level above the
## first (a slight push), never more than RESIST_CAP. Gear wards apply after.
const RESIST_PER_SKILL := 0.005
const RESIST_PER_LEVEL := 0.002
const RESIST_CAP := 0.6
const PARALYSE_TICKS := 60
## Bosses shake off harmful effects in this share of the time.
const BOSS_EFFECT_SHARE := 0.5
## After a paralysis ends the creature cannot be paralysed again for this long,
## so a lucky run of blows cannot hold it for ever.
const STEADIED_TICKS := 40

const ATTRIBUTES: Array[String] = ["strength", "agility", "intelligence", "constitution", "charisma"]
const BASE_ATTRIBUTE := 18
## Skills grow by practice: each use earns practice points, more for a
## success than a failure, and the next point costs PRACTICE_FIRST_POINT
## times PRACTICE_GROWTH to the power of the current skill (5% more each).
const PRACTICE_SUCCESS := 50
const PRACTICE_FAILURE := 20
const PRACTICE_FIRST_POINT := 200
const PRACTICE_GROWTH := 1.05
## Every character starts with 0 in every skill; skills are earned by use
## (fighting, being hit, casting, gathering, forging), never chosen.
const SKILL_LABELS := {
	"melee": "Weapons", "evasion": "Tactics", "defense": "Shields", "magic": "Magic",
	"archery": "Archery", "resistance": "Resistance", "brawling": "Brawling",
	"woodcutting": "Woodcutting", "mining": "Mining", "fishing": "Fishing", "smithing": "Smithing",
	"meditation": "Meditation", "survival": "Survival", "stabbing": "Stabbing", "luck": "Luck", "hiding": "Hiding",
	"herbalism": "Herbalism", "alchemy": "Alchemy", "carpentry": "Carpentry", "tailoring": "Tailoring", "cooking": "Cooking",
	"throwing": "Throwing", "riding": "Riding", "navigation": "Navigation",
}
## New skills (PLAN 7.9). Meditation: mana each second while meditating, a
## share of the most mana, growing with the skill.
const MEDITATE_BASE := 0.01
const MEDITATE_PER_SKILL := 0.0004
## Survival: out of a fight this long, health and stamina come back faster.
const CALM_TICKS := 5 * 20
const SURVIVAL_BASE := 0.004
const SURVIVAL_PER_SKILL := 0.0002
## Stabbing: chance of a deep wound with a stabbing weapon, by skill and
## level, scaled by the class's aptitude, capped.
const STAB_BASE := 0.04
const STAB_PER_SKILL := 0.0025
const STAB_PER_LEVEL := 0.001
const STAB_CAP := 0.45
const STAB_APTITUDE := {"assassin": 2.0, "rogue": 1.6, "hunter": 1.0}
## Luck: drop chances and gold grow by this much per point.
const LUCK_DROPS := 0.003
const LUCK_GOLD := 0.002
## Hiding: each try (key O) is a chance; first blow from hiding hits harder.
const HIDE_BASE := 0.15
const HIDE_PER_SKILL := 0.006
const HIDE_APTITUDE := {"assassin": 0.2, "rogue": 0.15, "hunter": 0.1}
const HIDE_CAP := 0.9
const HIDE_TRY_TICKS := 15
const HIDE_STAMINA := 2
const AMBUSH_MULTIPLIER := 1.5
## Ship tickets (PLAN 7.10): the price of a passage between landmasses;
## a newcomer's first passage off the Isle is free. Your faction's
## reputation takes up to TICKET_REPUTATION off in its own towns.
const TICKET_PRICES := {"isle|mainland": 300, "black_isles|mainland": 900, "black_isles|isle": 1100}
const TICKET_REPUTATION := 0.2
## The trades (PLAN 7.3): each artisan's craft, its skill, and the word
## for working it.
const TRADES := {
	"smithing": {"name": "Forge", "verb": "forge"}, "carpentry": {"name": "Workbench", "verb": "make"},
	"tailoring": {"name": "Loom", "verb": "sew"}, "alchemy": {"name": "Still", "verb": "brew"},
	"cooking": {"name": "Kitchen", "verb": "cook"},
}
## Herbalism: what a herb patch gives (chance in a hundred, in order).
const HERBS := [["redleaf", 60], ["bluebell", 35], ["sunroot", 5]]
## Throwing: hit chance (the class's knack for it is its "throw").
const THROW_BASE := 0.5
const THROW_PER_SKILL := 0.004

## Each race shifts the base attributes. What the attributes do:
##   strength      extra melee damage          agility    attack and evasion power
##   intelligence  mana                        constitution  health and stamina
##   charisma      prices at the merchant
const RACES := {
	"human": {
		"name": "Human", "about": "No strengths, no weaknesses.",
		"mods": {},
	},
	"elf": {
		"name": "Elf", "about": "Quick and clever, but slight.",
		"mods": {"agility": 3, "intelligence": 2, "charisma": 2, "strength": -1, "constitution": -2},
	},
	"dwarf": {
		"name": "Dwarf", "about": "Strong and very hardy. Poor with magic.",
		"mods": {"strength": 3, "constitution": 4, "agility": -2, "intelligence": -4, "charisma": -1},
	},
	"halfling": {
		"name": "Halfling", "about": "Nimble and well liked, but weak.",
		"mods": {"agility": 4, "charisma": 3, "intelligence": 1, "strength": -4},
	},
	"orc": {
		"name": "Orc", "about": "Brutally strong. Clumsy, dull and disliked.",
		"mods": {"strength": 5, "constitution": 2, "agility": -1, "intelligence": -4, "charisma": -4},
	},
}

## "mods" multiply the character's attack power, melee damage, evasion power
## and shield use; "ranged" further scales both attack and damage with a bow.
## A class with no "mana" never has any, whatever its race.
## Fighting unarmed: "mods.unarmed" scales attack power and damage (default
## UNARMED_MOD_DEFAULT); "paralyse"
## lets unarmed hits paralyse; "fist" is [min, max, min per level, max per
## level] for the bare-fist roll (default FIST_MIN..FIST_MAX).
## "role" is its place in a team (docs/AI.md T4): "front" engages first,
## "back" keeps behind a front teammate, "mender" heals teammates first.
## One entry says everything about a class (docs/CLASSES.md 2.1):
## "attributes" the two it leans on (the creation screen's advice);
## "practises" the fighting skills an adventurer of it has trained;
## "prefers" the weapon family an adventurer of it carries ("": any it may
## use but a bow); "army_weapon" and "army_body" the families an army issues
## it (the body: the heaviest it may wear, casters the robe; owner,
## 2026-12-01); "weight" how common it is among adventurers (0: never one);
## "throw" its knack for throwing, added to the hit chance; "gear" the
## families it may use by slot (docs/ITEMS.md 3.3); "mods.heal" how much it
## heals and "mods.cast" its time between spells (1.0 usual; not read yet).
## The spells each class started with before scrolls (docs/ITEMS.md I7),
## kept only so an older save's characters keep what they had: on load they
## learn each of these whose level they have reached.
## And the levels those spells asked before the Magic gates (SPELLS S0), for
## the same purpose.
const SPELL_LEVELS_BEFORE_MAGIC := {"firebolt": 3, "greater_mend": 4, "purify": 10, "cure_poison": 5, "release": 8}
const SPELLS_BEFORE_SCROLLS := {"wanderer": ["spark", "mend"], "mage": ["spark", "mend", "firebolt"], "rogue": ["mend"],
	"cleric": ["spark", "mend", "greater_mend", "purify"], "paladin": ["mend"]}
const CLASSES := {
	"wanderer": {
		"mods": {"attack": 0.85, "damage": 0.85, "evasion": 0.9, "shield": 0.7, "ranged": 0.85, "heal": 1.0, "cast": 1.0},
		"name": "Wanderer", "role": "front", "about": "Balanced. Handy with a blade and knows a little magic.",
		"hp": 100, "mana": 60, "min_hit": 1, "max_hit": 3, "armor": 1,
		"move_delay": 4,
		"hp_gain": 10, "mana_gain": 5, "spells": ["spark"],
		# Its magic group (docs/SPELLS.md 3.1, S0): half_fighter, half_caster, caster, or "" with no mana.
		"magic_group": "half_fighter",
		"inventory": {"red_potion": 3, "blue_potion": 2},
		"equipment": {"weapon": "rusty_sword"}, "color": "3f7fd9",
		"gear": {"weapon": ["sword", "mace", "staff", "bow", "knife"], "shield": ["shield"], "helmet": ["helm", "cap", "circlet"], "armor": ["mail", "leather", "robe"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["strength", "intelligence"], "practises": ["evasion", "magic", "resistance"], "prefers": "", "army_weapon": "sword", "army_body": "mail", "weight": 0, "throw": 0.0,
	},
	"warrior": {
		"mods": {"attack": 1.0, "damage": 1.1, "evasion": 1.0, "shield": 1.0, "ranged": 0.8, "heal": 1.0, "cast": 1.0},
		"name": "Warrior", "role": "front", "about": "Tough and hard-hitting. No magic at all.",
		"hp": 140, "mana": 0, "min_hit": 2, "max_hit": 4, "armor": 2,
		"move_delay": 4,
		"hp_gain": 16, "mana_gain": 0, "spells": ["break_free", "frenzy", "second_wind", "pin", "war_cry"],
		"magic_group": "",
		"inventory": {"red_potion": 5},
		"equipment": {"weapon": "rusty_sword", "helmet": "leather_cap", "armor": "leather_armor", "shield": "wooden_shield"}, "color": "b5402f",
		"gear": {"weapon": ["sword", "axe", "knife"], "shield": ["shield", "great_shield"], "helmet": ["helm", "cap"], "armor": ["plate", "mail", "leather"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["strength", "constitution"], "practises": ["melee", "evasion", "defense", "resistance"], "prefers": "", "army_weapon": "sword", "army_body": "plate", "weight": 20, "throw": 0.0,
	},
	"mage": {
		"mods": {"attack": 0.5, "damage": 0.6, "evasion": 0.5, "shield": 0.3, "ranged": 0.5, "heal": 1.0, "cast": 1.0},
		"name": "Mage", "role": "back", "about": "Fragile, with strong ranged spells. Buys Firebolt from a magician at level 3.",
		"hp": 70, "mana": 110, "min_hit": 1, "max_hit": 2, "armor": 0,
		"move_delay": 4,
		"hp_gain": 6, "mana_gain": 12, "spells": ["spark"],
		"magic_group": "caster",
		"inventory": {"red_potion": 2, "blue_potion": 5},
		"equipment": {"weapon": "oak_staff"}, "color": "5b4fd0",
		"gear": {"weapon": ["staff", "knife"], "shield": [], "helmet": ["cap", "circlet"], "armor": ["robe"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["intelligence", "charisma"], "practises": ["evasion", "magic", "resistance"], "army_weapon": "staff", "army_body": "robe", "weight": 14, "throw": 0.0,
		"prefers": "staff",
	},
	"rogue": {
		"mods": {"attack": 1.0, "damage": 0.95, "evasion": 1.2, "shield": 0.5, "ranged": 0.9, "stab": 0.3, "heal": 1.0, "cast": 1.0},
		"name": "Rogue", "role": "front", "about": "Fast and hard to hit. Can mend wounds but not attack with magic.",
		"hp": 90, "mana": 40, "min_hit": 1, "max_hit": 3, "armor": 1,
		"move_delay": 3,
		"hp_gain": 9, "mana_gain": 4, "spells": ["spark"],
		"magic_group": "half_fighter",
		"inventory": {"red_potion": 4, "blue_potion": 1},
		"equipment": {"weapon": "rusty_sword"}, "color": "3c8f5a",
		"gear": {"weapon": ["sword", "axe", "knife", "dagger", "bow"], "shield": ["shield"], "helmet": ["helm", "cap", "circlet"], "armor": ["leather", "robe"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["agility", "strength"], "practises": ["melee", "evasion", "magic", "resistance", "stabbing"], "prefers": "", "army_weapon": "dagger", "army_body": "leather", "weight": 14, "throw": 0.1,
	},
	# The Assassin (owner, 2026-11-30): a dagger specialist. The best at
	# stabbing, and its deep wounds cut deeper ("stab_damage"), but frail:
	# little health, light armour only, no shield, no magic.
	"assassin": {
		"mods": {"attack": 1.0, "damage": 0.95, "evasion": 1.15, "shield": 0.0, "ranged": 0.7, "stab_damage": 1.3, "heal": 1.0, "cast": 1.0},
		"name": "Assassin", "role": "back", "about": "A dagger specialist: the deepest wounds, but frail, and only in light armour.",
		"hp": 80, "mana": 0, "min_hit": 1, "max_hit": 3, "armor": 0,
		"move_delay": 3,
		"hp_gain": 8, "mana_gain": 0, "spells": [],
		"magic_group": "",
		"inventory": {"red_potion": 5},
		"equipment": {"weapon": "dagger"}, "color": "4a3a5a",
		"gear": {"weapon": ["dagger", "knife"], "shield": [], "helmet": ["cap", "circlet"], "armor": ["leather"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["agility", "strength"], "practises": ["melee", "evasion", "resistance", "stabbing"], "prefers": "", "army_weapon": "dagger", "army_body": "leather", "weight": 10, "throw": 0.1,
		"art": "rogue",
	},
	"cleric": {
		"mods": {"attack": 0.75, "damage": 0.75, "evasion": 0.8, "shield": 0.85, "ranged": 0.6, "heal": 1.0, "cast": 1.0},
		"name": "Cleric", "role": "mender", "about": "A healer who can hold a line. Buys its mends from a magician.",
		"hp": 90, "mana": 80, "min_hit": 1, "max_hit": 3, "armor": 1,
		"move_delay": 4,
		"hp_gain": 9, "mana_gain": 9, "spells": ["spark"],
		"magic_group": "half_caster",
		"inventory": {"red_potion": 2, "blue_potion": 3},
		"equipment": {"weapon": "oak_staff", "shield": "wooden_shield"}, "color": "d8d2b0",
		"gear": {"weapon": ["mace", "staff", "knife"], "shield": ["shield", "great_shield"], "helmet": ["helm", "cap", "circlet"], "armor": ["mail", "leather", "robe"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["intelligence", "constitution"], "practises": ["melee", "evasion", "defense", "magic", "resistance"], "prefers": "", "army_weapon": "staff", "army_body": "robe", "weight": 14, "throw": 0.0,
	},
	"paladin": {
		"mods": {"attack": 0.9, "damage": 0.92, "evasion": 0.85, "shield": 1.0, "ranged": 0.6, "heal": 1.0, "cast": 1.0},
		"name": "Paladin", "role": "front", "about": "A sturdy fighter with a little healing magic.",
		"hp": 115, "mana": 30, "min_hit": 2, "max_hit": 4, "armor": 1,
		"move_delay": 4,
		"hp_gain": 12, "mana_gain": 4, "spells": ["spark"],
		"magic_group": "half_fighter",
		"inventory": {"red_potion": 4, "blue_potion": 1},
		"equipment": {"weapon": "rusty_sword", "shield": "wooden_shield"}, "color": "c9b458",
		"gear": {"weapon": ["sword", "mace", "knife"], "shield": ["shield", "great_shield"], "helmet": ["helm", "cap"], "armor": ["plate", "mail", "leather"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["strength", "intelligence"], "practises": ["melee", "evasion", "defense", "magic", "resistance"], "prefers": "", "army_weapon": "sword", "army_body": "plate", "weight": 12, "throw": 0.0,
	},
	"hunter": {
		"mods": {"attack": 0.8, "damage": 0.85, "evasion": 0.95, "shield": 0.6, "ranged": 1.15, "heal": 1.0, "cast": 1.0},
		"name": "Hunter", "role": "back", "about": "Deadly with a bow from a distance. No magic.",
		"hp": 95, "mana": 0, "min_hit": 1, "max_hit": 3, "armor": 0,
		"move_delay": 4,
		"hp_gain": 9, "mana_gain": 0, "spells": ["break_free", "frenzy", "second_wind", "pin", "piercing_shot"],
		"magic_group": "",
		"inventory": {"red_potion": 3, "arrow": 80, "dagger": 1},
		"equipment": {"weapon": "short_bow"}, "color": "6b8f3a",
		"gear": {"weapon": ["bow", "knife"], "shield": ["shield"], "helmet": ["helm", "cap"], "armor": ["mail", "leather"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["agility", "constitution"], "practises": ["evasion", "archery", "resistance"], "army_weapon": "bow", "army_body": "mail", "weight": 14, "throw": 0.05,
		"prefers": "bow",
	},
	"gladiator": {
		"mods": {"attack": 0.9, "damage": 0.9, "evasion": 0.95, "shield": 0.4, "ranged": 0.7, "unarmed": 1.0, "heal": 1.0, "cast": 1.0},
		"paralyse": true, "fist": [1, 2, 0.1, 0.2],
		"name": "Gladiator", "role": "front", "about": "Fights with bare fists and knuckles, faster than anyone. Its blows can leave a creature paralysed.",
		"hp": 105, "mana": 0, "min_hit": 2, "max_hit": 4, "armor": 0, "attack_delay": 12,
		"move_delay": 4,
		"hp_gain": 10, "mana_gain": 0, "spells": ["break_free", "frenzy", "second_wind", "pin", "eclipse_fist"],
		"magic_group": "",
		"inventory": {"red_potion": 4},
		"equipment": {"weapon": "leather_wraps", "armor": "leather_armor"}, "color": "b87a3a",
		"gear": {"weapon": ["knuckles", "knife"], "shield": [], "helmet": ["helm", "cap"], "armor": ["mail", "leather"], "ring": ["ring"], "amulet": ["amulet"]},
		"attributes": ["agility", "strength"], "practises": ["evasion", "resistance", "brawling"], "army_weapon": "knuckles", "army_body": "mail", "weight": 12, "throw": 0.0,
		"prefers": "knuckles",
	},
}

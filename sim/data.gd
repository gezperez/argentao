extends RefCounted
## Static game data: creature templates, items and spells.

const NPCS := {
	"wolf": {
		"name": "Wolf", "hp": 30, "min_hit": 2, "max_hit": 6, "armor": 0,
		"melee": 20, "evasion": 15, "move_delay": 7, "aggro": 6,
		"xp": 18, "gold": [0, 4], "hostile": true, "color": "8a8f98",
	},
	"bandit": {
		"name": "Bandit", "hp": 55, "min_hit": 4, "max_hit": 9, "armor": 1,
		"melee": 35, "evasion": 25, "move_delay": 8, "aggro": 7,
		"xp": 40, "gold": [5, 20], "hostile": true, "color": "a8543a",
	},
	"skeleton": {
		"name": "Skeleton", "hp": 80, "min_hit": 6, "max_hit": 12, "armor": 2,
		"melee": 45, "evasion": 20, "move_delay": 10, "aggro": 5,
		"xp": 70, "gold": [8, 30], "hostile": true, "color": "e4e0cf",
	},
	"merchant": {
		"name": "Merchant", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "vendor": true, "color": "d9b23c",
	},
}

const ITEMS := {
	"red_potion": {"name": "Red potion", "heal": 35, "price": 20},
	"blue_potion": {"name": "Blue potion", "mana": 30, "price": 25},
}

const SPELLS := {
	"spark": {"name": "Spark", "mana": 12, "min": 8, "max": 16, "range": 7, "cooldown": 20},
	"mend": {"name": "Mend", "mana": 15, "heal_min": 18, "heal_max": 28, "cooldown": 30},
}

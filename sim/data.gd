extends RefCounted
## Static game data: creature templates, items and spells.

const NPCS := {
	"wolf": {
		"name": "Wolf", "hp": 30, "min_hit": 2, "max_hit": 6, "armor": 0,
		"melee": 20, "evasion": 15, "move_delay": 7, "aggro": 6,
		"xp": 18, "gold": [0, 4], "hostile": true, "color": "8a8f98",
		"drops": [["red_potion", 0.15], ["leather_cap", 0.06]],
	},
	"bandit": {
		"name": "Bandit", "hp": 55, "min_hit": 4, "max_hit": 9, "armor": 1,
		"melee": 35, "evasion": 25, "move_delay": 8, "aggro": 7,
		"xp": 40, "gold": [5, 20], "hostile": true, "color": "a8543a",
		"drops": [["red_potion", 0.2], ["rusty_sword", 0.12], ["leather_armor", 0.08]],
	},
	"skeleton": {
		"name": "Skeleton", "hp": 80, "min_hit": 6, "max_hit": 12, "armor": 2,
		"melee": 45, "evasion": 20, "move_delay": 10, "aggro": 5,
		"xp": 70, "gold": [8, 30], "hostile": true, "color": "e4e0cf",
		"drops": [["blue_potion", 0.2], ["wooden_shield", 0.1], ["iron_sword", 0.08]],
	},
	"merchant": {
		"name": "Merchant", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "vendor": true, "color": "d9b23c",
	},
}

const SLOTS: Array[String] = ["weapon", "shield", "helmet", "armor"]
const MAX_STACKS := 16

## Equipment bonuses use the keys min_hit, max_hit, armor, melee, evasion, magic.
const ITEMS := {
	"red_potion": {"name": "Red potion", "heal": 35, "price": 20},
	"blue_potion": {"name": "Blue potion", "mana": 30, "price": 25},
	"rusty_sword": {"name": "Rusty sword", "slot": "weapon", "min_hit": 2, "max_hit": 3, "price": 40},
	"iron_sword": {"name": "Iron sword", "slot": "weapon", "min_hit": 4, "max_hit": 7, "melee": 5, "price": 160},
	"oak_staff": {"name": "Oak staff", "slot": "weapon", "min_hit": 1, "max_hit": 2, "magic": 40, "price": 140},
	"wooden_shield": {"name": "Wooden shield", "slot": "shield", "armor": 1, "evasion": 8, "price": 70},
	"leather_cap": {"name": "Leather cap", "slot": "helmet", "armor": 1, "price": 35},
	"leather_armor": {"name": "Leather armor", "slot": "armor", "armor": 2, "price": 90},
	"chain_mail": {"name": "Chain mail", "slot": "armor", "armor": 4, "evasion": -5, "price": 260},
}

## What the merchant sells.
const SHOP: Array[String] = [
	"red_potion", "blue_potion", "iron_sword", "oak_staff",
	"wooden_shield", "leather_cap", "leather_armor", "chain_mail",
]

const SPELLS := {
	"spark": {"name": "Spark", "mana": 12, "min": 8, "max": 16, "range": 7, "cooldown": 20},
	"mend": {"name": "Mend", "mana": 15, "heal_min": 18, "heal_max": 28, "cooldown": 30},
}

extends RefCounted
## Static game data: creature templates, items and spells.

const NPCS := {
	"rat": {
		"level": 1, "family": "beast", "name": "Field Rat", "hp": 16, "min_hit": 1, "max_hit": 3, "armor": 0,
		"melee": 3, "evasion": 3, "move_delay": 7, "aggro": 4,
		"xp": 8, "gold": [0, 2], "hostile": true, "color": "7a6a5a",
		"drops": [["red_potion", 0.08]],
	},
	"giant_rat": {
		"level": 3, "family": "beast", "name": "Giant Rat", "hp": 45, "min_hit": 3, "max_hit": 6, "armor": 0,
		"melee": 9, "evasion": 8, "move_delay": 6, "aggro": 5,
		"xp": 24, "gold": [1, 5], "hostile": true, "color": "5e5048",
		"drops": [["hide", 0.2], ["red_potion", 0.1]],
	},
	"cellar_spider": {
		"level": 4, "family": "arachnid", "name": "Cellar Spider", "hp": 50, "min_hit": 4, "max_hit": 8, "armor": 0,
		"melee": 12, "evasion": 12, "move_delay": 6, "aggro": 5,
		"xp": 34, "gold": [0, 4], "hostile": true, "color": "8c7e6a",
		"drops": [["silk", 0.3]],
	},
	"rat_matron": {
		"level": 5, "family": "beast", "boss": true, "name": "Rat Matron", "hp": 260, "min_hit": 6, "max_hit": 11, "armor": 2,
		"melee": 16, "evasion": 12, "move_delay": 7, "aggro": 6,
		"xp": 220, "gold": [30, 60], "hostile": true, "color": "4a3e38",
		"drops": [["red_potion", 1.0], ["leather_armor", 0.4], ["iron_knuckles", 0.25]],
	},
	"web_lurker": {
		"level": 8, "family": "arachnid", "name": "Web Lurker", "hp": 120, "min_hit": 8, "max_hit": 14, "armor": 2,
		"melee": 24, "evasion": 22, "move_delay": 6, "aggro": 6,
		"xp": 95, "gold": [5, 20], "hostile": true, "color": "4a3a5a",
		"drops": [["silk", 0.5], ["blue_potion", 0.15]],
	},
	"broodmother": {
		"level": 9, "family": "arachnid", "boss": true, "name": "Broodmother", "hp": 520, "min_hit": 10, "max_hit": 18, "armor": 3,
		"melee": 28, "evasion": 22, "move_delay": 7, "aggro": 7,
		"xp": 480, "gold": [60, 120], "hostile": true, "color": "2e2234",
		"drops": [["silk", 1.0], ["long_bow", 0.3], ["spiked_knuckles", 0.2]],
	},
	"beetle": {
		"level": 1, "family": "insect", "name": "Ground Beetle", "hp": 24, "min_hit": 2, "max_hit": 4, "armor": 1,
		"melee": 4, "evasion": 2, "move_delay": 9, "aggro": 3,
		"xp": 11, "gold": [0, 3], "hostile": true, "color": "3c4a2a",
		"drops": [["red_potion", 0.06], ["hide", 0.1]],
	},
	"wolf": {
		"level": 2, "family": "beast", "name": "Wolf", "hp": 40, "min_hit": 3, "max_hit": 7, "armor": 0,
		"melee": 9, "evasion": 8, "move_delay": 7, "aggro": 6,
		"xp": 18, "gold": [0, 4], "hostile": true, "color": "8a8f98",
		"drops": [["red_potion", 0.15], ["hide", 0.4], ["leather_cap", 0.06]],
	},
	"bandit": {
		"level": 5, "family": "humanoid", "name": "Bandit", "hp": 70, "min_hit": 5, "max_hit": 11, "armor": 1,
		"melee": 16, "evasion": 14, "move_delay": 8, "aggro": 7,
		"xp": 40, "gold": [5, 20], "hostile": true, "color": "a8543a",
		"drops": [["red_potion", 0.2], ["rusty_sword", 0.12], ["leather_armor", 0.08]],
	},
	"skeleton": {
		"level": 9, "family": "undead", "name": "Skeleton", "hp": 150, "min_hit": 10, "max_hit": 18, "armor": 3,
		"melee": 28, "evasion": 19, "move_delay": 10, "aggro": 5,
		"xp": 110, "gold": [8, 30], "hostile": true, "color": "e4e0cf",
		"drops": [["blue_potion", 0.2], ["wooden_shield", 0.1], ["iron_sword", 0.08]],
	},
	"boar": {
		"level": 3, "family": "beast", "name": "Boar", "hp": 55, "min_hit": 4, "max_hit": 9, "armor": 1,
		"melee": 13, "evasion": 7, "move_delay": 6, "aggro": 4,
		"xp": 26, "gold": [0, 0], "hostile": true, "color": "7a563a",
		"drops": [["hide", 0.6]],
	},
	"spider": {
		"level": 6, "family": "arachnid", "name": "Spider", "hp": 60, "min_hit": 6, "max_hit": 10, "armor": 0,
		"melee": 17, "evasion": 18, "move_delay": 5, "aggro": 6,
		"xp": 48, "gold": [0, 0], "hostile": true, "color": "3a3340",
		"drops": [["silk", 0.5]],
	},
	"bandit_archer": {
		"level": 6, "family": "humanoid", "name": "Bandit Archer", "hp": 55, "min_hit": 3, "max_hit": 7, "armor": 0,
		"melee": 12, "evasion": 15, "move_delay": 8, "aggro": 8,
		"xp": 55, "gold": [6, 24], "hostile": true, "color": "8a6a3a", "casts": "arrow_shot",
		"drops": [["arrow", 0.6], ["short_bow", 0.1], ["red_potion", 0.15]],
	},
	"hedge_mage": {
		"level": 9, "family": "humanoid", "name": "Hedge Mage", "hp": 90, "min_hit": 2, "max_hit": 5, "armor": 0,
		"melee": 9, "evasion": 19, "move_delay": 9, "aggro": 7,
		"xp": 120, "gold": [15, 45], "hostile": true, "color": "6a3a8a", "casts": "hex",
		"drops": [["blue_potion", 0.35], ["mage_robe", 0.06], ["warded_circlet", 0.05]],
	},
	"wraith": {
		"level": 15, "family": "spirit", "name": "Wraith", "hp": 200, "min_hit": 12, "max_hit": 20, "armor": 4,
		"melee": 34, "evasion": 36, "move_delay": 7, "aggro": 7,
		"xp": 260, "gold": [20, 50], "hostile": true, "color": "9ad0e0", "casts": "chill",
		"drops": [["blue_potion", 0.3], ["warded_circlet", 0.1]],
	},
	"ghoul": {
		"level": 13, "family": "undead", "name": "Ghoul", "hp": 240, "min_hit": 15, "max_hit": 26, "armor": 4,
		"melee": 37, "evasion": 28, "move_delay": 8, "aggro": 6,
		"xp": 220, "gold": [12, 40], "hostile": true, "color": "6f8f6a",
		"drops": [["red_potion", 0.25], ["leather_armor", 0.1], ["wooden_shield", 0.1]],
	},
	"bone_knight": {
		"level": 20, "family": "undead", "boss": true, "name": "Bone Knight", "hp": 900, "min_hit": 26, "max_hit": 44, "armor": 8,
		"melee": 55, "evasion": 44, "move_delay": 9, "aggro": 7,
		"xp": 1500, "gold": [80, 160], "hostile": true, "color": "c9c2a3",
		"drops": [["chain_mail", 0.5], ["iron_sword", 0.5], ["blue_potion", 1.0]],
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
		"quests": ["wolves", "bandits", "crypt"],
		"idle": "Valemoor sleeps easier because of you.",
	},
	"smith": {
		"name": "Smith", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "crafter": true, "color": "5a5148",
		"quests": ["ore"],
		"idle": "The forge is yours.",
	},
	"banker": {
		"name": "Banker", "hp": 100, "min_hit": 1, "max_hit": 1, "armor": 0,
		"melee": 0, "evasion": 0, "move_delay": 0, "aggro": 0,
		"xp": 0, "gold": [0, 0], "hostile": false, "banker": true, "color": "7a4fb5",
	},
}

const BANK_STACKS := 40

const SLOTS: Array[String] = ["weapon", "shield", "helmet", "armor"]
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
##                   "forbidden" lists the classes that cannot use it,
##                   "level" is the character level needed to equip it,
##                   "magic_resist" removes that many percent of magic damage
##   weapons         "knuckles": the wearer fights unarmed (Brawling skill);
##                   "stab": a chance, by class, of a much harder blow;
##                   "bane": a family of creature it hits a quarter harder
##   weapons         "look" picks the sprite drawn in the hand (default: sword)
const ITEMS := {
	"red_potion": {"name": "Red potion", "heal": 35, "price": 20},
	"blue_potion": {"name": "Blue potion", "mana": 30, "price": 25},
	"rusty_sword": {"name": "Rusty sword", "slot": "weapon", "min_hit": 2, "max_hit": 3, "price": 40},
	"iron_sword": {"level": 4, "name": "Iron sword", "slot": "weapon", "min_hit": 4, "max_hit": 7, "melee": 5, "price": 160,
		"forbidden": ["mage"]},
	"oak_staff": {"look": "staff", "name": "Oak staff", "slot": "weapon", "min_hit": 1, "max_hit": 2, "spell_bonus": 15, "price": 140,
		"forbidden": ["gladiator", "warrior", "paladin", "rogue"]},
	"wooden_shield": {"name": "Wooden shield", "slot": "shield", "min_def": 1, "max_def": 2, "price": 70,
		"forbidden": ["mage"]},
	"leather_cap": {"name": "Leather cap", "slot": "helmet", "min_def": 1, "max_def": 3, "price": 35},
	"leather_armor": {"name": "Leather armor", "slot": "armor", "min_def": 1, "max_def": 3, "price": 90},
	"chain_mail": {"level": 6, "name": "Chain mail", "slot": "armor", "min_def": 3, "max_def": 6, "evasion": -5, "price": 260,
		"forbidden": ["mage", "rogue"]},
	"steel_sword": {"level": 10, "name": "Steel sword", "slot": "weapon", "min_hit": 6, "max_hit": 10, "melee": 8, "price": 420,
		"forbidden": ["mage", "cleric"]},
	"hatchet": {"name": "Hatchet", "price": 30},
	"pickaxe": {"name": "Pickaxe", "price": 30},
	"fishing_rod": {"name": "Fishing rod", "price": 30},
	"wood": {"name": "Wood", "price": 4},
	"iron_ore": {"name": "Iron ore", "price": 8},
	"raw_fish": {"name": "Fish", "heal": 12, "price": 6},
	# Ranged weapons need "ammo" in the bag; one piece is used per shot and
	# its own damage roll is added to the bow's.
	"short_bow": {"look": "bow", "name": "Short bow", "slot": "weapon", "min_hit": 2, "max_hit": 4, "ranged": true, "range": 6,
		"ammo": "arrow", "price": 90, "forbidden": ["gladiator", "mage"]},
	"long_bow": {"level": 6, "look": "bow", "name": "Long bow", "slot": "weapon", "min_hit": 4, "max_hit": 7, "ranged": true, "range": 8,
		"ammo": "arrow", "price": 280, "forbidden": ["gladiator", "mage", "cleric"]},
	"arrow": {"name": "Arrow", "min_hit": 1, "max_hit": 2, "price": 1, "bundle": 20, "no_sell": true},
	"dagger": {"stab": true, "look": "dagger", "name": "Dagger", "slot": "weapon", "min_hit": 2, "max_hit": 4, "melee": 8, "price": 70},
	"war_axe": {"level": 8, "look": "axe", "name": "War axe", "slot": "weapon", "min_hit": 5, "max_hit": 9, "price": 300,
		"forbidden": ["mage", "cleric", "hunter"]},
	"iron_helm": {"level": 5, "name": "Iron helm", "slot": "helmet", "min_def": 2, "max_def": 5, "price": 150,
		"forbidden": ["mage"]},
	"warded_circlet": {"level": 6, "name": "Warded circlet", "slot": "helmet", "min_def": 0, "max_def": 1, "magic_resist": 12, "price": 220},
	"tower_shield": {"level": 8, "name": "Tower shield", "slot": "shield", "min_def": 2, "max_def": 4, "evasion": -3, "price": 240,
		"forbidden": ["gladiator", "mage", "rogue", "hunter"]},
	"mage_robe": {"level": 4, "name": "Mage robe", "slot": "armor", "min_def": 1, "max_def": 2, "spell_bonus": 10, "magic_resist": 6,
		"price": 200, "forbidden": ["gladiator", "warrior", "paladin", "hunter"]},
	"plate_armor": {"level": 12, "name": "Plate armor", "slot": "armor", "min_def": 5, "max_def": 9, "evasion": -10, "price": 600,
		"forbidden": ["gladiator", "mage", "rogue", "hunter", "cleric"]},
	"blessed_mace": {"look": "axe", "name": "Blessed mace", "slot": "weapon", "min_hit": 3, "max_hit": 6, "bane": "undead",
		"level": 3, "price": 190, "forbidden": ["mage", "rogue", "hunter"]},
	"twin_blades": {"look": "dagger", "name": "Twin blades", "slot": "weapon", "min_hit": 4, "max_hit": 6, "melee": 6, "stab": true,
		"level": 5, "price": 230, "forbidden": ["mage", "cleric", "paladin", "hunter", "gladiator", "warrior"]},
	"leather_wraps": {"look": "knuckles", "knuckles": true, "name": "Leather wraps", "slot": "weapon", "min_hit": 1, "max_hit": 2,
		"price": 25},
	"iron_knuckles": {"look": "knuckles", "knuckles": true, "name": "Iron knuckles", "slot": "weapon", "min_hit": 3, "max_hit": 5,
		"level": 4, "price": 120},
	"spiked_knuckles": {"look": "knuckles", "knuckles": true, "name": "Spiked knuckles", "slot": "weapon", "min_hit": 3, "max_hit": 5,
		"melee": 4, "level": 8, "price": 280},
	"steel_cestus": {"look": "knuckles", "knuckles": true, "name": "Steel cestus", "slot": "weapon", "min_hit": 4, "max_hit": 7,
		"melee": 6, "level": 12, "price": 480},
	"hide": {"name": "Hide", "price": 6},
	"silk": {"name": "Spider silk", "price": 10},
}

## What the smith can forge: materials consumed and Smithing skill required.
const RECIPES := {
	"wooden_shield": {"needs": {"wood": 4}, "skill": 0},
	"iron_sword": {"needs": {"iron_ore": 4, "wood": 1}, "skill": 0},
	"chain_mail": {"needs": {"iron_ore": 8}, "skill": 5},
	"steel_sword": {"needs": {"iron_ore": 10, "wood": 2}, "skill": 10},
	"arrow": {"needs": {"wood": 1}, "skill": 0, "makes": 15},
	"leather_armor": {"needs": {"hide": 4}, "skill": 0},
	"short_bow": {"needs": {"wood": 5, "silk": 1}, "skill": 2},
	"dagger": {"needs": {"iron_ore": 2}, "skill": 2},
	"iron_helm": {"needs": {"iron_ore": 5}, "skill": 4},
	"long_bow": {"needs": {"wood": 8, "silk": 3}, "skill": 8},
	"war_axe": {"needs": {"iron_ore": 7, "wood": 2}, "skill": 8},
	"tower_shield": {"needs": {"iron_ore": 6, "wood": 4}, "skill": 10},
	"plate_armor": {"needs": {"iron_ore": 14, "hide": 2}, "skill": 15},
	"iron_knuckles": {"needs": {"iron_ore": 3}, "skill": 3},
	"spiked_knuckles": {"needs": {"iron_ore": 4, "hide": 1}, "skill": 6},
	"steel_cestus": {"needs": {"iron_ore": 8, "hide": 2}, "skill": 12},
}

## kind "kill": slay `count` creatures of template `target`.
## kind "fetch": hand over `count` of item `target`.
const QUESTS := {
	"wolves": {
		"name": "Thin the pack", "kind": "kill", "target": "wolf", "count": 5,
		"offer": "Wolves are taking our sheep. Kill five of them and I will pay you.",
		"remind": "The wolves are still out there.",
		"done": "That will keep the flocks safe. Here is your pay.",
		"xp": 60, "gold": 40,
	},
	"bandits": {
		"name": "Road tax", "kind": "kill", "target": "bandit", "count": 4,
		"offer": "Bandits hold the roads further out. Deal with four of them.",
		"remind": "The roads are not safe yet.",
		"done": "Travellers will thank you. Take this shield.",
		"xp": 150, "gold": 80, "item": "wooden_shield",
	},
	"crypt": {
		"name": "What sleeps below", "kind": "kill", "target": "bone_knight", "count": 1,
		"offer": "Something stirs in the crypt outside Thornhold, the town to the north. Find the Bone Knight and end it.",
		"remind": "The Bone Knight still walks the crypt.",
		"done": "You have done what a company of soldiers could not.",
		"xp": 500, "gold": 300,
	},
	"ore": {
		"name": "Feed the forge", "kind": "fetch", "target": "iron_ore", "count": 4,
		"offer": "Take this pickaxe. Bring me four lumps of iron ore and you may use my forge.",
		"remind": "I still need that ore. Look for the speckled rocks in the wilds.",
		"done": "Good ore. The forge is yours whenever you like.",
		"xp": 120, "gold": 60, "gives": "pickaxe",
	},
}

## What the merchant sells.
const SHOP: Array[String] = [
	"red_potion", "blue_potion", "arrow", "hatchet", "pickaxe", "fishing_rod", "dagger", "iron_knuckles", "short_bow",
	"iron_sword", "blessed_mace", "twin_blades", "oak_staff", "mage_robe", "warded_circlet",
	"wooden_shield", "leather_cap", "leather_armor", "chain_mail",
]

## A spell with "range" is an attack; one with "heal_min" heals the caster.
const SPELLS := {
	"spark": {"name": "Spark", "mana": 12, "min": 12, "max": 20, "range": 7, "cooldown": 20},
	"mend": {"name": "Mend", "mana": 15, "heal_min": 22, "heal_max": 34, "cooldown": 30},
	"firebolt": {"name": "Firebolt", "mana": 22, "min": 22, "max": 36, "range": 7, "cooldown": 26, "level": 3},
	"greater_mend": {"name": "Greater Mend", "mana": 30, "heal_min": 50, "heal_max": 75, "cooldown": 40, "level": 4},
	# Used by creatures (see "casts" in NPCS). "physical" ones are stopped by
	# armor; the others by the Resistance skill and warded gear.
	"hex": {"name": "Hex", "mana": 0, "min": 14, "max": 24, "range": 6, "cooldown": 40},
	"chill": {"name": "Chill", "mana": 0, "min": 22, "max": 36, "range": 6, "cooldown": 45},
	"arrow_shot": {"name": "Arrow", "mana": 0, "min": 10, "max": 16, "range": 7, "cooldown": 40, "physical": true},
}

## Bestiary: kills of one kind of creature needed for each rank, and the gold
## paid once on reaching it, per level of the creature.
const BESTIARY_TIERS := [[5, "Bronze", 5], [20, "Silver", 20], [60, "Gold", 60]]
## One-time feats against each kind of creature. Each pays its experience again.
const FEAT_FAST_TICKS := 240
const FEAT_SPREE_KILLS := 5
const FEAT_SPREE_TICKS := 3600
const FEATS := {"fast": "killed in twelve seconds", "clean": "killed without being hurt", "spree": "five killed in three minutes"}
const STAB_MULTIPLIER := 1.6
const BANE_MULTIPLIER := 1.25

## Status effects. Each blocks some actions while it lasts.
const EFFECTS := {
	"paralysed": {"name": "Paralysed", "blocks": ["move", "attack", "cast", "shoot", "gather"]},
	"steadied": {"name": "Steadied", "blocks": []},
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
}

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
const CLASSES := {
	"wanderer": {
		"mods": {"attack": 0.85, "damage": 0.85, "evasion": 0.9, "shield": 0.7, "ranged": 0.85},
		"name": "Wanderer", "about": "Balanced. Handy with a blade and knows a little magic.",
		"hp": 100, "mana": 60, "min_hit": 1, "max_hit": 3, "armor": 1,
		"move_delay": 4,
		"hp_gain": 10, "mana_gain": 5, "spells": ["spark", "mend"],
		"inventory": {"red_potion": 3, "blue_potion": 2},
		"equipment": {"weapon": "rusty_sword"}, "color": "3f7fd9",
	},
	"warrior": {
		"mods": {"attack": 1.0, "damage": 1.1, "evasion": 1.0, "shield": 1.0, "ranged": 0.8},
		"name": "Warrior", "about": "Tough and hard-hitting. No magic at all.",
		"hp": 140, "mana": 0, "min_hit": 2, "max_hit": 4, "armor": 2,
		"move_delay": 4,
		"hp_gain": 16, "mana_gain": 0, "spells": [],
		"inventory": {"red_potion": 5},
		"equipment": {"weapon": "rusty_sword", "helmet": "leather_cap", "armor": "leather_armor", "shield": "wooden_shield"}, "color": "b5402f",
	},
	"mage": {
		"mods": {"attack": 0.5, "damage": 0.6, "evasion": 0.5, "shield": 0.3, "ranged": 0.5},
		"name": "Mage", "about": "Fragile, with strong ranged spells. Learns Firebolt at level 3.",
		"hp": 70, "mana": 110, "min_hit": 1, "max_hit": 2, "armor": 0,
		"move_delay": 4,
		"hp_gain": 6, "mana_gain": 12, "spells": ["spark", "mend", "firebolt"],
		"inventory": {"red_potion": 2, "blue_potion": 5},
		"equipment": {"weapon": "oak_staff"}, "color": "5b4fd0",
	},
	"rogue": {
		"mods": {"attack": 1.0, "damage": 0.95, "evasion": 1.2, "shield": 0.5, "ranged": 0.9, "stab": 0.3},
		"name": "Rogue", "about": "Fast and hard to hit. Can mend wounds but not attack with magic.",
		"hp": 90, "mana": 40, "min_hit": 1, "max_hit": 3, "armor": 1,
		"move_delay": 3,
		"hp_gain": 9, "mana_gain": 4, "spells": ["mend"],
		"inventory": {"red_potion": 4, "blue_potion": 1},
		"equipment": {"weapon": "rusty_sword"}, "color": "3c8f5a",
	},
	"cleric": {
		"mods": {"attack": 0.75, "damage": 0.75, "evasion": 0.8, "shield": 0.85, "ranged": 0.6},
		"name": "Cleric", "about": "A healer who can hold a line. Learns Greater Mend at level 4.",
		"hp": 90, "mana": 80, "min_hit": 1, "max_hit": 3, "armor": 1,
		"move_delay": 4,
		"hp_gain": 9, "mana_gain": 9, "spells": ["spark", "mend", "greater_mend"],
		"inventory": {"red_potion": 2, "blue_potion": 3},
		"equipment": {"weapon": "rusty_sword", "shield": "wooden_shield"}, "color": "d8d2b0",
	},
	"paladin": {
		"mods": {"attack": 0.9, "damage": 0.95, "evasion": 0.85, "shield": 1.0, "ranged": 0.6},
		"name": "Paladin", "about": "A sturdy fighter with a little healing magic.",
		"hp": 115, "mana": 30, "min_hit": 2, "max_hit": 4, "armor": 1,
		"move_delay": 4,
		"hp_gain": 12, "mana_gain": 4, "spells": ["mend"],
		"inventory": {"red_potion": 4, "blue_potion": 1},
		"equipment": {"weapon": "rusty_sword", "shield": "wooden_shield"}, "color": "c9b458",
	},
	"hunter": {
		"mods": {"attack": 0.8, "damage": 0.85, "evasion": 0.95, "shield": 0.6, "ranged": 1.15},
		"name": "Hunter", "about": "Deadly with a bow from a distance. No magic.",
		"hp": 95, "mana": 0, "min_hit": 1, "max_hit": 3, "armor": 0,
		"move_delay": 4,
		"hp_gain": 9, "mana_gain": 0, "spells": [],
		"inventory": {"red_potion": 3, "arrow": 80, "dagger": 1},
		"equipment": {"weapon": "short_bow"}, "color": "6b8f3a",
	},
	"gladiator": {
		"mods": {"attack": 0.9, "damage": 0.9, "evasion": 0.95, "shield": 0.4, "ranged": 0.7, "unarmed": 1.0},
		"paralyse": true, "fist": [1, 2, 0.1, 0.2],
		"name": "Gladiator", "about": "Fights with bare fists and knuckles, faster than anyone. Its blows can leave a creature paralysed.",
		"hp": 105, "mana": 0, "min_hit": 2, "max_hit": 4, "armor": 0, "attack_delay": 12,
		"move_delay": 4,
		"hp_gain": 10, "mana_gain": 0, "spells": [],
		"inventory": {"red_potion": 4},
		"equipment": {"weapon": "leather_wraps", "armor": "leather_armor"}, "color": "b87a3a",
	},
}

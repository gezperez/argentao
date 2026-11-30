extends RefCounted
## One actor in the world: the player or a creature.

var id := 0
var kind := "npc"
var template := ""
var class_id := "wanderer"
var race_id := "human"
## attribute name -> value (players only)
var attrs := {}
## Name of the map the entity is on.
var zone := ""
var display_name := ""
var color := "ffffff"

var pos := Vector2i.ZERO
var prev_pos := Vector2i.ZERO
var heading := Vector2i(0, 1)
var home := Vector2i.ZERO
var moved_tick := -1000

var hostile := false
var vendor := false
var banker := false
var crafter := false
var alive := true
var respawn_in := 0

var level := 1
var xp := 0
var gold := 0
var max_hp := 1
var hp := 1
var max_mana := 0
var mana := 0
var max_sta := 0
var sta := 0
var min_hit := 1
var max_hit := 1
var armor := 0
var hp_gain := 10
var mana_gain := 5
var skills := {"melee": 0, "evasion": 0, "magic": 0}
var inventory := {}
## slot name -> item id
var equipment := {}
## Items and gold kept in the town vault. They are safe from death.
var bank := {}
var bank_gold := 0
## quest id -> {"state": "active" | "done", "progress": int}
var quests := {}

var move_delay := 6
var move_cd := 0
var attack_cd := 0
var cast_cd := 0
var item_cd := 0

var aggro_range := 0
var xp_reward := 0
var gold_min := 0
var gold_max := 0


func to_dict() -> Dictionary:
	return {
		"display_name": display_name, "class_id": class_id, "zone": zone,
		"race_id": race_id, "attrs": attrs.duplicate(), "max_sta": max_sta, "sta": sta,
		"hp_gain": hp_gain, "mana_gain": mana_gain,
		"pos": [pos.x, pos.y],
		"level": level, "xp": xp, "gold": gold,
		"max_hp": max_hp, "hp": hp, "max_mana": max_mana, "mana": mana,
		"min_hit": min_hit, "max_hit": max_hit, "armor": armor,
		"skills": skills.duplicate(), "inventory": inventory.duplicate(),
		"equipment": equipment.duplicate(),
		"bank": bank.duplicate(), "bank_gold": bank_gold,
		"quests": quests.duplicate(true),
	}


## Accepts data that went through JSON, where every number is a float.
func from_dict(d: Dictionary) -> void:
	display_name = str(d.get("display_name", display_name))
	class_id = str(d.get("class_id", class_id))
	zone = str(d.get("zone", zone))
	hp_gain = int(d.get("hp_gain", hp_gain))
	mana_gain = int(d.get("mana_gain", mana_gain))
	var p = d.get("pos", [pos.x, pos.y])
	pos = Vector2i(int(p[0]), int(p[1]))
	prev_pos = pos
	level = int(d.get("level", level))
	xp = int(d.get("xp", xp))
	gold = int(d.get("gold", gold))
	max_hp = int(d.get("max_hp", max_hp))
	hp = int(d.get("hp", hp))
	max_mana = int(d.get("max_mana", max_mana))
	mana = int(d.get("mana", mana))
	min_hit = int(d.get("min_hit", min_hit))
	max_hit = int(d.get("max_hit", max_hit))
	armor = int(d.get("armor", armor))
	var s = d.get("skills", {})
	for key in s:
		skills[str(key)] = int(s[key])
	inventory = {}
	var inv = d.get("inventory", {})
	for key in inv:
		inventory[str(key)] = int(inv[key])
	equipment = {}
	var eq = d.get("equipment", {})
	for key in eq:
		equipment[str(key)] = str(eq[key])
	bank = {}
	var vault = d.get("bank", {})
	for key in vault:
		bank[str(key)] = int(vault[key])
	bank_gold = int(d.get("bank_gold", 0))
	quests = {}
	var log = d.get("quests", {})
	for key in log:
		quests[str(key)] = {"state": str(log[key]["state"]), "progress": int(log[key]["progress"])}
	race_id = str(d.get("race_id", race_id))
	var saved_attrs = d.get("attrs", {})
	for key in saved_attrs:
		attrs[str(key)] = int(saved_attrs[key])
	max_sta = int(d.get("max_sta", max_sta))
	sta = int(d.get("sta", max_sta))

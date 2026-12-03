extends RefCounted
## The outline's duel table (docs/SPEED.md S7), loaded from content/. GENERATED
## by tools/build_outline.sh (content/outline.json, content/outline_meta.json):
## do not edit; build again when combat changes.
## Per "class|band start|creature": [mean ticks, spread, mean health share
## lost, spread, mean red potions drunk, chance the adventurer dies].

const Content = preload("res://sim/content.gd")

static var _meta: Dictionary = Content.table("outline_meta")
## The MD5 of the rules the table was built from (rules_hash).
static var HASH: String = str(_meta["hash"])
static var BAND: int = int(_meta["band"])
static var DUELS: int = int(_meta["duels"])
static var T: Dictionary = Content.table("outline", true)


## The MD5 of the rules the table depends on: the game's tables and combat.gd.
static func rules_hash() -> String:
	var text := FileAccess.get_file_as_string("res://sim/combat.gd")
	var names: Array = []
	for f in DirAccess.get_files_at("res://content"):
		if f.ends_with(".json") and not f.begins_with("outline"):
			names.append(f)
	names.sort()
	for f in names:
		text += FileAccess.get_file_as_string("res://content/" + f)
	return text.md5_text()

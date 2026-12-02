extends SceneTree
## Builds the outline's duel table (docs/SPEED.md S7, point 4): for each
## class, each level band of BAND levels and each creature of fitting level
## (as Senses.look picks prey), DUELS real duels: a real adventurer made by
## spawn_adventurer (its own AI, potions and spells decide) against one
## creature, in an open field. Per entry: the fight's length in ticks (mean,
## spread), the health lost as a share of its maximum (mean, spread), the
## red potions drunk (mean) and the chance it dies.
##
##   tools/build_outline.sh          four shards at once, then the merge
##   OUTLINE_SHARD=0 OUTLINE_SHARDS=4 godot --headless --path . --script res://tools/build_outline.gd
##   OUTLINE_MERGE=1 godot --headless --path . --script res://tools/build_outline.gd
##
## Writes sim/outline_table.gd (the merge) with HASH, the MD5 of sim/data.gd
## and sim/combat.gd: test_outline_table fails when they changed since.

const Data = preload("res://sim/data.gd")
const World = preload("res://sim/world.gd")
const GameMap = preload("res://sim/game_map.gd")
const Base = preload("res://tests/base.gd")

const BAND := 5
const DUELS := 200
const LONGEST := 3000
const PART := "user://outline_part_%d.json"


func _init() -> void:
	if OS.get_environment("OUTLINE_MERGE") != "":
		_merge()
		quit()
		return
	var shard: int = int(OS.get_environment("OUTLINE_SHARD"))
	var shards: int = maxi(1, int(OS.get_environment("OUTLINE_SHARDS")))
	var base = Base.new()
	var out := {}
	var n := 0
	for key in entries():
		n += 1
		if n % shards != shard:
			continue
		var parts: PackedStringArray = key.split("|")
		out[key] = _duels(base, parts[0], int(parts[1]) + BAND / 2, parts[2])
	var f := FileAccess.open(PART % shard, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("shard %d of %d: %d entries" % [shard, shards, out.size()])
	quit()


## "class|band start|creature" for every entry, in a fixed order.
static func entries() -> Array:
	var creatures: Array = []
	var top := 0
	for t in Data.NPCS:
		var c: Dictionary = Data.NPCS[t]
		if c.get("hostile", false) and str(c.get("side", "")) == "" and int(c.get("level", 0)) > 0 and int(c.get("move_delay", 0)) > 0:
			creatures.append(t)
			top = maxi(top, int(c["level"]))
	var keys: Array = []
	for cls in Data.CLASSES:
		for band in range(1, top + 3, BAND):
			var mid: int = band + BAND / 2
			for t in creatures:
				var lv: int = int(Data.NPCS[t]["level"])
				# Prey (up to 2 above), and aggressive creatures that come at
				# an adventurer up to Outline.AGGRESSIVE_ABOVE above it: up to
				# 6 above the band's middle covers its whole band.
				var reach: int = mid + (6 if int(Data.NPCS[t].get("aggro", 0)) > 0 else 2)
				if lv <= reach and lv >= mid - 8:
					keys.append("%s|%d|%s" % [cls, band, t])
	return keys


## DUELS duels of a `cls` adventurer of `level` against `template`:
## [mean ticks, spread, mean health share lost, spread, mean potions, death chance].
func _duels(base, cls: String, level: int, template: String) -> Array:
	var ticks: Array[float] = []
	var lost: Array[float] = []
	var potions := 0.0
	var deaths := 0
	var count: int = int(OS.get_environment("OUTLINE_DUELS")) if OS.get_environment("OUTLINE_DUELS") != "" else DUELS
	for i in range(count):
		var w = World.new(1000 + i, _field())
		w.spawn_player(Vector2i(1, 1))
		w.occupancy.erase(w.player.pos)
		w.entities.erase(w.player.id)
		var a = base.adventurer_at(w, Vector2i(10, 12), cls, level, "concord", {"sociable": 0.0, "bold": 1.0})
		var c = w.spawn_npc(template, Vector2i(13, 12))
		if a == null or c == null:
			continue
		var red0: int = int(a.inventory.get("red_potion", 0))
		var t := 0
		while t < LONGEST and a.alive and c.alive:
			w.step()
			t += 1
		if a.alive and c.alive:
			continue
		ticks.append(t)
		if a.alive:
			lost.append(float(a.max_hp - a.hp) / float(maxi(1, a.max_hp)))
			potions += maxi(0, red0 - int(a.inventory.get("red_potion", 0)))
		else:
			deaths += 1
	var n: int = ticks.size()
	if n == 0:
		return [600.0, 0.0, 1.0, 0.0, 0.0, 1.0]
	var won: int = maxi(1, lost.size())
	return [_mean(ticks), _spread(ticks), _mean(lost), _spread(lost), potions / won, float(deaths) / n]


static func _field():
	var m = GameMap.new(24, 24)
	m.spawn = Vector2i(2, 2)
	return m


static func _mean(xs: Array[float]) -> float:
	if xs.is_empty():
		return 0.0
	var s := 0.0
	for x in xs:
		s += x
	return s / xs.size()


static func _spread(xs: Array[float]) -> float:
	if xs.size() < 2:
		return 0.0
	var m: float = _mean(xs)
	var s := 0.0
	for x in xs:
		s += (x - m) * (x - m)
	return sqrt(s / (xs.size() - 1))


## The MD5 of sim/data.gd and sim/combat.gd together.
static func rules_hash() -> String:
	return (FileAccess.get_file_as_string("res://sim/data.gd") + FileAccess.get_file_as_string("res://sim/combat.gd")).md5_text()


func _merge() -> void:
	var all := {}
	var i := 0
	while FileAccess.file_exists(PART % i):
		var part = JSON.parse_string(FileAccess.get_file_as_string(PART % i))
		for k in part:
			all[k] = part[k]
		i += 1
	var keys: Array = all.keys()
	keys.sort()
	var lines: PackedStringArray = []
	lines.append("extends RefCounted")
	lines.append("## The outline's duel table (docs/SPEED.md S7). GENERATED by")
	lines.append("## tools/build_outline.sh: do not edit; build again when combat changes.")
	lines.append("## Per \"class|band start|creature\": [mean ticks, spread, mean health share")
	lines.append("## lost, spread, mean red potions drunk, chance the adventurer dies].")
	lines.append("")
	lines.append("const HASH := \"%s\"" % rules_hash())
	lines.append("const BAND := %d" % BAND)
	lines.append("const DUELS := %d" % DUELS)
	lines.append("const T := {")
	for k in keys:
		var v: Array = all[k]
		lines.append("\t\"%s\": [%.1f, %.1f, %.3f, %.3f, %.2f, %.3f]," % [k, v[0], v[1], v[2], v[3], v[4], v[5]])
	lines.append("}")
	var f := FileAccess.open("res://sim/outline_table.gd", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("merged %d parts, %d entries into sim/outline_table.gd" % [i, keys.size()])

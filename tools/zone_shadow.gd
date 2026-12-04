extends SceneTree
## The zone shadow (docs/ENGINE.md E7a): a small creature-only scene runs in GDScript; the save at tick WARM goes to the C++ zone
## step (engine/build/zone_shadow), which runs the same ticks over its own rows; the two dumps of the creature zone are compared.
## The proof of E7 from here on: dump equality, not recorded answers.
##   SCENE   creatures (default): wolves, rats and deer wandering in a zone nobody is near; tier 0.
##           far: the same zone two exits from the player (tier 1: its step comes every FAR_EVERY ticks).
##   SLEEP   0: creatures never fall asleep, so they all wander (default 1).
##   WARM    ticks run before the save (default 60). TICKS ticks compared (default 400). SEED (default 5).
##   OUT     the folder for the files (default /tmp/zone_shadow). Prints "zone shadow: same" or the first lines that differ.
##   godot --headless --path . --script res://tools/zone_shadow.gd

const World = preload("res://sim/world.gd")
const GameMap = preload("res://sim/game_map.gd")
const Dump = preload("res://sim/dump.gd")
const Tiles = preload("res://sim/tiles.gd")


func _env(name: String, fallback: String) -> String:
	return OS.get_environment(name) if OS.get_environment(name) != "" else fallback


func _init() -> void:
	var scene: String = _env("SCENE", "creatures")
	var warm: int = int(_env("WARM", "3"))
	var ticks: int = int(_env("TICKS", "400"))
	var out: String = _env("OUT", "/tmp/zone_shadow")
	DirAccess.make_dir_recursive_absolute(out)
	var home = GameMap.new(12, 12)
	home.name = "z0"
	home.spawn = Vector2i(2, 2)
	var w = World.new(int(_env("SEED", "5")), home)
	w.spawn_player(Vector2i(2, 2), "warrior")
	var field = GameMap.new(36, 28)
	field.name = "z1"
	field.spawn = Vector2i(2, 2)
	# Some trees and a pond, so bodies meet walls.
	for i in range(40):
		field.set_tile(Vector2i(6 + (i * 7) % 24, 4 + (i * 11) % 20), Tiles.TREE)
	for y in range(10, 14):
		for x in range(14, 20):
			field.set_tile(Vector2i(x, y), Tiles.WATER)
	if scene == "far":
		var hop = GameMap.new(8, 8)
		hop.name = "hop"
		hop.spawn = Vector2i(2, 2)
		home.exits[Vector2i(10, 10)] = {"to": "hop", "at": hop.spawn, "kind": "gate"}
		hop.exits[Vector2i(1, 1)] = {"to": "z0", "at": home.spawn, "kind": "gate"}
		hop.exits[Vector2i(6, 6)] = {"to": "z1", "at": field.spawn, "kind": "gate"}
		field.exits[Vector2i(1, 1)] = {"to": "hop", "at": hop.spawn, "kind": "gate"}
		w.add_zone(hop)
	else:
		home.exits[Vector2i(10, 10)] = {"to": "z1", "at": field.spawn, "kind": "gate"}
		field.exits[Vector2i(1, 1)] = {"to": "z0", "at": home.spawn, "kind": "gate"}
	w.add_zone(field)
	w._use_zone("z1")
	var kinds: Array = ["wolf", "rat", "boar", "skeleton", "spider", "bandit", "beetle"]
	for i in range(30):
		var at: Vector2i = w._free_near(Vector2i(8 + (i * 5) % 22, 6 + (i * 3) % 16))
		if at.x >= 0:
			var e = w.spawn_npc(kinds[i % kinds.size()], at)
			# Hurt ones stay awake (a creature rests only at full health) and mend as the zone steps.
			if e != null and i % 5 == 0:
				e.hp = maxi(1, e.max_hp / 3)
	w._use_zone("z0")
	w.sleeping = _env("SLEEP", "1") == "1"
	for i in range(warm):
		w.events.clear()
		w.step()
	var save: Dictionary = w.save_state()
	var s := FileAccess.open(out + "/save.json", FileAccess.WRITE)
	s.store_string(JSON.stringify(save, "", false))
	s.close()
	var z: Dictionary = w.zones["z1"]
	var spec := FileAccess.open(out + "/spec.txt", FileAccess.WRITE)
	spec.store_line("zone z1")
	spec.store_line("size %d %d" % [field.width, field.height])
	spec.store_line("flags %s" % field.native_flags().hex_encode())
	spec.store_line("tier %d" % int(z.get("tier", 0)))
	spec.store_line("quiet %d" % (1 if int(z.get("watchers", 0)) == 0 else 0))
	spec.store_line("sleeping %d" % (1 if w.sleeping else 0))
	var ran := PackedStringArray()
	for i in range(ticks):
		w.events.clear()
		var before: int = int(z.get("steps", -1))
		w.step()
		if int(w.zones["z1"].get("steps", -1)) != before:
			ran.append(str(w.tick))
	spec.store_line("run %s" % " ".join(ran))
	spec.close()
	var lines := PackedStringArray()
	for line in Dump.tick_lines(w):
		if line.begins_with("zone z1 ") or line.contains(" z1 ") and line.begins_with("body "):
			lines.append(line)
	var d := FileAccess.open(out + "/gd_dump.txt", FileAccess.WRITE)
	d.store_string("\n".join(lines) + "\n")
	d.close()
	print("zone shadow: scene %s, saved at tick %d, %d ticks (the zone ran %d times, tier %d), %d lines" % [scene, w.tick - ticks, ticks, ran.size(), int(z.get("tier", 0)), lines.size()])
	quit()

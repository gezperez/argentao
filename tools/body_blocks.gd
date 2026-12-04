extends SceneTree
## The proof of the native body block (docs/SCALE.md 14, engine/src/body_block.cpp): the bench world (as tools/save_dump.gd builds it)
## is saved, engine/build/body_blocks makes the v2 block of every body from the C++ rows, and each block is read back and compared with
## what GDScript shows of the same body (LocalLink._body, to_sparse, without relations). Prints, per field, how many bodies differ.
##   TICKS (300) the ticks run before the save.   godot --headless --path . --script res://tools/body_blocks.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Wire = preload("res://sim/link/wire.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const Body = preload("res://sim/link/body.gd")
const LocalLink = preload("res://sim/link/local_link.gd")


func _init() -> void:
	var ticks: int = int(OS.get_environment("TICKS")) if OS.get_environment("TICKS") != "" else 300
	var index = JSON.parse_string(FileAccess.get_file_as_string("res://maps/world.json"))
	var first = MapLoader.load_file("res://maps/%s.json" % index["start"])
	var w = World.new(7, first)
	w.sessions = true
	w.online_peak = 600
	w.hour = 20.0
	w.spawn_player(first.spawn, "warrior")
	w.populate()
	for name in index["maps"]:
		if name != index["start"]:
			w.add_zone(MapLoader.load_file("res://maps/%s.json" % name))
	w.start_sessions()
	for i in range(ticks):
		w.events.clear()
		w.step()
	# Rarer fields (as save_dump.gd): reputation, a gate opening, a readied blow, an effect, on three adventurers.
	var given := 0
	for id in w.entities:
		var c = w.entities[id]
		if c.kind == "adventurer" and given < 3:
			c.reputation = {"concord": 40 - given * 30, "host": -20 + given}
			c.gate_at = w.tick + 25 + given
			if given > 0:
				c.next_blow = {"what": "pierce", "left": 2, "until": w.tick + 40, "ticks": 6}
			c.effects["poison"] = w.tick + 30 + given
			given += 1
	var path := "/tmp/body_blocks_save.json"
	var s := FileAccess.open(path, FileAccess.WRITE)
	s.store_string(JSON.stringify(w.save_state(), "", false))
	s.close()
	var out := []
	var code := OS.execute("engine/build/body_blocks", [ProjectSettings.globalize_path("res://"), path], out, true)
	if code != 0:
		print("body_blocks failed: ", code, " ", out)
		quit(1)
		return
	var link = LocalLink.new(w, w.player.id)
	var skip := {"prev_pos": true, "moved_tick": true}
	var bad := {}
	var shown := {}
	var n := 0
	var bodies := 0
	var seen := {}
	for line in str(out[0]).split("\n", false):
		var parts: PackedStringArray = line.split(" ")
		if parts.size() != 3:
			continue
		var id := int(parts[1])
		var e = w.entities.get(id)
		if e == null:
			continue
		var got: Dictionary = Wire2.read_block(parts[2].hex_decode())
		var wb = link._body(e, false)
		wb.townsfolk = w.is_townsfolk(e)  # LocalLink._build sets it after _body
		var want: Dictionary = Wire2.plain(Wire.to_sparse(wb, Body))
		bodies += 1
		for f in want:
			seen[f] = int(seen.get(f, 0)) + 1
		var fields := {}
		for f in got:
			fields[f] = true
		for f in want:
			fields[f] = true
		var ok := true
		for f in fields:
			if skip.has(f):
				continue
			if got.get(f) != want.get(f):
				ok = false
				bad[f] = int(bad.get(f, 0)) + 1
				if not shown.has(f):
					shown[f] = "id %d (%s): native %s, gdscript %s" % [id, e.kind, var_to_str(got.get(f)).replace("\n", " "), var_to_str(want.get(f)).replace("\n", " ")]
		if ok:
			n += 1
	print("body blocks: %d bodies, %d equal (prev_pos and moved_tick are not restored by the loader and are skipped)" % [bodies, n])
	var cover := []
	for f in Wire2.fields():
		if seen.has(f):
			cover.append("%s %d" % [f, seen[f]])
	print("  fields shown: ", ", ".join(cover))
	for f in bad:
		print("  differs: %s x%d   e.g. %s" % [f, bad[f], shown[f]])
	quit(0)

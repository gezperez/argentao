extends SceneTree
## The proof of the native section builder (docs/SCALE.md 15, engine/src/snapshot.cpp): the bench world is saved at several moments;
## for each the bodies the player is shown (the interest box on) go to engine/build/snapshot_check, which builds the section against
## the one before; GDScript applies each with Wire2.apply and compares with the bodies it showed. Fields the loader does not restore
## (prev_pos, moved_tick) are skipped.   godot --headless --path . --script res://tools/section_check.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Wire = preload("res://sim/link/wire.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const LocalLink = preload("res://sim/link/local_link.gd")

const STEPS := 6
const GAP := 7


func _init() -> void:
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
	for i in range(300):
		w.events.clear()
		w.step()
	var link = LocalLink.new(w, w.player.id)
	link.interest_in = Vector2i(20, 15)
	link.interest_out = Vector2i(24, 18)
	var args := [ProjectSettings.globalize_path("res://")]
	var shown: Array = []
	for step in STEPS:
		# The viewer walks on every other step: bodies enter and leave the box.
		if step % 2 == 1:
			w.player.pos += Vector2i(9 if step % 4 == 1 else -9, 0)
		for t in GAP:
			w.events.clear()
			w.step()
			link.invalidate()
			var cache := {}
			var st: Dictionary = Wire.snapshot_to_state(link.wire_snapshot(cache))
			if t == GAP - 1:
				var bodies: Dictionary = st["bodies"].duplicate()
				bodies.erase(w.player.id)
				# Relation flags that change between steps (not the world's own: a mechanism check).
				if step in [2, 3] and not bodies.is_empty():
					var first_id: int = bodies.keys()[0]
					var sp: Dictionary = bodies[first_id].duplicate()
					sp["friend"] = true
					if step == 3:
						sp["enemy"] = true
					bodies[first_id] = sp
				shown.append(bodies)
				var vis := FileAccess.open("/tmp/section_vis%d.txt" % step, FileAccess.WRITE)
				for id in bodies:
					vis.store_line("%s %d %d" % [w.map.name, id, Wire2.flags_of(bodies[id])])
				vis.close()
				var s := FileAccess.open("/tmp/section_save%d.json" % step, FileAccess.WRITE)
				s.store_string(JSON.stringify(w.save_state(), "", false))
				s.close()
				args.append("/tmp/section_save%d.json" % step)
				args.append("/tmp/section_vis%d.txt" % step)
	var out := []
	var code := OS.execute("engine/build/snapshot_check", args, out, true)
	if code != 0:
		print("snapshot_check failed: ", code, " ", out)
		quit(1)
		return
	var lines: PackedStringArray = str(out[0]).split("\n", false)
	var skip := ["prev_pos", "moved_tick"]
	var mine := {}
	var bad := 0
	var added := 0
	var removed := 0
	var bytes := 0
	for step in STEPS:
		var sec: PackedByteArray = lines[step].hex_decode()
		bytes += sec.size()
		var before := mine.size()
		var gone := 0
		for id in mine:
			if not shown[step].has(id):
				gone += 1
		print("  step %d: %d shown, %d removed, section %d bytes" % [step, shown[step].size(), gone, sec.size()])
		if not Wire2.apply(sec, mine):
			print("step %d: the section does not apply" % step)
			bad += 1
			continue
		for id in shown[step]:
			if not mine.has(id):
				bad += 1
				continue
			var want: Dictionary = shown[step][id].duplicate()
			var got: Dictionary = mine[id].duplicate()
			for f in skip:
				want.erase(f)
				got.erase(f)
			if want != got:
				bad += 1
				if bad < 4:
					print("step %d id %d differs: want %s got %s" % [step, id, var_to_str(want).replace("\n", " "), var_to_str(got).replace("\n", " ")])
		for id in mine.keys():
			if not shown[step].has(id):
				bad += 1
		added += mine.size() - before
	print("section check: %d steps, %d bytes in all, %s" % [STEPS, bytes, "all equal" if bad == 0 else "%d DIFFER" % bad])
	quit(0)

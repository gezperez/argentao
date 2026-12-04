extends SceneTree
## The proof of the native section builder (docs/SCALE.md 15, engine/src/snapshot.cpp): the bench world is saved at several moments;
## for each the bodies the player is shown (the interest box on) go to engine/build/snapshot_check, which builds the section against
## the one before; GDScript applies each with Wire2.apply and compares with the bodies it showed. Fields the loader does not restore
## (prev_pos, moved_tick) are skipped.   godot --headless --path . --script res://tools/section_check.gd

const World = preload("res://sim/world.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const Wire = preload("res://sim/link/wire.gd")
const Wire2 = preload("res://sim/link/wire2.gd")
const Group = preload("res://sim/ai/group.gd")
const LocalLink = preload("res://sim/link/local_link.gd")

const STEPS := 16
const GAP := 1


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
	# Cases the box alone does not cover: a hidden body, a ghost, a teammate far away, an enemy-side adventurer.
	var picked := 0
	var mate = null
	for id in w.entities:
		var c = w.entities[id]
		if c == w.player or c.kind != "adventurer":
			continue
		match picked:
			0: c.hidden = true
			1: c.ghost = true
			2: mate = c
			3: c.side = "host"
		picked += 1
	if mate != null:
		Group.form(w, w.player, mate)
		mate.pos += Vector2i(40, 0)  # far outside the box: only the team brings it in
	var link = LocalLink.new(w, w.player.id)
	link.interest_in = Vector2i(20, 15)
	link.interest_out = Vector2i(24, 18)
	var args := [ProjectSettings.globalize_path("res://"), str(w.player.id)]
	var shown: Array = []
	for step in STEPS:
		# The viewer walks every third step: bodies enter and leave the box.
		if step % 3 == 2:
			w.player.pos += Vector2i(9 if step % 6 == 2 else -9, 0)
		w.events.clear()
		w.step()
		link.invalidate()
		var st: Dictionary = Wire.snapshot_to_state(link.wire_snapshot({}))
		var bodies: Dictionary = st["bodies"].duplicate()
		# The viewer's own body, private part included, is made here and goes in as a block.
		var own: Dictionary = bodies[w.player.id]
		var oh := FileAccess.open("/tmp/section_own%d.hex" % step, FileAccess.WRITE)
		oh.store_string(Wire2.block(Wire2.plain(own)).hex_encode())
		oh.close()
		shown.append(bodies)
		var sv := FileAccess.open("/tmp/section_save%d.json" % step, FileAccess.WRITE)
		sv.store_string(JSON.stringify(w.save_state(), "", false))
		sv.close()
		args.append("/tmp/section_save%d.json:/tmp/section_own%d.hex" % [step, step])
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
		# The privacy rule, held natively too: nobody but the viewer has a private part in what the section built.
		var leaked: Array = Wire2.leaks(mine, w.player.id)
		if not leaked.is_empty():
			bad += leaked.size()
			print("step %d: private parts on bodies %s (natively built)" % [step, leaked])
		for id in shown[step]:
			if not mine.has(id):
				bad += 1
				if bad < 4:
					print("step %d: id %d shown by GDScript, missing natively" % [step, id])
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
				if bad < 4:
					print("step %d: id %d shown natively, not by GDScript" % [step, id])
		added += mine.size() - before
	bad += _class_check(lines, w)
	print("  coverage: %d adventurers in the zone, mate %s" % [picked, str(mate != null)])
	print("section check: %d steps, %d bytes in all, %s" % [STEPS, bytes, "all equal" if bad == 0 else "%d DIFFER" % bad])
	quit(0)


## The same sections through the Godot class (native/src/argentao_snapshot.cpp, SCALE 18.7e): viewer A's bytes equal the
## standalone builder's (which compares values; the class skips by version), and a second viewer B on the same instance (sharing the
## zone's fields with A) is sent the very bytes it gets alone on another instance. Returns the number of differences.
func _class_check(lines: PackedStringArray, w) -> int:
	if not ClassDB.class_exists("ArgentaoSnapshot"):
		print("  class: ArgentaoSnapshot not built, skipped")
		return 0
	var b_id := -1
	for id in w.entities:
		var c = w.entities[id]
		if c != w.player and c.kind == "adventurer" and not c.hidden and c.alive:
			b_id = id
			break
	var root := ProjectSettings.globalize_path("res://")
	var both = ClassDB.instantiate("ArgentaoSnapshot")
	var alone = ClassDB.instantiate("ArgentaoSnapshot")
	var bad := 0
	var reused := 0
	for step in STEPS:
		var save := FileAccess.get_file_as_string("/tmp/section_save%d.json" % step)
		var own := PackedByteArray()
		own.append_array(FileAccess.get_file_as_string("/tmp/section_own%d.hex" % step).hex_decode())
		if not both.load(root, save) or not alone.load(root, save):
			print("class: step %d: the save does not load" % step)
			return 1
		var t: int = both.tick()
		var base: int = t - 1 if step > 0 else -1
		var a: PackedByteArray = both.section(w.player.id, base, own)
		if a != lines[step].hex_decode():
			bad += 1
			print("class: step %d: viewer's section differs from the standalone builder's (%d against %d bytes)" % [step, a.size(), lines[step].hex_decode().size()])
		var bs: PackedByteArray = both.section(b_id, base, PackedByteArray())
		var ba: PackedByteArray = alone.section(b_id, base, PackedByteArray())
		if bs != ba or bs.is_empty():
			bad += 1
			print("class: step %d: a second viewer's section differs when the zone's fields are shared (%d against %d bytes)" % [step, bs.size(), ba.size()])
	bad += _held_check(root, b_id)
	var st: Dictionary = both.stats()
	print("  class: %d steps, fields built %d, answered from the shared %d, versions kept %d" % [STEPS, st["built"], st["reused"], st["kept"]])
	if int(st["reused"]) == 0 or int(st["kept"]) == 0:
		bad += 1
		print("class: nothing was shared, or no version was kept (%s)" % str(st))
	return bad


## The send budget's held ids (the `held` argument): a viewer Y that is told to hold every other body it has for steps 2 to 14, against
## a viewer X on its own instance that holds nothing. Applied with Wire2.apply: a held body stays as Y had it; every other body is
## what X has; at the last step nothing is held and Y has caught up with X exactly. Returns the number of differences.
func _held_check(root: String, b_id: int) -> int:
	var x = ClassDB.instantiate("ArgentaoSnapshot")
	var y = ClassDB.instantiate("ArgentaoSnapshot")
	var cx := {}
	var cy := {}
	var bad := 0
	var held_total := 0
	for step in STEPS:
		var save := FileAccess.get_file_as_string("/tmp/section_save%d.json" % step)
		if not x.load(root, save) or not y.load(root, save):
			return bad + 1
		var base: int = x.tick() - 1 if step > 0 else -1
		var held := PackedInt32Array()
		if step > 0 and step < STEPS - 1:
			var n := 0
			for id in cy:
				n += 1
				if n % 2 == 0:
					held.append(int(id))
		var before: Dictionary = cy.duplicate()
		var sx: PackedByteArray = x.section(b_id, base, PackedByteArray())
		var sy: PackedByteArray = y.section(b_id, base, PackedByteArray(), held)
		if not Wire2.apply(sx, cx) or not Wire2.apply(sy, cy):
			print("held: step %d: a section does not apply" % step)
			return bad + 1
		var hs := {}
		for id in held:
			hs[int(id)] = true
		for id in cy:
			if hs.has(id) and before.has(id) and x.tick() >= 0:
				if cy[id] != before[id]:
					bad += 1
					print("held: step %d: held body %d changed" % [step, id])
				held_total += 1
			elif cy.get(id) != cx.get(id):
				bad += 1
				print("held: step %d: body %d differs from the unheld viewer's" % [step, id])
		if step == STEPS - 1 and (cy.size() != cx.size() or cy != cx):
			bad += 1
			print("held: the last step did not catch up")
	print("  held: %d held bodies kept as they were, the rest equal an unheld viewer's, caught up at the end" % held_total)
	if held_total == 0:
		bad += 1
		print("held: nothing was held")
	return bad

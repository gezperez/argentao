extends SceneTree
## What a frame of the view costs (docs/VIEW.md V0).
##
##   FRAME_PROF=1 godot --path . --script res://tools/frame_probe.gd
##
## It needs a window (no --headless: it must draw). It starts the real game on
## a throwaway save with other players online, moves the character to the zone
## PROBE_ZONE (default valemoor), waits fifteen seconds for it to
## settle, measures twelve, and prints the two tables of VIEW.md section 1: the
## frame times, and each part's share of a frame from the main scene's timers.
## FRAME_PROF=1 is needed for the parts; without it only frame times show.
## Optional: PROBE_FPS=60 caps the frame rate (default: no cap). PROBE_ITEMS
## puts items on the character (a comma list), PROBE_AURAS tries glows on
## them as tools/gear_preview.gd's GEAR_AURAS does (item:shape:rrggbb).
## PROBE_WAIT and PROBE_SECONDS change the fifteen and twelve. PROBE_HOUR=23
## shows that hour with night on; PROBE_LIGHTS=20 puts that many braziers in view.
## For judging the world art (docs/world-art B3): PROBE_NEAR=lava (a tile name
## of sim/tiles.gd) stands the character beside the nearest such tile,
## PROBE_OLD_ART=1 draws the world in the older art (the view's F7), and
## PROBE_SHOT=<file.png> saves the screen once the measuring is done.
## PROBE_BESIDE=rat_matron stands it beside the first such creature instead.

const MainScene = preload("res://scenes/main.tscn")
const Data = preload("res://sim/data.gd")
const Tiles = preload("res://sim/tiles.gd")

const SAVE := "user://frame_probe_save.json"
const PARTS := ["simulation", "_paint_ground", "_paint_glows", "_paint_light_top", "_draw", "_paint_chrome", "_paint_overlay", "_update_hud", "_refresh_panel"]

var main


func _env(name: String, fallback: String) -> String:
	return OS.get_environment(name) if OS.get_environment(name) != "" else fallback


func _initialize() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var fps: int = int(_env("PROBE_FPS", "0"))
	Engine.max_fps = fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if fps == 0 else DisplayServer.VSYNC_ENABLED)
	main = MainScene.instantiate()
	main.save_path = SAVE
	main.show_start = false
	root.add_child(main)
	_run()


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _run() -> void:
	await frames(10)
	main._draft["name"] = "Probe"
	main._draft["city"] = "thornhold"
	main._draft["faction"] = "concord"
	main._draft["class"] = "warrior"
	main._draft["race"] = "human"
	main._begin()
	await frames(5)
	var w = main.world
	var p = w.player
	p.max_hp = 1000000
	p.hp = p.max_hp
	p.level = 60
	var zone: String = _env("PROBE_ZONE", "valemoor")
	if not w.zones.has(zone):
		print("FAIL  no zone called '%s'" % zone)
		quit(1)
		return
	w.travel(zone, _near(w.zones[zone]["map"], _env("PROBE_NEAR", "")))
	main.old_world_art = _env("PROBE_OLD_ART", "") == "1"
	var beside: String = _env("PROBE_BESIDE", "")
	if beside != "":
		var found = null
		for id in w.entities:
			if w.entities[id].alive and w.entities[id].template == beside:
				found = w.entities[id]
				break
		if found == null:
			print("FAIL  no %s in %s" % [beside, zone])
		else:
			w.travel(zone, _near_spot(w.map, found.pos + Vector2i(0, 2)))
	var lights: int = int(_env("PROBE_LIGHTS", "0"))
	if lights > 0:
		# PROBE_LIGHTS=20: that many braziers in view round the character, at night.
		var m = w.map
		var put := 0
		for d in range(1, 12):
			for off in [Vector2i(d, -d), Vector2i(-d, -d), Vector2i(d, d), Vector2i(-d, d), Vector2i(d * 2, 0), Vector2i(-d * 2, 0)]:
				if put < lights and m.add_prop("brazier", p.pos + off):
					put += 1
		print("%d braziers put in view" % put)
		main.night_enabled = true
		main.hour_override = 23.0
		main._set_daylight(23.0)
	if _env("PROBE_HOUR", "") != "":
		# PROBE_HOUR=23: night (or any hour) without the lights above.
		main.night_enabled = true
		main.hour_override = float(_env("PROBE_HOUR", "12"))
		main._set_daylight(main.hour_override)
	for raw in _env("PROBE_ITEMS", "").split(",", false):
		var id: String = raw.strip_edges()
		if Data.ITEMS.has(id) and Data.ITEMS[id].has("slot"):
			p.equipment[Data.ITEMS[id]["slot"]] = id
		else:
			print("FAIL  '%s' is not an item that is worn" % id)
	for raw in _env("PROBE_AURAS", "").split(",", false):
		var bits: PackedStringArray = raw.strip_edges().split(":")
		if bits.size() == 3:
			main.test_auras[bits[0]] = {"shape": bits[1], "colour": bits[2]}
	var glowing: bool = not main._auras_of(p).is_empty() and main._draw_gear_check(p)
	var wait: float = float(_env("PROBE_WAIT", "15"))
	var seconds: float = float(_env("PROBE_SECONDS", "12"))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var start: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < int(wait * 1000000.0):
		p.hp = p.max_hp
		await process_frame
	if _env("PROBE_SAVE", "") != "":
		# PROBE_SAVE=1: ten autosaves, two seconds apart, the main thread's time of each in ms.
		var spent: Array[float] = []
		for k in range(10):
			for f in range(120):
				p.hp = p.max_hp
				await process_frame
			if k == 0:
				var tt: int = Time.get_ticks_usec()
				var st: Dictionary = main.link.save_state(true)
				var parts := []
				for zn in st["zones"]:
					parts.append(zn)
				var first: float = (Time.get_ticks_usec() - tt) / 1000.0
				tt = Time.get_ticks_usec()
				main.link.save_state(false)
				print("save_state(true): %.1f ms, zones %s; save_state(false), every zone: %.1f ms" % [first, str(parts), (Time.get_ticks_usec() - tt) / 1000.0])
				main.link.mark_all_changed()
			var t0: int = Time.get_ticks_usec()
			main.autosave()
			spent.append((Time.get_ticks_usec() - t0) / 1000.0)
		var sorted_spent := spent.duplicate()
		sorted_spent.sort()
		print("autosave on the main thread in %s: median %.1f ms, worst %.1f ms, best %.1f ms; all %s" % [zone, sorted_spent[5], sorted_spent[9], sorted_spent[0], str(spent)])
	var before: Dictionary = main.frame_prof.duplicate()
	var times: Array[int] = []
	start = Time.get_ticks_usec()
	var last: int = start
	while last - start < int(seconds * 1000000.0):
		p.hp = p.max_hp
		var prof_before: Dictionary = main.frame_prof.duplicate()
		var mem_before: float = Performance.get_monitor(Performance.MEMORY_STATIC)
		var objs_before: float = Performance.get_monitor(Performance.OBJECT_COUNT)
		var res_before: float = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
		await process_frame
		var now: int = Time.get_ticks_usec()
		times.append(now - last)
		# PROBE_SLOW=50: every frame over that many ms, with what the timers saw in it.
		if now - last > int(_env("PROBE_SLOW", "50")) * 1000 and _env("PROBE_SLOW", "50") != "0":
			var parts := []
			for part in main.frame_prof:
				var d: int = int(main.frame_prof[part]) - int(prof_before.get(part, 0))
				if d > 1000:
					parts.append("%s %.1f ms" % [part, d / 1000.0])
			print("SLOW frame %.1f ms at %.1f s (unix %.2f): %s | static memory %+.1f MB, objects %+d, resources %+d | render cpu %.1f ms, gpu %.1f ms, script process %.1f ms | zone %s" % [
				(now - last) / 1000.0, (now - start) / 1000000.0, Time.get_unix_time_from_system(), ", ".join(parts), (Performance.get_monitor(Performance.MEMORY_STATIC) - mem_before) / 1048576.0,
				int(Performance.get_monitor(Performance.OBJECT_COUNT) - objs_before), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT) - res_before),
				RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(),
				RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, p.zone])
		last = now
	var n: int = times.size()
	var on_screen := 0
	var v: Array[int] = main._view_tiles()
	for e in main._view_actors(v[0], v[1], v[2], v[3]):
		on_screen += 1
	var sorted: Array[int] = times.duplicate()
	sorted.sort()
	print("")
	print("zone %s, %d bodies on screen; the character glows: %s; frame cap: %s" % [
		zone, on_screen, "yes" if glowing else "no", _env("PROBE_FPS", "none")])
	print("%d frames in %.1f s: %.0f a second" % [n, seconds, n / seconds])
	print("| frame | median %.2f ms | 95th %.2f ms | worst %.2f ms | over 17.5 ms: %d of %d |" % [
		sorted[n / 2] / 1000.0, sorted[mini(n - 1, int(n * 0.95))] / 1000.0, sorted[n - 1] / 1000.0, times.filter(func(t): return t > 17500).size(), n])
	if main.frame_prof.is_empty():
		print("(no parts: run with FRAME_PROF=1)")
	else:
		print("| part of a frame | ms a frame |")
		print("|---|---|")
		for part in PARTS:
			var spent: int = int(main.frame_prof.get(part, 0)) - int(before.get(part, 0))
			print("| %s | %.3f |" % [part, spent / 1000.0 / n])
	var shot: String = _env("PROBE_SHOT", "")
	if shot != "":
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png(shot)
		print("screen saved to %s" % shot)
	quit(0)


## Where to stand: the map's spawn, or with `kind` (a tile name such as
## "lava") an open tile beside the such tile nearest the spawn.
func _near(m, kind: String) -> Vector2i:
	var tiles: Dictionary = (Tiles as Script).get_script_constant_map()
	if kind == "":
		return m.spawn
	if not tiles.has(kind.to_upper()):
		print("FAIL  no tile called '%s'; standing at the spawn" % kind)
		return m.spawn
	var want: int = tiles[kind.to_upper()]
	var best := Vector2i(-1, -1)
	for y in range(m.height):
		for x in range(m.width):
			var at := Vector2i(x, y)
			if m.get_tile(at) == want and (best.x < 0 or (at - m.spawn).length_squared() < (best - m.spawn).length_squared()):
				best = at
	if best.x < 0:
		print("FAIL  no %s in this zone; standing at the spawn" % kind)
		return m.spawn
	return _near_spot(m, best)


## The open tile nearest `best`, within four; the spawn when there is none.
func _near_spot(m, best: Vector2i) -> Vector2i:
	for r in range(0, 5):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var at: Vector2i = best + Vector2i(dx, dy)
				if m.in_bounds(at) and not Tiles.blocks(m.get_tile(at)):
					return at
	return m.spawn

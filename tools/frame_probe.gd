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
## PROBE_WAIT and PROBE_SECONDS change the fifteen and twelve.

const MainScene = preload("res://scenes/main.tscn")
const Data = preload("res://sim/data.gd")

const SAVE := "user://frame_probe_save.json"
const PARTS := ["simulation", "_paint_ground", "_paint_glows", "_draw", "_paint_chrome", "_paint_overlay", "_update_hud", "_refresh_panel"]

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
	w.travel(zone, w.zones[zone]["map"].spawn)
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
	var start: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < int(wait * 1000000.0):
		p.hp = p.max_hp
		await process_frame
	var before: Dictionary = main.frame_prof.duplicate()
	var times: Array[int] = []
	start = Time.get_ticks_usec()
	var last: int = start
	while last - start < int(seconds * 1000000.0):
		p.hp = p.max_hp
		await process_frame
		var now: int = Time.get_ticks_usec()
		times.append(now - last)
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
	quit(0)

extends SceneTree
## Pictures of the title screen and the settings screen, from the real game
## window, with the checks that go with them:
##   godot --path . --script res://tools/title_shot.gd -- OUT_DIR
## Needs a window (no --headless). Writes OUT_DIR/title.png, settings.png.
## Exit code 0: all checks passed.
const MainScene = preload("res://scenes/main.tscn")

var main
var failed := 0


func check(what: String, ok: bool) -> void:
	print(("   ok    " if ok else "   FAIL  ") + what)
	if not ok:
		failed += 1


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func tap(code: int) -> void:
	_key(code, true)
	await frames(3)
	_key(code, false)
	await frames(3)


func shot(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("shot ", path)


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	DirAccess.make_dir_recursive_absolute(out)
	var settings := "user://title_shot_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings))
	main = MainScene.instantiate()
	main.save_path = "user://title_shot_save.json"
	main.settings_path = settings
	main.quiet_world = true
	root.add_child(main)
	await frames(12)
	var ui: Dictionary = main._online["ui"]
	check("the title offers online, offline, settings and quit", ui.has("online") and ui.has("offline") and ui.has("settings") and ui.has("quit"))
	shot(out + "/title.png")
	ui["settings"].pressed.emit()
	await frames(6)
	check("the settings screen opens", main._settings != null)
	check("the title is hidden behind it", not main._online["panel"].visible)
	var s: Dictionary = main._settings_ui
	s["music"].value = 40
	s["master"].value = 50
	s["scale"].select(2)
	s["scale"].item_selected.emit(2)
	await frames(4)
	shot(out + "/settings.png")
	var cfg := ConfigFile.new()
	check("the settings file was written", cfg.load(settings) == OK)
	check("music, master and scale are saved", is_equal_approx(float(cfg.get_value("audio", "music", 0)), 0.4) and is_equal_approx(float(cfg.get_value("audio", "master", 0)), 0.5) and is_equal_approx(float(cfg.get_value("display", "scale", 0)), 1.25))
	check("the master volume is applied", AudioServer.get_bus_volume_db(0) < -5.0)
	check("the interface scale is applied", is_equal_approx(root.content_scale_factor, 1.25))
	# The Keys screen.
	check("the settings offer Keys", s.has("keys"))
	s["keys"].pressed.emit()
	await frames(6)
	var k: Dictionary = main._settings_ui
	check("the Keys screen lists every action's two slots", k["slots"].size() == main.keys.ACTIONS.size() and k["slots"]["map"].size() == 2)
	check("the map's first slot shows N", k["slots"]["map"][0].text == "N")
	shot(out + "/keys.png")
	k["slots"]["map"][0].pressed.emit()
	await frames(2)
	await tap(KEY_Z)
	check("a new key is taken: map is Z", main.keys.keys_of("map") == [KEY_Z] and k["slots"]["map"][0].text == "Z")
	k["slots"]["ride"][0].pressed.emit()
	await frames(2)
	await tap(KEY_Z)
	check("a key already used is refused in words", k["status"].text.contains("already Map") and main.keys.keys_of("ride") == [KEY_J])
	await tap(KEY_ESCAPE)
	check("Esc inside the keys screen goes back to the settings", main._settings != null and main._settings.has_meta("ui") and main._settings.visible)
	var kc := ConfigFile.new()
	kc.load(settings)
	check("the new key is in settings.cfg", str(kc.get_value("keys", "map", "")) == "Z")
	await tap(KEY_ESCAPE)
	check("Esc closes the settings and the title comes back", main._settings == null and main._online["panel"].visible)
	main.queue_free()
	await frames(3)

	# In the game: the rebound key works, the old one does not.
	main = MainScene.instantiate()
	main.save_path = "user://title_shot_save.json"
	main.settings_path = settings
	main.show_start = false
	main.quiet_world = true
	root.add_child(main)
	await frames(10)
	if main._creation != null:
		main._creation.queue_free()
		main._creation = null
	main._start_world("warrior")
	await frames(10)
	check("the game started with the saved keys", main.keys.keys_of("map") == [KEY_Z])
	await tap(KEY_N)
	check("N no longer opens the map", not main._map_open)
	await tap(KEY_Z)
	check("Z opens the map", main._map_open)
	check("the map button says Z", main._key_buttons.any(func(b): return b.text == "Map  Z"))
	await tap(KEY_Z)
	check("Z closes it again", not main._map_open)
	await tap(KEY_ESCAPE)
	check("Esc opens the settings in the game", main._settings != null)
	shot(out + "/ingame_settings.png")
	await tap(KEY_ESCAPE)
	check("and closes them", main._settings == null)
	root.content_scale_factor = 1.0
	AudioServer.set_bus_volume_db(0, 0.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings))
	quit(1 if failed > 0 else 0)

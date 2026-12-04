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
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(4)
	check("Esc closes the settings and the title comes back", main._settings == null and main._online["panel"].visible)
	root.content_scale_factor = 1.0
	AudioServer.set_bus_volume_db(0, 0.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings))
	quit(1 if failed > 0 else 0)

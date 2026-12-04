extends SceneTree
## A picture of the title screen, from the real game window:
##   godot --path . --script res://tools/title_shot.gd -- OUT.png
## Needs a window (no --headless).
const MainScene = preload("res://scenes/main.tscn")


func _initialize() -> void:
	var main = MainScene.instantiate()
	main.save_path = "user://title_shot_save.json"
	main.settings_path = "user://title_shot_settings.cfg"
	main.quiet_world = true
	root.add_child(main)
	for i in range(12):
		await process_frame
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/title.png"
	root.get_texture().get_image().save_png(out)
	print("shot ", out)
	quit(0)

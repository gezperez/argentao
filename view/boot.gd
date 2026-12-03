extends Control
## The first scene (docs/CLIENT.md CL4, CL6): checks for updates, then hands
## over to the game. Never blocks the game for long: no network means the
## installed version starts at once.
## IRIDIUM_NO_UPDATE=1 skips the check (robots, scripts).

const UpdateClient = preload("res://view/update_client.gd")

var _label: Label
var _bar: ProgressBar
var client


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.08, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(box)
	var crest := TextureRect.new()
	crest.texture = load("res://assets/icon/icon_128.png")
	crest.custom_minimum_size = Vector2(128, 128)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(crest)
	_label = Label.new()
	_label.text = "Checking for updates"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(320, 14)
	_bar.show_percentage = false
	_bar.visible = false
	box.add_child(_bar)
	_run()


func _run() -> void:
	if OS.get_environment("IRIDIUM_NO_UPDATE") == "":
		client = UpdateClient.new()
		client.address = UpdateClient.configured_address()
		add_child(client)
		client.progress.connect(_on_progress)
		client.load_stored()
		var r: Dictionary = await client.update()
		match r["state"]:
			"pack":
				_label.text = "Updated"
			"app":
				_label.text = "A new version of the app is available"
			"refused":
				push_warning("update refused: %s" % r.get("error", ""))
			"failed":
				push_warning("update failed: %s" % r.get("error", ""))
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_progress(_what: String, got: int, total: int) -> void:
	_bar.visible = total > 0
	_bar.max_value = maxf(total, 1)
	_bar.value = got
	_label.text = "Downloading %.1f of %.1f MB" % [got / 1048576.0, total / 1048576.0]

extends RefCounted
## The title screen's own parts (POLISH PO4): the crest above the name, the
## version line, and the buttons Play online, Play offline, Settings (once
## the settings screen exists, PO5) and Quit, on a plain dark background.
## view/online.gd's show_start makes the panel and calls fill.

const UpdateInfo = preload("res://view/update_info.gd")

const CREST := "res://assets/icon/icon_256.png"
const BACKDROP := Color(0.055, 0.05, 0.08)
const CREST_SIZE := 160


## Fills the start menu's box. `online` and `offline` are what the two play
## buttons do. Returns the buttons by name for the robot and the tests.
static func fill(main, box: VBoxContainer, online: Callable, offline: Callable) -> Dictionary:
	var panel: Control = box.get_parent()
	_backdrop(main, panel)
	var crest := TextureRect.new()
	crest.texture = load(CREST)
	crest.custom_minimum_size = Vector2(CREST_SIZE, CREST_SIZE)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	box.add_child(crest)
	box.move_child(crest, 0)
	var note := Label.new()
	note.text = "A world of magic and adventure."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	var ui := {"crest": crest}
	ui["online"] = _button("Play online", online)
	ui["offline"] = _button("Play offline", offline)
	box.add_child(ui["online"])
	box.add_child(ui["offline"])
	if main.has_method("open_settings"):
		ui["settings"] = _button("Settings", func(): main.open_settings())
		box.add_child(ui["settings"])
	ui["quit"] = _button("Quit", func(): main.get_tree().quit())
	box.add_child(ui["quit"])
	var version := Label.new()
	version.text = "\n".join(UpdateInfo.lines())
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.add_theme_font_size_override("font_size", 11)
	version.modulate = Color(1, 1, 1, 0.55)
	box.add_child(version)
	ui["version"] = version
	return ui


static func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	return b


## A plain dark rectangle behind everything, gone when the panel is.
static func _backdrop(main, panel: Control) -> void:
	var back := ColorRect.new()
	back.color = BACKDROP
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._layer.add_child(back)
	main._layer.move_child(back, 0)
	panel.tree_exited.connect(back.queue_free)

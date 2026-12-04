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
	backdrop(main, panel)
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


## A dark rectangle with a faint crest behind everything, gone when the panel
## is. It also hides whatever the world drew last (nothing of the live map shows
## while no character is in play). One at a time: asking again keeps the one
## that is there.
static func backdrop(main, panel: Control) -> void:
	for c in main._layer.get_children():
		if c.name == "Backdrop" and not c.is_queued_for_deletion():
			_own(c, panel)
			return
	var back := ColorRect.new()
	back.name = "Backdrop"
	back.color = BACKDROP
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crest := TextureRect.new()
	crest.texture = load(CREST)
	crest.set_anchors_preset(Control.PRESET_CENTER)
	crest.custom_minimum_size = Vector2(420, 420)
	crest.size = Vector2(420, 420)
	crest.position = Vector2(-210, -210)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	crest.modulate = Color(1, 1, 1, 0.1)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(crest)
	main._layer.add_child(back)
	main._layer.move_child(back, 0)
	_own(back, panel)
	# Nothing the world and its overlay drew last may stay on show.
	if main is CanvasItem:
		main.queue_redraw()
	if "_overlay" in main and main._overlay != null:
		main._overlay.queue_redraw()


## The backdrop belongs to the panel last shown over it and goes with that one;
## an older panel leaving after a newer one came keeps it.
static func _own(back: Control, panel: Control) -> void:
	back.set_meta("owner", panel)
	panel.tree_exited.connect(func():
		if is_instance_valid(back) and back.get_meta("owner") == panel:
			back.queue_free(), CONNECT_ONE_SHOT)

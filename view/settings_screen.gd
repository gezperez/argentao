extends RefCounted
## The settings screen (POLISH PO5) and what it saves in settings.cfg:
##   [display]  fullscreen (bool), scale (0.75 to 2.0, the interface scale)
##   [audio]    sound_on (bool, the M key), master, music, effects, ambience,
##              interface (0.0 to 1.0, a volume each)
## Only master does anything today. The other four are stored for the sound
## layer (PO1, which makes the music, effects, ambience and interface buses)
## and have no effect until then.

const UpdateInfo = preload("res://view/update_info.gd")
const Bindings = preload("res://view/bindings.gd")

const BUSES: Array[String] = ["master", "music", "effects", "ambience", "interface"]
const SCALES: Array[float] = [0.75, 1.0, 1.25, 1.5, 2.0]
const DEFAULTS := {"fullscreen": false, "scale": 1.0, "master": 1.0, "music": 1.0, "effects": 1.0, "ambience": 1.0, "interface": 1.0}


## The saved values, with a default for everything missing or out of range.
static func read(path: String) -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(path)
	var v := DEFAULTS.duplicate()
	v["fullscreen"] = bool(cfg.get_value("display", "fullscreen", false))
	v["scale"] = clampf(float(cfg.get_value("display", "scale", 1.0)), SCALES[0], SCALES[-1])
	for bus in BUSES:
		v[bus] = clampf(float(cfg.get_value("audio", bus, 1.0)), 0.0, 1.0)
	return v


static func write(path: String, key_section: String, key: String, value) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(key_section, key, value)
	cfg.save(path)


## Puts the values to work: the window mode, the interface scale, the master
## volume. A window already in the wanted state is left alone, so a robot or
## a test with the defaults never touches the screen.
static func apply(main, v: Dictionary) -> void:
	var win: Window = main.get_window()
	if win != null and DisplayServer.get_name() != "headless":
		var full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if bool(v["fullscreen"]) != full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)
	if win != null and not is_equal_approx(win.content_scale_factor, float(v["scale"])):
		win.content_scale_factor = float(v["scale"])
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(v["master"]), 0.0001)))


## Opens the screen over whatever is showing; `main._settings` holds it.
## The title screen's panel is hidden meanwhile and comes back on close.
static func open(main) -> void:
	if main._settings != null:
		return
	var v := read(main.settings_path)
	var panel := PanelContainer.new()
	panel.theme = main._theme
	panel.custom_minimum_size = Vector2(480, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var heading: Label = main._heading("Settings", 24)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var ui := {}

	var full := CheckBox.new()
	full.text = "Fullscreen"
	full.button_pressed = bool(v["fullscreen"])
	full.toggled.connect(func(on: bool):
		v["fullscreen"] = on
		write(main.settings_path, "display", "fullscreen", on)
		apply(main, v))
	box.add_child(full)
	ui["fullscreen"] = full

	var scale_row := HBoxContainer.new()
	var scale_label := Label.new()
	scale_label.text = "Interface scale"
	scale_label.custom_minimum_size = Vector2(130, 0)
	scale_row.add_child(scale_label)
	var scale := OptionButton.new()
	for s in SCALES:
		scale.add_item("%d%%" % roundi(s * 100.0))
	scale.select(maxi(0, SCALES.find(_nearest_scale(float(v["scale"])))))
	scale.item_selected.connect(func(i: int):
		v["scale"] = SCALES[i]
		write(main.settings_path, "display", "scale", SCALES[i])
		apply(main, v)
		_centre.call_deferred(main, panel))
	scale_row.add_child(scale)
	box.add_child(scale_row)
	ui["scale"] = scale

	var sound := CheckBox.new()
	sound.text = "Sound on (M)"
	sound.button_pressed = main.sound_on
	sound.toggled.connect(func(on: bool): main.set_sound(on))
	box.add_child(sound)
	ui["sound"] = sound

	for bus in BUSES:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = bus.capitalize() + (" volume" if bus == "master" else " volume (not yet)")
		label.custom_minimum_size = Vector2(230, 0)
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 5
		slider.value = roundf(float(v[bus]) * 100.0)
		slider.custom_minimum_size = Vector2(190, 0)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var shown := Label.new()
		shown.text = "%d" % int(slider.value)
		shown.custom_minimum_size = Vector2(36, 0)
		slider.value_changed.connect(func(x: float):
			shown.text = "%d" % int(x)
			v[bus] = x / 100.0
			write(main.settings_path, "audio", bus, x / 100.0)
			apply(main, v))
		row.add_child(slider)
		row.add_child(shown)
		box.add_child(row)
		ui[bus] = slider

	if main.has_method("open_keys"):
		var keys := Button.new()
		keys.text = "Keys"
		keys.pressed.connect(func(): main.open_keys())
		box.add_child(keys)
		ui["keys"] = keys

	var info := Label.new()
	info.text = "\n".join(UpdateInfo.lines())
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 11)
	info.modulate = Color(1, 1, 1, 0.55)
	info.custom_minimum_size = Vector2(0, 44)
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(info)

	var done := Button.new()
	done.text = "Done"
	done.focus_mode = Control.FOCUS_ALL
	done.pressed.connect(func(): close(main))
	box.add_child(done)
	ui["done"] = done

	var behind = main._online.get("panel") if typeof(main._online) == TYPE_DICTIONARY else null
	if behind != null and is_instance_valid(behind):
		behind.visible = false
		panel.set_meta("behind", behind)
	main._layer.add_child(panel)
	main._settings = panel
	panel.set_meta("ui", ui)
	main._settings_ui = ui
	full.grab_focus.call_deferred()
	_centre.call_deferred(main, panel)


static func close(main) -> void:
	var panel = main._settings
	if panel == null:
		return
	if panel.has_meta("parent"):
		# The keys screen goes back to the settings.
		var parent: Control = panel.get_meta("parent")
		parent.visible = true
		main._settings = parent
		main._settings_ui = parent.get_meta("ui")
		panel.queue_free()
		main.refresh_key_labels()
		return
	if panel.has_meta("behind") and is_instance_valid(panel.get_meta("behind")):
		panel.get_meta("behind").visible = true
		_centre.call_deferred(main, panel.get_meta("behind"))
		var ui = main._online.get("ui") if typeof(main._online) == TYPE_DICTIONARY else null
		if typeof(ui) == TYPE_DICTIONARY and ui.has("settings") and is_instance_valid(ui["settings"]):
			ui["settings"].grab_focus.call_deferred()
	panel.queue_free()
	main._settings = null
	main._settings_ui = {}


static func _nearest_scale(s: float) -> float:
	var best: float = SCALES[0]
	for c in SCALES:
		if absf(c - s) < absf(best - s):
			best = c
	return best


static func _centre(main, panel: Control) -> void:
	if is_instance_valid(panel):
		panel.reset_size()
		var size: Vector2 = main.get_viewport_rect().size
		panel.position = Vector2((size.x - panel.size.x) * 0.5, maxf(8.0, (size.y - panel.size.y) * 0.5))


## Takes the next key press while a slot is waiting for one.
class Catcher extends Node:
	var active := false
	var got: Callable

	func _input(event: InputEvent) -> void:
		if active and event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			active = false
			got.call(event.physical_keycode)


## The Keys screen: every action with its two key slots. Click a slot, press
## the new key (Esc cancels, Backspace or Delete empties the slot). A key an
## action already has is refused in words; nothing is swapped silently.
static func open_keys(main) -> void:
	var parent = main._settings
	if parent == null or parent.has_meta("parent"):
		return
	var keys = main.keys
	var panel := PanelContainer.new()
	panel.theme = main._theme
	panel.set_meta("parent", parent)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var heading: Label = main._heading("Keys", 24)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, clampf(main.get_viewport_rect().size.y - 230.0, 120.0, 430.0))
	box.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	scroll.add_child(grid)
	var status := Label.new()
	status.text = "Click a key, then press the new one. Esc cancels; Backspace empties it."
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(520, 40)
	box.add_child(status)
	var catcher := Catcher.new()
	panel.add_child(catcher)
	var slots := {}
	var refresh := func() -> void:
		for id in slots:
			for slot in range(Bindings.MAX_KEYS):
				var codes: Array = keys.keys_of(id)
				slots[id][slot].text = Bindings.key_name(codes[slot]) if slot < codes.size() else "-"
	for row in Bindings.ACTIONS:
		var id: String = row[0]
		var label := Label.new()
		label.text = row[1]
		label.custom_minimum_size = Vector2(190, 0)
		grid.add_child(label)
		slots[id] = []
		for slot in range(Bindings.MAX_KEYS):
			var b := Button.new()
			b.custom_minimum_size = Vector2(130, 0)
			b.focus_mode = Control.FOCUS_ALL
			b.pressed.connect(func():
				status.text = "Press a key for %s (Esc cancels, Backspace empties)." % row[1]
				b.text = "..."
				catcher.got = func(code: int):
					if code == KEY_ESCAPE:
						status.text = "Left as it was."
					elif code == KEY_BACKSPACE or code == KEY_DELETE:
						keys.clear_slot(id, slot)
						status.text = "%s: slot %d emptied." % [row[1], slot + 1]
					else:
						var why: String = keys.try_set(id, slot, code)
						status.text = why if why != "" else "%s is now %s." % [row[1], keys.text(id)]
					refresh.call()
				catcher.active = true)
			grid.add_child(b)
			slots[id].append(b)
	var reset := Button.new()
	reset.text = "Reset every key to its default"
	reset.pressed.connect(func():
		keys.reset_all()
		status.text = "Every key is back to its default."
		refresh.call())
	box.add_child(reset)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func(): close(main))
	box.add_child(back)
	refresh.call()
	parent.visible = false
	main._layer.add_child(panel)
	main._settings = panel
	main._settings_ui = {"slots": slots, "status": status, "reset": reset, "back": back, "catcher": catcher}
	back.grab_focus.call_deferred()
	_centre.call_deferred(main, panel)

extends Control
## The first scene (docs/CLIENT.md CL4, CL6): checks for updates, then hands
## over to the game. Never blocks the game for long: no network means the
## installed version starts at once.
## IRIDIUM_NO_UPDATE=1 skips the check (robots, scripts).

const UpdateClient = preload("res://view/update_client.gd")
const AppUpdate = preload("res://view/app_update.gd")
const UpdateInfo = preload("res://view/update_info.gd")

var _label: Label
var _bar: ProgressBar
var client
var _skipped := false
var _offline_button: Button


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
	_offline_button = Button.new()
	_offline_button.text = "Play offline"
	_offline_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_offline_button.pressed.connect(_play_offline)
	box.add_child(_offline_button)
	var info := Label.new()
	info.text = "\n".join(UpdateInfo.lines())
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.modulate = Color(1, 1, 1, 0.45)
	info.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	info.grow_horizontal = Control.GROW_DIRECTION_BOTH
	info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	info.offset_bottom = -16
	add_child(info)
	_run()


## "Play offline": start with what is installed, without waiting for the update.
func _play_offline() -> void:
	_skipped = true
	_enter_game()


func _run() -> void:
	if OS.get_environment("IRIDIUM_NO_UPDATE") == "":
		if AppUpdate.check_start("user://updates") == "rollback":
			_label.text = "Restoring the previous version"
			get_tree().quit()
			return
		client = UpdateClient.new()
		client.address = UpdateClient.configured_address()
		add_child(client)
		client.progress.connect(_on_progress)
		client.load_stored()
		var r: Dictionary = await client.update()
		if _skipped:
			return
		match r["state"]:
			"pack":
				_label.text = "Updated to content %d" % r["pack"]
				await get_tree().create_timer(0.8).timeout
			"app":
				await _update_app(r["manifest"])
				return
			"refused", "failed", "stuck":
				_label.text = "The update was not used (%s)" % r.get("error", r["state"])
				push_warning("update %s: %s" % [r["state"], r.get("error", "")])
				await get_tree().create_timer(1.5).timeout
	if not _skipped:
		await get_tree().process_frame
		_enter_game()


func _enter_game() -> void:
	var tree := get_tree()
	tree.change_scene_to_file("res://scenes/main.tscn")
	# The app counts as started once the game has stayed up a few seconds.
	var t := Timer.new()
	t.wait_time = 4.0
	t.one_shot = true
	t.timeout.connect(func() -> void:
		AppUpdate.confirm("user://updates")
		t.queue_free())
	tree.root.add_child(t)
	t.start()


## A new app: download it, unzip it, quit; the helper swaps and restarts.
func _update_app(manifest: Dictionary) -> void:
	_label.text = "Downloading the new version"
	_offline_button.visible = true
	var got: Dictionary = await client.fetch_app(manifest)
	if _skipped:
		return
	if got["ok"]:
		_label.text = "Restarting"
		var why: String = AppUpdate.install(client.dir, got["zip"], int(manifest["app"]), "", _launcher())
		if why == "":
			await get_tree().create_timer(0.3).timeout
			get_tree().quit()
			return
		push_warning("app update not installed: %s" % why)
	else:
		push_warning("app update failed: %s" % got["error"])
	# Whatever went wrong, the installed version starts.
	if not _skipped:
		await get_tree().create_timer(1.5).timeout
		_enter_game()


func _on_progress(_what: String, got: int, total: int) -> void:
	_bar.visible = total > 0
	_bar.max_value = maxf(total, 1)
	_bar.value = got
	_label.text = UpdateInfo.downloading(got, total)


## `open`, unless a script asks for another (IRIDIUM_LAUNCHER: tests).
func _launcher() -> String:
	var l := OS.get_environment("IRIDIUM_LAUNCHER")
	return l if l != "" else "open"

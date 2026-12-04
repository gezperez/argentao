extends RefCounted
## Character creation: the form, the portrait pick and the draft (docs/SPLIT.md M4). The robot reads main._creation and main._draft, which stay variables of the main scene.
## Moved out of view/main.gd (docs/SPLIT.md); no rule changed. Static functions: `main` is
## the main scene.

const Title = preload("res://view/title.gd")
const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")
const MapLoader = preload("res://sim/map_loader.gd")
const LocalLink = preload("res://sim/link/local_link.gd")


## `notice`: a line shown above the name (a refused name online), with `name`
## put back in the field so it can be changed.
static func _show_creation(main, notice: String = "", name: String = "") -> void:
	main.snap = null
	main.link = null
	main._hud.text = ""
	main._set_interface_visible(false)
	main._draft = {"name": "", "race": "human", "class": "warrior", "faction": "", "city": "", "gender": "male", "head": 0}
	main._creation = PanelContainer.new()
	main._creation.theme = main._theme
	main._creation.position = Vector2(120, 30)
	main._creation.custom_minimum_size = Vector2(1040, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	main._creation.add_child(box)
	# IAO's creation window, in our words (PLAN 7.3a): name on top, then
	# characteristics and attributes, the portrait and city, and advice.
	var title: Label = main._heading("Character", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	if notice != "":
		var warn := Label.new()
		warn.text = notice
		warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		warn.add_theme_color_override("font_color", Color("e87060"))
		box.add_child(warn)
	var name_row := HBoxContainer.new()
	name_row.add_child(main._heading("Name", 16))
	var name_edit := LineEdit.new()
	name_edit.max_length = 16
	name_edit.placeholder_text = "your character's name"
	name_edit.custom_minimum_size = Vector2(420, 0)
	name_edit.text_changed.connect(func(text): main._draft["name"] = text.strip_edges(); _update_draft(main))
	name_row.add_child(name_edit)
	box.add_child(name_row)
	if name != "":
		name_edit.text = name
		main._draft["name"] = name.strip_edges()

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	box.add_child(columns)

	# Left: characteristics and attributes.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(360, 0)
	columns.add_child(left)
	left.add_child(main._heading("Characteristics", 18))
	left.add_child(main._heading("Class", 15))
	# Every class in the table: CLASS_ROWS rows show, more scroll; moving the
	# focus with the keyboard scrolls to it (docs/CLASSES.md C0).
	var class_grid := _choice_row(main, Data.CLASSES, "class", 4)
	var class_scroll := ScrollContainer.new()
	class_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	class_scroll.follow_focus = true
	class_scroll.add_child(class_grid)
	left.add_child(class_scroll)
	main._fit_rows.call_deferred(class_scroll, class_grid, main.CLASS_ROWS)
	left.add_child(main._heading("Gender", 15))
	left.add_child(_choice_row(main, Data.GENDERS, "gender", 2))
	left.add_child(main._heading("Race", 15))
	left.add_child(_choice_row(main, Data.RACES, "race", 3))
	var head_row := HBoxContainer.new()
	head_row.add_child(main._heading("Head", 15))
	head_row.add_child(_small_button(main, "<", func(): main._draft["head"] = posmod(int(main._draft["head"]) - 1, Data.HEADS); _update_draft(main)))
	main._head_label = Label.new()
	head_row.add_child(main._head_label)
	head_row.add_child(_small_button(main, ">", func(): main._draft["head"] = posmod(int(main._draft["head"]) + 1, Data.HEADS); _update_draft(main)))
	left.add_child(head_row)
	left.add_child(main._heading("Attributes", 18))
	main._attr_box = GridContainer.new()
	main._attr_box.columns = 3
	left.add_child(main._attr_box)
	main._advice = Label.new()
	main._advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main._advice.custom_minimum_size = Vector2(340, 0)
	left.add_child(main._advice)

	# Middle: the portrait, and the city of origin (which is the faction).
	var middle := VBoxContainer.new()
	middle.custom_minimum_size = Vector2(300, 0)
	columns.add_child(middle)
	main._portrait = TextureRect.new()
	main._portrait.custom_minimum_size = Vector2(140, 190)
	main._portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	main._portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	main._portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	middle.add_child(main._portrait)
	main._class_about = Label.new()
	main._class_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main._class_about.custom_minimum_size = Vector2(290, 0)
	middle.add_child(main._class_about)
	middle.add_child(main._heading("City of origin", 18))
	middle.add_child(_choice_row(main, Data.start_cities(), "city", 3))
	main._city_line = Label.new()
	main._city_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main._city_line.custom_minimum_size = Vector2(290, 0)
	middle.add_child(main._city_line)

	# Right: a word on names, and what the character starts with.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(320, 0)
	columns.add_child(right)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(310, 0)
	note.text = "Choose your name with care: this is a world of magic and adventure. Every skill starts at 0 and grows as you use it: fighting, being hit, casting, working."
	right.add_child(note)
	main._draft_summary = Label.new()
	main._draft_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main._draft_summary.custom_minimum_size = Vector2(310, 0)
	right.add_child(main._draft_summary)

	var bottom := HBoxContainer.new()
	var back := Button.new()
	back.text = "Back"
	back.focus_mode = Control.FOCUS_ALL
	back.pressed.connect(main._creation_back)
	bottom.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	main._create_button = Button.new()
	main._create_button.text = "Create"
	main._create_button.focus_mode = Control.FOCUS_ALL
	main._create_button.pressed.connect(main._begin)
	bottom.add_child(main._create_button)
	box.add_child(bottom)
	box.add_child(main._heading("Keyboard: Tab and the arrow keys move, Enter or Space chooses. Create needs a name and a city.", 13))
	main._layer.add_child(main._creation)
	Title.backdrop(main, main._creation)
	name_edit.grab_focus.call_deferred()
	main._centre_creation.call_deferred()
	_update_draft(main)
	main.queue_redraw()


## Makes a scroll as tall as `rows` rows of its grid, or the whole grid when
## it has fewer; the rest is reached by scrolling.
static func _fit_rows(main, scroll: ScrollContainer, grid: GridContainer, rows: int) -> void:
	if not is_instance_valid(scroll):
		return
	var count: int = ceili(grid.get_child_count() / float(grid.columns))
	var row_height := 0.0
	for child in grid.get_children():
		row_height = maxf(row_height, child.get_combined_minimum_size().y)
	var shown: int = mini(count, rows)
	scroll.custom_minimum_size.y = shown * row_height + maxi(0, shown - 1) * grid.get_theme_constant("v_separation")


static func _centre_creation(main) -> void:
	if main._creation != null:
		main._creation.reset_size()
		main._creation.position = Vector2((main.get_viewport_rect().size.x - main._creation.size.x) * 0.5, maxf(8.0, (main.get_viewport_rect().size.y - main._creation.size.y) * 0.5))


static func _small_button(main, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(28, 0)
	button.pressed.connect(action)
	return button


## Mutually exclusive buttons, one per entry of a data table, in a grid.
static func _choice_row(main, table: Dictionary, field: String, columns: int = 8) -> GridContainer:
	var row := GridContainer.new()
	row.columns = columns
	var group := ButtonGroup.new()
	for id in table:
		var button := Button.new()
		button.text = table[id]["name"]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_ALL
		button.button_pressed = str(main._draft.get(field, "")) == id
		button.pressed.connect(main._pick.bind(field, id))
		row.add_child(button)
	return row


static func _pick(main, field: String, id: String) -> void:
	main._draft[field] = id
	_update_draft(main)


## Builds the drafted character in a scratch world so the screen shows the
## real numbers the rules produce, not a copy of the formulas.
static func _update_draft(main) -> void:
	if main._creation == null or main._portrait == null:
		return
	if main._draft.get("city", "") != "":
		main._draft["faction"] = "concord"
	# The link builds the drafted body in a scratch world of its own.
	var p = LocalLink.preview_body(main._draft["class"], main._draft["race"], main._draft["gender"], int(main._draft["head"]))
	# The figure as it will walk out: its race, gender and face, and the
	# class's starting kit, from the gear frames; the older sprite only
	# when a piece has none.
	var figure = main._figure_texture(p)
	main._portrait.texture = figure if figure != null else main._art.texture("actor_%s_%s_d_0" % [str(Data.CLASSES[main._draft["class"]].get("art", main._draft["class"])), main._draft["race"]])
	var race: Dictionary = Data.RACES[main._draft["race"]]
	var cls: Dictionary = Data.CLASSES[main._draft["class"]]
	main._head_label.text = "  %s %d of %d  " % [Data.GENDERS[main._draft["gender"]]["name"], int(main._draft["head"]) + 1, Data.HEADS]
	# Attributes: shown, not assigned (owner): the race's change and the value.
	for child in main._attr_box.get_children():
		child.queue_free()
	var leans: Array = Data.CLASSES[main._draft["class"]]["attributes"]
	for key in Data.ATTRIBUTES:
		var name_label := Label.new()
		name_label.text = key.capitalize()
		if leans.has(key):
			name_label.add_theme_color_override("font_color", main.BRASS)
		main._attr_box.add_child(name_label)
		var mod: int = int(race.get("mods", {}).get(key, 0))
		var mod_label := Label.new()
		mod_label.text = ("%+d" % mod) if mod != 0 else "0"
		mod_label.add_theme_color_override("font_color", Color("8fd18f") if mod > 0 else (Color("e08a7a") if mod < 0 else Color("b0b0b0")))
		main._attr_box.add_child(mod_label)
		var value := Label.new()
		value.text = str(int(p.attrs[key]))
		main._attr_box.add_child(value)
	# Which races suit the class best: the most on what it leans on.
	var ranked: Array = Data.RACES.keys()
	ranked.sort_custom(func(a, b): return _lean_score(main, a, leans) > _lean_score(main, b, leans))
	main._advice.text = "The %s leans on %s. Best races for it: %s, %s." % [cls["name"], " and ".join(leans.map(func(k): return str(k).capitalize())),
		Data.RACES[ranked[0]]["name"], Data.RACES[ranked[1]]["name"]]
	main._class_about.text = "%s: %s\n%s: %s" % [cls["name"], cls["about"], race["name"], race["about"]]
	if main._draft["city"] == "":
		main._city_line.text = "Choose a city. Everyone starts in the Concord, in Thornhold or Saltmere; the Unsworn and the Ember Host are made in play."
	else:
		var city: Dictionary = Data.ORIGIN_CITIES[main._draft["city"]]
		main._city_line.text = "%s %s" % [city["about"], Data.FACTIONS[city["faction"]]["about"]]
	var gear: Array[String] = []
	for slot in p.equipment:
		gear.append(Data.ITEMS[p.equipment[slot]]["name"])
	var spells: Array[String] = []
	for id in cls["spells"]:
		spells.append(Data.SPELLS[id]["name"])
	main._draft_summary.text = "\n".join([
		"",
		"Health %d (+%d per level)   Mana %d (+%d per level)   Stamina %d" % [p.max_hp, p.hp_gain, p.max_mana, p.mana_gain, p.max_sta],
		"Damage %d-%d   Attack power %d   Evasion power %d" % [
			Combat.attack_min(p), Combat.attack_max(p), int(Combat.attack_power(p)), int(Combat.evasion_power(p)),
		],
		"Starts with: %s" % ", ".join(gear),
		"Spells: %s" % (", ".join(spells) if not spells.is_empty() else "none"),
	])
	main._create_button.disabled = main._draft["name"] == "" or main._draft["city"] == ""


static func _lean_score(main, race_id: String, leans: Array) -> int:
	var total := 0
	for key in leans:
		total += int(Data.RACES[race_id].get("mods", {}).get(key, 0))
	return total

extends RefCounted
## Building the interface: the theme and every panel, bar and button. It assigns the main scene's variables; the variables themselves stay in view/main.gd (docs/SPLIT.md M5).
## Moved out of view/main.gd (docs/SPLIT.md); no rule changed. Static functions: `main` is
## the main scene.

const Data = preload("res://sim/data.gd")
const Overlay = preload("res://view/overlay.gd")


## A nine-patch box from assets/ui/<name>.png: `margin` is the corner piece's size, `content` the room kept inside;
## `tile` repeats the edges and the middle instead of stretching them. Null when the picture is missing.
static func _ui_box(main, name: String, margin: float, content: float, tile: bool = false, expand: float = 0.0) -> StyleBoxTexture:
	var tex = main._art.texture("ui/" + name)
	if tex == null:
		return null
	var box := StyleBoxTexture.new()
	box.texture = tex
	box.set_texture_margin_all(margin)
	box.set_content_margin_all(content)
	if expand > 0.0:
		box.set_expand_margin_all(expand)
	if tile:
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return box


## `panel`'s frame with its own content margins (left, top, right, bottom): for the panels that lay themselves out.
static func _frame_margins(main, panel: PanelContainer, left: float, top: float, right: float, bottom: float) -> void:
	var box: StyleBox = main._theme.get_stylebox("panel", "PanelContainer").duplicate()
	box.content_margin_left = left
	box.content_margin_top = top
	box.content_margin_right = right
	box.content_margin_bottom = bottom
	panel.add_theme_stylebox_override("panel", box)


## One theme for every framed surface: dark panels edged in brass, parchment
## text, serif headings.
static func _build_theme(main) -> void:
	main._serif = SystemFont.new()
	main._serif.font_names = PackedStringArray(["Baskerville", "Cochin", "Georgia", "Times New Roman", "serif"])
	main._serif.font_weight = 600
	main._theme = Theme.new()
	# PO15 B: a bevelled brass frame on a wood ground, a nine-patch that grows with the panel
	# (assets/ui/panel.png, tools/interface_art.py); the flat dark panel when the art is missing.
	var frame: StyleBox = _ui_box(main, "panel", 16.0, 8.0, true)
	if frame != null:
		# Room inside: clear of the corner plates (the side panel and the console lay themselves out, below).
		frame.content_margin_left = 17.0
		frame.content_margin_top = 17.0
		frame.content_margin_right = 12.0
		frame.content_margin_bottom = 12.0
	if frame == null:
		var flat := StyleBoxFlat.new()
		flat.bg_color = main.INK
		flat.border_color = main.BRASS_DIM
		flat.set_border_width_all(2)
		flat.set_corner_radius_all(3)
		flat.set_content_margin_all(8)
		frame = flat
	main._theme.set_stylebox("panel", "PanelContainer", frame)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = main.INK_SOFT if state == "normal" else (Color(0.22, 0.19, 0.15) if state != "disabled" else main.INK_SOFT)
		box.set_corner_radius_all(2)
		box.content_margin_left = 6
		box.content_margin_right = 6
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		if state == "pressed" or state == "focus":
			box.border_color = main.BRASS
			box.set_border_width_all(1)
		main._theme.set_stylebox(state, "Button", box)
	for colour_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		main._theme.set_color(colour_name, "Button", main.PARCHMENT)
	main._theme.set_color("font_color", "Label", main.PARCHMENT)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0.04, 0.036, 0.032)
	field.border_color = main.BRASS_DIM
	field.set_border_width_all(1)
	field.set_content_margin_all(5)
	main._theme.set_stylebox("normal", "LineEdit", field)
	main._theme.set_stylebox("focus", "LineEdit", field)
	main._theme.set_color("font_color", "LineEdit", main.PARCHMENT)


## Lays out the screen. Framed panels hold the controls; everything that is
## simply drawn (minimap, bars, names, numbers) is painted on a layer on top.
static func _build_interface(main) -> void:
	main._hud = main._make_label(main.VIEW.position + Vector2(12, 8))
	main._layer.add_child(main._hud)

	main._book = PanelContainer.new()
	main._book.theme = main._theme
	main._book.position = main.VIEW.position + Vector2(12, 70)
	main._book.visible = false
	var book_box := VBoxContainer.new()
	main._book.add_child(book_box)
	main._book_title = main._heading("Bestiary", 18)
	book_box.add_child(main._book_title)
	# Narrow enough that it never covers the character in the middle of the view.
	var book_scroll := ScrollContainer.new()
	book_scroll.custom_minimum_size = Vector2(390, 300)
	book_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var book_list := VBoxContainer.new()
	book_scroll.add_child(book_list)
	# The bestiary's entries with each creature's picture (built in
	# _refresh_book); the label holds the text (the sheet's, and the
	# bestiary's too, which the robot reads).
	main._book_rows = VBoxContainer.new()
	book_list.add_child(main._book_rows)
	main._book_label = Label.new()
	main._book_label.custom_minimum_size = Vector2(376, 0)
	main._book_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	book_list.add_child(main._book_label)
	book_box.add_child(book_scroll)
	main._layer.add_child(main._book)

	# The team window (L): who is in your team, their health, and the orders.
	main._team_win = PanelContainer.new()
	main._team_win.theme = main._theme
	main._team_win.position = main.VIEW.position + Vector2(12, 70)
	main._team_win.visible = false
	var team_box := VBoxContainer.new()
	team_box.custom_minimum_size = Vector2(360, 0)
	team_box.add_theme_constant_override("separation", 6)
	main._team_win.add_child(team_box)
	team_box.add_child(main._heading("Team", 18))
	main._team_info = Label.new()
	main._team_info.custom_minimum_size = Vector2(360, 0)
	main._team_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	team_box.add_child(main._team_info)
	main._team_rows = VBoxContainer.new()
	main._team_rows.add_theme_constant_override("separation", 8)
	team_box.add_child(main._team_rows)
	var team_buttons := HBoxContainer.new()
	team_buttons.add_theme_constant_override("separation", 6)
	main._team_hold_button = main._team_button("Wait here  1", main._team_toggle_hold)
	main._team_leave_button = main._team_button("Leave the team  2", main._team_leave)
	team_buttons.add_child(main._team_hold_button)
	team_buttons.add_child(main._team_leave_button)
	var close_team: Button = main._team_button("Close  " + main.keys.text("team"), main._team_close)
	close_team.set_meta("action", "team")
	close_team.set_meta("name", "Close")
	main._key_buttons.append(close_team)
	team_buttons.add_child(close_team)
	team_box.add_child(team_buttons)
	main._layer.add_child(main._team_win)

	# What a merchant, vault or forge offers: a window inside the game view.
	main._trade_win = PanelContainer.new()
	main._trade_win.theme = main._theme
	main._trade_win.visible = false
	main._offer_scroll = main._make_column()
	main._trade_win.add_child(main._offer_scroll)
	main._offer_box = main._offer_scroll.get_child(0)
	main._layer.add_child(main._trade_win)

	main._top = PanelContainer.new()
	main._top.theme = main._theme
	_frame_margins(main, main._top, 18.0, 10.0, 10.0, 10.0)
	main._top.position = Vector2.ZERO
	main._top.custom_minimum_size = Vector2(main.VIEW.size.x, main.TOP_H)
	main._console = RichTextLabel.new()
	main._console.bbcode_enabled = true
	main._console.scroll_following = true
	main._console.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._console.add_theme_font_size_override("normal_font_size", 13)
	main._console.add_theme_constant_override("line_separation", 1)
	var console_pad := MarginContainer.new()
	console_pad.add_theme_constant_override("margin_right", 8)
	var console_box := VBoxContainer.new()
	main._console.size_flags_vertical = Control.SIZE_EXPAND_FILL
	console_box.add_child(main._console)
	var filters := HBoxContainer.new()
	for kind in ["combat", "talk", "system"]:
		var toggle := Button.new()
		toggle.text = kind.capitalize()
		toggle.toggle_mode = true
		toggle.button_pressed = true
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.add_theme_font_size_override("font_size", 12)
		toggle.custom_minimum_size = Vector2(72, 20)
		toggle.pressed.connect(main._toggle_filter.bind(kind))
		filters.add_child(toggle)
		main._filter_buttons[kind] = toggle
	console_box.add_child(filters)
	console_pad.add_child(console_box)
	main._top.add_child(console_pad)
	main._layer.add_child(main._top)

	# The chat line, above the quick slots (view/chat.gd).
	main._chat_edit = main.Chat.make_input(main._chat_send, main._chat_close)
	main._chat_edit.position = Vector2(main.VIEW.position.x + 12.0, main.SCREEN.y - main.SLOT - 76.0)
	main._layer.add_child(main._chat_edit)

	main._friends = main.Friends.make(main)
	main._layer.add_child(main._friends["panel"])
	main._ptrade = main.PlayerTrade.make(main)
	main._layer.add_child(main._ptrade["panel"])

	# Quick slots along the bottom of the game view.
	main._hot_row = HBoxContainer.new()
	main._hot_row.add_theme_constant_override("separation", 4)
	main._hot_row.position = Vector2(main.VIEW.get_center().x - (Data.HOTBAR_SLOTS * (main.SLOT + 4.0) - 4.0) * 0.5, main.SCREEN.y - main.SLOT - 8.0)
	main._layer.add_child(main._hot_row)
	main._invite_line = main._make_label(Vector2(main.VIEW.get_center().x - 260.0, main.SCREEN.y - main.SLOT - 36.0))
	main._invite_line.custom_minimum_size = Vector2(520, 0)
	main._invite_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main._invite_line.add_theme_color_override("font_color", Color("9fd8ff"))
	main._invite_line.visible = false
	main._layer.add_child(main._invite_line)

	main._side = PanelContainer.new()
	main._side.theme = main._theme
	_frame_margins(main, main._side, 8.0, 8.0, 8.0, 8.0)
	main._side.position = Vector2(main.VIEW.size.x, 0)
	main._side.custom_minimum_size = Vector2(main.SIDE_W, main.SCREEN.y)
	var side_root := Control.new()
	main._side.add_child(side_root)
	main._layer.add_child(main._side)

	var tabs := HBoxContainer.new()
	tabs.position = Vector2(4, 70)
	for id in ["inventory", "spells"]:
		var tab := Button.new()
		tab.text = id.capitalize()
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(144, 28)
		tab.pressed.connect(main._show_tab.bind(id))
		tabs.add_child(tab)
		main._tab_buttons[id] = tab
	side_root.add_child(tabs)

	main._slot_box = _ui_box(main, "slot", 4.0, 3.0)
	if main._slot_box == null:
		var plain := StyleBoxFlat.new()
		plain.bg_color = Color(0.045, 0.04, 0.036)
		plain.border_color = Color(0.2, 0.17, 0.12)
		plain.set_border_width_all(1)
		main._slot_box = plain
	main._hot_box = _ui_box(main, "slot_hot", 6.0, 4.0)
	if main._hot_box == null:
		main._hot_box = main._slot_box
	main._slot_lit = _ui_box(main, "slot_lit", 14.0, 4.0, false, 8.0)
	main._lit_box = StyleBoxFlat.new()
	main._lit_box.bg_color = Color(0.24, 0.19, 0.09)
	main._lit_box.border_color = Color(1.0, 0.82, 0.3)
	main._lit_box.set_border_width_all(2)

	main._gear_row = HBoxContainer.new()
	main._gear_row.position = Vector2(4, 124)
	main._gear_row.add_theme_constant_override("separation", 4)
	side_root.add_child(main._gear_row)
	main._bag_grid = GridContainer.new()
	main._bag_grid.columns = 5
	main._bag_grid.position = Vector2(4, 204)
	main._bag_grid.add_theme_constant_override("h_separation", 4)
	main._bag_grid.add_theme_constant_override("v_separation", 4)
	side_root.add_child(main._bag_grid)
	main._spell_box = VBoxContainer.new()
	main._spell_box.position = Vector2(4, 106)
	main._spell_box.custom_minimum_size = Vector2(292, 0)
	main._spell_box.visible = false
	side_root.add_child(main._spell_box)
	main._panel_target = main._offer_box
	main._panel = main._side

	var menu := GridContainer.new()
	menu.columns = 3
	menu.position = Vector2(4, 524)
	menu.add_theme_constant_override("h_separation", 4)
	menu.add_theme_constant_override("v_separation", 4)
	for entry in [["Bestiary", "bestiary"], ["Character", "sheet"], ["Map", "map"], ["Sound", "sound"], ["New", "new_game"], ["Team", "team"]]:
		var item := Button.new()
		item.text = "%s  %s" % [entry[0], main.keys.text(entry[1])]
		item.set_meta("action", entry[1])
		item.set_meta("name", entry[0])
		main._key_buttons.append(item)
		item.focus_mode = Control.FOCUS_NONE
		item.custom_minimum_size = Vector2(94, 24)
		item.add_theme_font_size_override("font_size", 12)
		item.pressed.connect(main._press_action.bind(entry[1]))
		menu.add_child(item)
		if entry[1] == "sound":
			main._sound_button = item
		if entry[1] == "new_game":
			main._new_button = item
	main._apply_sound()
	side_root.add_child(menu)

	main._chrome = Overlay.new()
	main._chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main._chrome.painter = func(ci: Control) -> void:
		var since: int = main._prof_start()
		main._paint_chrome(ci)
		main._prof_add("_paint_chrome", since)
	main._layer.add_child(main._chrome)
	main._set_interface_visible(false)

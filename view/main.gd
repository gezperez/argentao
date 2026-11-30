extends Node2D
## Renderer, camera, input and HUD. Owns no game rules: it feeds intents into
## the simulation and draws whatever state the simulation holds.

const MapLoader = preload("res://sim/map_loader.gd")
const World = preload("res://sim/world.gd")
const Tiles = preload("res://sim/tiles.gd")
const Art = preload("res://view/art.gd")
const Combat = preload("res://sim/combat.gd")
const Data = preload("res://sim/data.gd")

const TILE := 32
## The world is drawn in 32-unit tiles and shown at this zoom, so the 64 pixel
## art appears at its native size.
const ZOOM := 2.0
const Overlay = preload("res://view/overlay.gd")
const DIR_NAMES := {Vector2i(0, 1): "d", Vector2i(0, -1): "u", Vector2i(-1, 0): "l", Vector2i(1, 0): "r"}
const WALK_CYCLE: Array[int] = [1, 0, 2, 0]
## How many texture variants each tile has (water uses them as animation frames).
const TILE_VARIANTS := {Tiles.GRASS: 3, Tiles.FLOOR: 3, Tiles.DIRT: 2, Tiles.WATER: 2}
const EVENT_SOUNDS := {
	"miss": "miss", "block": "gather", "shot": "miss", "heal": "heal", "level": "level", "death": "death",
	"gather": "gather", "spell": "spell", "travel": "travel",
}
const SAVE_PATH := "user://save.json"
## Where this run saves. The play-test robot points it at its own file.
var save_path := SAVE_PATH
const WORLD_SEED := 20261130
const MAX_LOG := 7
const PANEL_WIDTH := 264.0
const PANEL_TOP := 64.0
## Tallest a panel column may be before it scrolls.
const PANEL_MAX_HEIGHT := 640.0
const MAP_DIR := "res://maps/"
## The first map is where a new character starts and where the dead wake up.
const MAPS: Array[String] = ["overworld", "crypt"]

const TILE_NAMES := {
	Tiles.GRASS: "tile_grass", Tiles.DIRT: "tile_dirt", Tiles.WATER: "tile_water",
	Tiles.TREE: "tile_tree", Tiles.WALL: "tile_wall", Tiles.FLOOR: "tile_floor",
	Tiles.STAIRS: "tile_stairs", Tiles.ORE: "tile_ore",
}
const TILE_COLORS := {
	Tiles.GRASS: Color("4f8a3c"), Tiles.DIRT: Color("8a6f47"), Tiles.WATER: Color("2f6fb0"),
	Tiles.TREE: Color("4f8a3c"), Tiles.WALL: Color("6d6f78"), Tiles.FLOOR: Color("b9a37a"),
	Tiles.STAIRS: Color("2a2622"), Tiles.ORE: Color("4f8a3c"),
}

var world
var _art = Art.new()
var _acc := 0.0
var _camera: Camera2D
var _hud: Label
var _log_label: Label
var _log: Array[String] = []
var _floaters: Array = []
## Arrows and bolts in flight: {"from": Vector2, "to": Vector2, "ttl": float, "color": Color}.
var _shots: Array = []
var _font: Font
var _panel: PanelContainer
var _layer: CanvasLayer
var _overlay: Control
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _portrait: TextureRect
var _next_player := 0
var _creation: PanelContainer
## The character being built on the creation screen.
var _draft := {"name": "", "race": "human", "class": "warrior", "points": {}}
var _draft_summary: Label
var _draft_points: Dictionary = {}
var _draft_left: Label
var _panel_box: VBoxContainer
## The second column: what the merchant, vault or forge offers.
var _offer_box: VBoxContainer
var _panel_scroll: ScrollContainer
var _offer_scroll: ScrollContainer
## Where _panel_title and _panel_button currently add their rows.
var _panel_target: VBoxContainer
## Keyboard menu: when on, the direction keys move a highlight through the
## side panel instead of moving the character. Column 0 is what the merchant,
## vault or forge offers; column 1 is the character's gear and bag.
var _menu := false
var _menu_col := 1
var _menu_row := 0
var _col_buttons: Array = [[], []]
## The creature picked with T (or by clicking it); R shoots or casts at it.
var _target = null
var _panel_sig := ""
var _inv_open := true
## "" (just the bag), "shop" or "bank".
var _trade := ""


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	_font = ThemeDB.fallback_font
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	_camera.zoom = Vector2(ZOOM, ZOOM)
	for i in range(6):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -14.0
	add_child(_music)
	var tune = _art.sound("music")
	if tune is AudioStreamWAV:
		tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tune.loop_end = int(tune.get_length() * tune.mix_rate)
		_music.stream = tune
		_music.play()

	_layer = CanvasLayer.new()
	add_child(_layer)
	_overlay = Overlay.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.painter = _paint_overlay
	_layer.add_child(_overlay)
	_hud = _make_label(Vector2(12, 8))
	_layer.add_child(_hud)
	_log_label = _make_label(Vector2(12, 520))
	_layer.add_child(_log_label)
	# Two columns that each scroll, so a long shop list or a full bag can
	# never run off the bottom of the window.
	_panel = PanelContainer.new()
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(0.09, 0.09, 0.11, 0.94)
	backing.set_corner_radius_all(4)
	backing.set_content_margin_all(6)
	_panel.add_theme_stylebox_override("panel", backing)
	_layer.add_child(_panel)
	var columns := HBoxContainer.new()
	_panel.add_child(columns)
	_offer_scroll = _make_column()
	columns.add_child(_offer_scroll)
	_offer_box = _offer_scroll.get_child(0)
	_panel_scroll = _make_column()
	columns.add_child(_panel_scroll)
	_panel_box = _panel_scroll.get_child(0)
	_panel_target = _panel_box

	if FileAccess.file_exists(save_path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if typeof(data) == TYPE_DICTIONARY and typeof(data.get("player")) == TYPE_DICTIONARY:
			_start_world(str(data["player"].get("class_id", "wanderer")), str(data["player"].get("race_id", "human")))
			if world.load_state(data):
				_say("Save loaded.")
			return
	_show_creation()


## Loads every map from disk and starts a fresh world for the given character.
func _start_world(class_id: String, race_id: String = "human", char_name: String = "", points: Dictionary = {}) -> void:
	if not Data.CLASSES.has(class_id):
		class_id = "wanderer"
	if not Data.RACES.has(race_id):
		race_id = "human"
	var first = MapLoader.load_file(MAP_DIR + MAPS[0] + ".json")
	world = World.new(WORLD_SEED, first)
	world.spawn_player(first.spawn, class_id, race_id, char_name, points)
	world.populate()
	for i in range(1, MAPS.size()):
		world.add_zone(MapLoader.load_file(MAP_DIR + MAPS[i] + ".json"))
	_acc = 0.0
	_trade = ""
	_menu = false
	_target = null
	_panel_sig = ""
	_floaters.clear()
	_log.clear()
	_say("WASD/arrows move - Space attack - T target, R shoot or cast (or click) - H Mend - F gather")
	_say("1/2 potions - Tab bag menu - G pick up - E talk or trade - M music - F5 save - F9 new")


func _show_creation() -> void:
	world = null
	_hud.text = ""
	_log_label.text = ""
	_panel.visible = false
	_draft = {"name": "", "race": "human", "class": "warrior", "points": {}}
	_creation = PanelContainer.new()
	_creation.position = Vector2(170, 40)
	_creation.custom_minimum_size = Vector2(940, 0)
	var box := VBoxContainer.new()
	_creation.add_child(box)
	box.add_child(_heading("Create your character", 24))

	var name_row := HBoxContainer.new()
	name_row.add_child(_heading("Name", 16))
	var name_edit := LineEdit.new()
	name_edit.max_length = 16
	name_edit.placeholder_text = "leave empty to use the class name"
	name_edit.custom_minimum_size = Vector2(320, 0)
	name_edit.text_changed.connect(func(text): _draft["name"] = text)
	name_row.add_child(name_edit)
	box.add_child(name_row)

	box.add_child(_heading("Race", 16))
	box.add_child(_choice_row(Data.RACES, "race"))
	box.add_child(_heading("Class", 16))
	box.add_child(_choice_row(Data.CLASSES, "class"))

	_draft_left = _heading("", 16)
	box.add_child(_draft_left)
	var points_row := HBoxContainer.new()
	_draft_points = {}
	for skill in Data.CREATION_SKILLS:
		var minus := _small_button("-", _spend.bind(skill, -1))
		var value := Label.new()
		value.custom_minimum_size = Vector2(150, 0)
		_draft_points[skill] = value
		points_row.add_child(minus)
		points_row.add_child(value)
		points_row.add_child(_small_button("+", _spend.bind(skill, 1)))
	box.add_child(points_row)

	var preview := HBoxContainer.new()
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(128, 192)
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.add_child(_portrait)
	_draft_summary = Label.new()
	preview.add_child(_draft_summary)
	box.add_child(preview)
	var begin := Button.new()
	begin.text = "Begin"
	begin.focus_mode = Control.FOCUS_ALL
	begin.pressed.connect(_begin)
	box.add_child(begin)
	box.add_child(_heading("Keyboard: Tab and the arrow keys move, Enter or Space chooses.", 13))
	_layer.add_child(_creation)
	name_edit.grab_focus.call_deferred()
	_update_draft()
	queue_redraw()


func _heading(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("ffd98a"))
	label.add_theme_font_size_override("font_size", size)
	return label


func _small_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(28, 0)
	button.pressed.connect(action)
	return button


## A row of mutually exclusive buttons, one per entry of a data table.
func _choice_row(table: Dictionary, field: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var group := ButtonGroup.new()
	for id in table:
		var button := Button.new()
		button.text = table[id]["name"]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_ALL
		button.button_pressed = _draft[field] == id
		button.pressed.connect(_pick.bind(field, id))
		row.add_child(button)
	return row


func _pick(field: String, id: String) -> void:
	_draft[field] = id
	_update_draft()


func _spend(skill: String, amount: int) -> void:
	var points: Dictionary = _draft["points"]
	var spent := 0
	for key in points:
		spent += int(points[key])
	var now: int = int(points.get(skill, 0))
	if amount > 0 and spent >= Data.CREATION_POINTS:
		return
	points[skill] = maxi(0, now + amount)
	_update_draft()


## Builds the drafted character in a scratch world so the screen shows the
## real numbers the rules produce, not a copy of the formulas.
func _update_draft() -> void:
	var scratch = World.new(0, MapLoader.GameMap.new(3, 3))
	var p = scratch.spawn_player(Vector2i(1, 1), _draft["class"], _draft["race"], "", _draft["points"])
	var spent := 0
	for key in _draft["points"]:
		spent += int(_draft["points"][key])
	_draft_left.text = "Skill points left: %d" % (Data.CREATION_POINTS - spent)
	for skill in Data.CREATION_SKILLS:
		_draft_points[skill].text = " %s %d " % [Data.SKILL_LABELS[skill], int(p.skills[skill])]
	_portrait.texture = _art.texture("actor_%s_%s_d_0" % [_draft["class"], _draft["race"]])
	var race: Dictionary = Data.RACES[_draft["race"]]
	var cls: Dictionary = Data.CLASSES[_draft["class"]]
	var attrs: Array[String] = []
	for key in Data.ATTRIBUTES:
		attrs.append("%s %d" % [key.capitalize(), int(p.attrs[key])])
	var gear: Array[String] = []
	for slot in p.equipment:
		gear.append(Data.ITEMS[p.equipment[slot]]["name"])
	var spells: Array[String] = []
	for id in cls["spells"]:
		spells.append(Data.SPELLS[id]["name"])
	_draft_summary.text = "\n".join([
		"%s: %s" % [race["name"], race["about"]],
		"%s: %s" % [cls["name"], cls["about"]],
		"",
		"   ".join(attrs),
		"Health %d (+%d per level)   Mana %d (+%d per level)   Stamina %d" % [p.max_hp, p.hp_gain, p.max_mana, p.mana_gain, p.max_sta],
		"Damage %d-%d   Attack power %d   Evasion power %d" % [
			Combat.attack_min(p), Combat.attack_max(p), int(Combat.attack_power(p)), int(Combat.evasion_power(p)),
		],
		"Starts with: %s" % ", ".join(gear),
		"Spells: %s" % (", ".join(spells) if not spells.is_empty() else "none"),
	])


func _begin() -> void:
	_creation.queue_free()
	_creation = null
	_start_world(_draft["class"], _draft["race"], _draft["name"], _draft["points"])


## Which tile a click in the world means. A walking creature already stands
## on its next tile in the rules while its sprite is still sliding there, so
## a click is matched against where creatures are drawn, not only the grid:
## clicking a creature's sprite targets that creature wherever it "is".
func _target_tile(world_pos: Vector2) -> Vector2i:
	var best = null
	var best_d := INF
	for id in world.entities:
		var e = world.entities[id]
		if not e.alive or e == world.player:
			continue
		var origin: Vector2 = _visual_pos(e)
		var body := Rect2(origin + Vector2(-3, -TILE * 0.5), Vector2(TILE + 6, TILE * 1.5 + 3))
		if body.has_point(world_pos):
			var d: float = world_pos.distance_squared_to(origin + Vector2(TILE * 0.5, TILE * 0.25))
			if d < best_d:
				best_d = d
				best = e
	if best != null:
		return best.pos
	return Vector2i(floori(world_pos.x / TILE), floori(world_pos.y / TILE))


## The strongest attack spell this character can cast right now, or "".
func _attack_spell(p) -> String:
	var best := ""
	for id in Data.CLASSES[p.class_id]["spells"]:
		var spell: Dictionary = Data.SPELLS[id]
		if spell.has("range") and p.level >= int(spell.get("level", 1)):
			best = id
	return best


## Closing the window: silence everything first and give the audio thread a
## moment to let go of what it was playing, then quit.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_music.stop()
		for player in _players:
			player.stop()
		# Real time, whatever the game speed: the audio thread needs it.
		await get_tree().create_timer(0.3, true, false, true).timeout
		get_tree().quit()


func _make_column() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return scroll


func _make_label(at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	return label


func _process(delta: float) -> void:
	if world == null:
		return
	_acc += delta
	var dt: float = 1.0 / World.TICKS_PER_SECOND
	var steps := 0
	while _acc >= dt and steps < 5:
		_held_input()
		world.step()
		_acc -= dt
		steps += 1
	if steps == 5:
		_acc = 0.0
	_drain_events()
	for f in _floaters:
		f["ttl"] -= delta
		f["pos"] += Vector2(0, -28) * delta
	_floaters = _floaters.filter(func(f): return f["ttl"] > 0.0)
	for s in _shots:
		s["ttl"] -= delta
	_shots = _shots.filter(func(s): return s["ttl"] > 0.0)
	_camera.position = _visual_pos(world.player) + Vector2(TILE, TILE) * 0.5
	_update_hud()
	_refresh_panel()
	_overlay.queue_redraw()
	queue_redraw()


# --- input -----------------------------------------------------------------

func _held_input() -> void:
	var p = world.player
	if _menu:
		return
	var dir := Vector2i.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir = Vector2i(0, -1)
	elif Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir = Vector2i(0, 1)
	elif Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir = Vector2i(-1, 0)
	elif Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir = Vector2i(1, 0)
	if dir != Vector2i.ZERO:
		world.try_move(p, dir)
	if Input.is_physical_key_pressed(KEY_SPACE):
		world.try_attack(p)
	elif Input.is_physical_key_pressed(KEY_F):
		world.try_gather(p)


func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	var p = world.player
	if event is InputEventKey and event.pressed and _menu:
		_menu_key(event.physical_keycode)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var aimed: Vector2i = _target_tile(get_canvas_transform().affine_inverse() * event.position)
		_target = world.entity_at(aimed) if world.entity_at(aimed) != p else _target
		var spell: String = _attack_spell(p)
		if Combat.is_ranged(p):
			world.try_shoot(p, aimed)
		elif spell == "":
			_say("You know no attack spell.")
		else:
			world.try_cast(p, spell, aimed)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# Right click always casts, so a bow user who knows spells can still use them.
		var chosen: String = _attack_spell(p)
		if chosen != "":
			world.try_cast(p, chosen, _target_tile(get_canvas_transform().affine_inverse() * event.position))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: world.use_item(p, "red_potion")
			KEY_2: world.use_item(p, "blue_potion")
			KEY_H: world.try_cast(p, "mend", p.pos)
			KEY_I: _inv_open = not _inv_open
			KEY_TAB:
				_inv_open = true
				_open_menu(1)
			KEY_T: _cycle_target()
			KEY_R: _fire_at_target()
			KEY_E:
				var was: String = _trade
				if world.facing_vendor(p):
					_trade = "" if _trade == "shop" else "shop"
				elif world.facing_banker(p):
					_trade = "" if _trade == "bank" else "bank"
				elif world.facing_crafter(p) and not world.has_quest_for(p):
					_trade = "" if _trade == "forge" else "forge"
				elif not world.talk(p):
					_say("There is nobody to talk to here.")
				# Opening a shop, vault or forge hands the keys to its list.
				if _trade != "" and was == "":
					_open_menu(0)
			KEY_G:
				if not world.try_pickup(p):
					_say("There is nothing here to pick up.")
			KEY_F5: _save_game()
			KEY_M:
				_music.stream_paused = not _music.stream_paused
				_say("Music off." if _music.stream_paused else "Music on.")
			KEY_F9:
				if FileAccess.file_exists(save_path):
					DirAccess.remove_absolute(save_path)
				_show_creation()


# --- keyboard menu and targeting ---------------------------------------------

func _open_menu(column: int) -> void:
	_menu = true
	_menu_col = column
	_menu_row = 0
	_panel_sig = ""
	_say("Menu: arrows move, Enter chooses, Esc closes.")


func _close_menu() -> void:
	_menu = false
	_trade = ""
	_menu_highlight()


func _menu_key(code: int) -> void:
	match code:
		KEY_UP, KEY_W: _menu_row -= 1
		KEY_DOWN, KEY_S: _menu_row += 1
		KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
			if not _col_buttons[1 - _menu_col].is_empty():
				_menu_col = 1 - _menu_col
				_menu_row = 0
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			var list: Array = _col_buttons[_menu_col]
			if _menu_row >= 0 and _menu_row < list.size():
				list[_menu_row].pressed.emit()
		KEY_ESCAPE, KEY_TAB, KEY_E:
			_close_menu()
			return
	_menu_highlight()


## Keeps the highlight on a real row and paints it.
func _menu_highlight() -> void:
	if _menu and _col_buttons[_menu_col].is_empty():
		_menu_col = 1 - _menu_col
	var count: int = _col_buttons[_menu_col].size()
	if count > 0:
		_menu_row = posmod(_menu_row, count)
	for column in range(2):
		for i in range(_col_buttons[column].size()):
			var button: Button = _col_buttons[column][i]
			var chosen: bool = _menu and column == _menu_col and i == _menu_row
			button.modulate = Color(1.0, 0.86, 0.35) if chosen else Color.WHITE
			if chosen:
				(_offer_scroll if column == 0 else _panel_scroll).ensure_control_visible(button)


## The row the keyboard highlight is on, or null. Used by the play-test robot.
func menu_selection():
	if not _menu or _menu_row < 0 or _menu_row >= _col_buttons[_menu_col].size():
		return null
	return _col_buttons[_menu_col][_menu_row]


func _hostiles_in_reach() -> Array:
	var p = world.player
	var found: Array = []
	for id in world.entities:
		var e = world.entities[id]
		if e.alive and e.kind == "npc" and e.hostile and world.distance(e.pos, p.pos) <= 9:
			found.append(e)
	found.sort_custom(func(a, b): return world.distance(a.pos, p.pos) < world.distance(b.pos, p.pos))
	return found


func _target_valid() -> bool:
	return _target != null and _target.alive and world.entities.has(_target.id) and world.distance(_target.pos, world.player.pos) <= 9


## T picks the nearest creature, then the next nearest on each press.
func _cycle_target() -> void:
	var near: Array = _hostiles_in_reach()
	if near.is_empty():
		_target = null
		_say("Nothing to target nearby.")
		return
	var at: int = near.find(_target)
	_target = near[(at + 1) % near.size()] if _target_valid() else near[0]
	_say("Target: %s." % _target.display_name)


## R looses an arrow or the attack spell at the target, picking the nearest
## creature first if there is none.
func _fire_at_target() -> void:
	var p = world.player
	if not _target_valid():
		var near: Array = _hostiles_in_reach()
		_target = near[0] if not near.is_empty() else null
	if _target == null:
		_say("Nothing to target nearby.")
		return
	if Combat.is_ranged(p):
		world.try_shoot(p, _target.pos)
	elif _attack_spell(p) == "":
		_say("You know no attack spell.")
	else:
		world.try_cast(p, _attack_spell(p), _target.pos)


# --- events, HUD, persistence ----------------------------------------------

func _play(sound_name: String) -> void:
	var stream = _art.sound(sound_name)
	if stream == null:
		return
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = stream
	player.play()


func _drain_events() -> void:
	for ev in world.events:
		if ev["type"] == "hit":
			_play("hurt" if ev["on_player"] else "hit")
		elif EVENT_SOUNDS.has(ev["type"]):
			_play(EVENT_SOUNDS[ev["type"]])
		elif ev["type"] == "info" and str(ev.get("text", "")).begins_with("You pick up"):
			_play("pickup")
		var at: Vector2 = Vector2(ev.get("pos", Vector2i.ZERO)) * TILE + Vector2(TILE * 0.5, 0)
		match ev["type"]:
			"spell", "shot":
				var start: Vector2 = Vector2(ev["from"]) * TILE + Vector2(TILE, TILE) * 0.5
				var end: Vector2 = Vector2(ev["pos"]) * TILE + Vector2(TILE, TILE) * 0.5
				var tint: Color = Color("e8dcc0") if ev["type"] == "shot" else Color("9fd8ff")
				_shots.append({"from": start, "to": end, "ttl": 0.16, "color": tint})
			"hit":
				var col: Color = Color("ff5a4d") if ev["on_player"] else Color("ffe14d")
				_float(at, str(ev["amount"]), col)
			"miss":
				_float(at, "miss", Color("cfd3da"))
			"block":
				_float(at, "blocked", Color("9fc4ff"))
			"heal":
				_float(at, "+%d" % int(ev["amount"]), Color("6be07a"))
			"level":
				_float(at, "LEVEL UP", Color("ffd24d"))
				_say(ev["text"])
			"gather":
				_float(at, ev["text"], Color("9be07a"))
			"death", "info", "travel", "talk":
				_say(ev["text"])
	world.events.clear()


func _float(at: Vector2, text: String, col: Color) -> void:
	_floaters.append({"pos": at, "text": text, "color": col, "ttl": 0.9})


func _say(text: String) -> void:
	_log.append(text)
	while _log.size() > MAX_LOG:
		_log.pop_front()
	if _log_label != null:
		_log_label.text = "\n".join(_log)


func _update_hud() -> void:
	var p = world.player
	var zone: String = "Town (safe)" if world.map.is_safe(p.pos) else str(world.map.title).capitalize()
	_hud.text = "%s  %s %s  Lv %d   HP %d/%d   Mana %d/%d   Stamina %d/%d   XP %d/%d   Gold %d\n" % [
		p.display_name, Data.RACES[p.race_id]["name"], Data.CLASSES[p.class_id]["name"], p.level,
		p.hp, p.max_hp, p.mana, p.max_mana, p.sta, p.max_sta,
		p.xp, Combat.xp_for_level(p.level), p.gold,
	] + "Weapons %d  Tactics %d  Shields %d  Archery %d  Magic %d  Resist %d   Hit %d-%d  Armor %d-%d   %s" % [
		p.skills["melee"], p.skills["evasion"], int(p.skills.get("defense", 0)), int(p.skills.get("archery", 0)),
		p.skills["magic"], int(p.skills.get("resistance", 0)),
		Combat.attack_min(p), Combat.attack_max(p), Combat.body_defense(p).x, Combat.body_defense(p).y, zone,
	]
	_hud.text += "\nWoodcutting %d  Mining %d  Fishing %d  Smithing %d" % [
		int(p.skills.get("woodcutting", 0)), int(p.skills.get("mining", 0)),
		int(p.skills.get("fishing", 0)), int(p.skills.get("smithing", 0)),
	]
	for qid in p.quests:
		if p.quests[qid]["state"] == "active":
			var q: Dictionary = Data.QUESTS[qid]
			_hud.text += "\nQuest: %s %d/%d" % [q["name"], world.quest_progress(p, qid), int(q["count"])]
	if not p.alive:
		_hud.text += "\nYou are dead..."
	elif world.ground.has(p.pos):
		_hud.text += "\nThere is loot here - press G to pick it up."


## Rebuilds the side panel (bag, shop or bank), but only when its content changed.
func _refresh_panel() -> void:
	var p = world.player
	if _trade == "shop" and not world.facing_vendor(p):
		_trade = ""
	if _trade == "bank" and not world.facing_banker(p):
		_trade = ""
	if _trade == "forge" and not world.facing_crafter(p):
		_trade = ""
	if _target != null and not _target_valid():
		_target = null
	_panel.visible = _inv_open or _trade != ""
	var sig: String = "%s|%s|%s|%s|%d|%s|%d|%d" % [
		p.inventory, p.equipment, _inv_open, _trade, p.gold, p.bank, p.bank_gold, int(p.skills.get("smithing", 0)),
	]
	if sig == _panel_sig:
		return
	_panel_sig = sig
	_col_buttons = [[], []]
	for box in [_panel_box, _offer_box]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var bag_action: Callable = world.activate_item
	var bag_title := "Bag %d/%d - click to use" % [p.inventory.size(), Data.MAX_STACKS]
	_panel_target = _offer_box
	if _trade == "shop":
		_panel_title("Merchant - click to buy")
		for id in Data.SHOP:
			var item: Dictionary = Data.ITEMS[id]
			var bundle: int = int(item.get("bundle", 1))
			var label_text: String = item["name"] if bundle == 1 else "%s x%d" % [item["name"], bundle]
			_panel_button("%s   %dg" % [label_text, Combat.buy_price(p, id) * bundle], world.try_buy.bind(p, id), "item_" + id)
		bag_action = world.try_sell
		bag_title = "Your bag - click to sell"
	elif _trade == "bank":
		_panel_title("Vault - %d gold stored" % p.bank_gold)
		_panel_button("Deposit all gold (%d)" % p.gold, world.deposit_gold.bind(p, p.gold))
		_panel_button("Withdraw all gold", world.withdraw_gold.bind(p, p.bank_gold))
		_panel_title("Vault %d/%d - click to withdraw" % [p.bank.size(), Data.BANK_STACKS])
		for id in p.bank:
			_panel_button("%s x%d" % [Data.ITEMS[id]["name"], int(p.bank[id])], world.withdraw.bind(p, id), "item_" + id)
		bag_action = world.deposit
		bag_title = "Your bag - click to deposit"
	elif _trade == "forge":
		_panel_title("Forge - Smithing %d" % int(p.skills.get("smithing", 0)))
		for id in Data.RECIPES:
			var recipe: Dictionary = Data.RECIPES[id]
			var parts: Array[String] = []
			for need in recipe["needs"]:
				parts.append("%d %s" % [int(recipe["needs"][need]), Data.ITEMS[need]["name"].to_lower()])
			var made: int = int(recipe.get("makes", 1))
			var product: String = Data.ITEMS[id]["name"] if made == 1 else "%s x%d" % [Data.ITEMS[id]["name"], made]
			var line: String = "%s: %s" % [product, ", ".join(parts)]
			if int(recipe["skill"]) > 0:
				line += "  (skill %d)" % int(recipe["skill"])
			_panel_button(line, world.craft.bind(p, id), "item_" + id)
	# The right-hand column is always the character: gear, then the bag.
	_panel_target = _panel_box
	_panel_title("Equipment - click to remove")
	for slot in Data.SLOTS:
		var worn: String = p.equipment.get(slot, "")
		var label: String = Data.ITEMS[worn]["name"] if worn != "" else "-"
		_panel_button("%s: %s" % [slot.capitalize(), label], world.unequip.bind(p, slot), "item_" + worn)
	_panel_title(bag_title)
	for id in p.inventory:
		var item: Dictionary = Data.ITEMS[id]
		var text: String = "%s x%d" % [item["name"], int(p.inventory[id])]
		if _trade == "shop":
			text += "   +%dg" % Combat.sell_price(p, id) if not item.get("no_sell", false) else "   (not bought)"
		_panel_button(text, bag_action.bind(p, id), "item_" + id)
	# Size each column to its content, up to the cap, and pin the panel to
	# the right edge of the window.
	_offer_scroll.visible = _trade != ""
	var width := 0.0
	for scroll in [_offer_scroll, _panel_scroll]:
		if not scroll.visible:
			continue
		var box: VBoxContainer = scroll.get_child(0)
		var wanted: Vector2 = box.get_combined_minimum_size()
		var column_width: float = maxf(PANEL_WIDTH, wanted.x) + 14.0
		scroll.custom_minimum_size = Vector2(column_width, minf(wanted.y, PANEL_MAX_HEIGHT))
		width += column_width + 4.0
	_panel.reset_size()
	_panel.position = Vector2(get_viewport_rect().size.x - width - 16.0, PANEL_TOP)
	_menu_highlight()


func _panel_title(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", Color("ffd98a"))
	_panel_target.add_child(label)


func _panel_button(text: String, action: Callable, icon_name: String = "") -> void:
	var button := Button.new()
	button.text = text
	var icon = _art.texture(icon_name) if icon_name != "" else null
	if icon != null:
		button.icon = icon
		button.add_theme_constant_override("icon_max_width", 24)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	_col_buttons[0 if _panel_target == _offer_box else 1].append(button)
	_panel_target.add_child(button)


func _save_game() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		_say("Could not save.")
		return
	f.store_string(JSON.stringify(world.save_state()))
	f.close()
	_say("Game saved.")


# --- drawing ---------------------------------------------------------------

## Pixel position of an entity, interpolated between tiles while it walks.
func _visual_pos(e) -> Vector2:
	var t := 1.0
	if e.move_delay > 0:
		var elapsed: float = float(world.tick - e.moved_tick) + _acc * World.TICKS_PER_SECOND
		t = clampf(elapsed / float(e.move_delay), 0.0, 1.0)
	return Vector2(e.prev_pos).lerp(Vector2(e.pos), t) * TILE


func _draw() -> void:
	if world == null:
		return
	var half: Vector2 = get_viewport_rect().size * 0.5 / ZOOM
	var c: Vector2 = _camera.position
	var x0: int = floori((c.x - half.x) / TILE) - 1
	var x1: int = floori((c.x + half.x) / TILE) + 1
	var y0: int = floori((c.y - half.y) / TILE) - 1
	var y1: int = floori((c.y + half.y) / TILE) + 1

	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_draw_tile(Vector2i(x, y))

	for at in world.ground:
		if at.x >= x0 and at.x <= x1 and at.y >= y0 and at.y <= y1:
			_draw_loot(at, world.ground[at])

	var actors: Array = []
	for id in world.entities:
		var e = world.entities[id]
		if e.alive and e.pos.x >= x0 and e.pos.x <= x1 and e.pos.y >= y0 and e.pos.y <= y1:
			actors.append(e)
	actors.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for e in actors:
		_draw_actor(e)

	# Projectiles: a short streak travelling from the shooter to the target.
	for s in _shots:
		var t: float = 1.0 - s["ttl"] / 0.16
		var head: Vector2 = s["from"].lerp(s["to"], clampf(t + 0.25, 0.0, 1.0))
		draw_line(s["from"].lerp(s["to"], t), head, s["color"], 1.5)

	# Tree canopies are drawn last so actors walk behind them.
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if world.map.get_tile(Vector2i(x, y)) == Tiles.TREE and world.map.in_bounds(Vector2i(x, y)):
				_draw_canopy(Vector2i(x, y))



## World position -> position on screen, for the text overlay.
func _to_screen(world_pos: Vector2) -> Vector2:
	return (world_pos - _camera.position) * ZOOM + get_viewport_rect().size * 0.5


## Names, health bars and floating numbers, drawn unscaled so text stays sharp.
func _paint_overlay(ci: Control) -> void:
	if world == null:
		return
	var screen: Rect2 = Rect2(Vector2(-80, -80), get_viewport_rect().size + Vector2(160, 160))
	if _target_valid():
		var feet: Vector2 = _to_screen(_visual_pos(_target) + Vector2(TILE * 0.5, TILE * 0.9))
		ci.draw_arc(feet, 24.0, 0.0, TAU, 28, Color.BLACK, 5.0)
		ci.draw_arc(feet, 24.0, 0.0, TAU, 28, Color("ffd24d"), 2.5)
	for id in world.entities:
		var e = world.entities[id]
		if not e.alive:
			continue
		var top: Vector2 = _to_screen(_visual_pos(e) + Vector2(TILE * 0.5, -TILE * 0.5))
		if not screen.has_point(top):
			continue
		var name_col: Color = Color("ff9a8a") if e.hostile else (Color("ffffff") if e.kind == "player" else Color("bfe6ff"))
		ci.draw_string_outline(_font, top + Vector2(-70, -6), e.display_name, HORIZONTAL_ALIGNMENT_CENTER, 140, 13, 4, Color.BLACK)
		ci.draw_string(_font, top + Vector2(-70, -6), e.display_name, HORIZONTAL_ALIGNMENT_CENTER, 140, 13, name_col)
		if e.hp < e.max_hp:
			ci.draw_rect(Rect2(top + Vector2(-23, -2), Vector2(46, 6)), Color.BLACK)
			ci.draw_rect(Rect2(top + Vector2(-22, -1), Vector2(44.0 * e.hp / e.max_hp, 4)), Color("e0463c"))
	for f in _floaters:
		var at: Vector2 = _to_screen(f["pos"])
		ci.draw_string_outline(_font, at + Vector2(-60, 0), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 18, 5, Color.BLACK)
		ci.draw_string(_font, at + Vector2(-60, 0), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 18, f["color"])


func _draw_tile(p: Vector2i) -> void:
	var origin := Vector2(p) * TILE
	var rect := Rect2(origin, Vector2(TILE, TILE))
	if not world.map.in_bounds(p):
		draw_rect(rect, Color("16241a"))
		return
	var tile: int = world.map.get_tile(p)
	var tex = _tile_texture(tile, p)
	if tex != null:
		draw_texture_rect(tex, rect, false)
		return
	var shade: float = 1.0 - float(((p.x * 73856093) ^ (p.y * 19349663)) & 7) * 0.012
	var base: Color = TILE_COLORS[tile]
	draw_rect(rect, Color(base.r * shade, base.g * shade, base.b * shade))
	match tile:
		Tiles.WATER:
			draw_line(origin + Vector2(6, 11), origin + Vector2(16, 11), Color("6fa8dc"), 2.0)
			draw_line(origin + Vector2(15, 22), origin + Vector2(26, 22), Color("6fa8dc"), 2.0)
		Tiles.WALL:
			draw_rect(Rect2(origin, Vector2(TILE, 6)), Color("8d8f99"))
			draw_rect(Rect2(origin + Vector2(0, TILE - 4), Vector2(TILE, 4)), Color("4a4c54"))
			draw_line(origin + Vector2(16, 6), origin + Vector2(16, TILE - 4), Color("55575f"), 1.0)
		Tiles.FLOOR:
			draw_rect(rect, Color("9c8862"), false, 1.0)
		Tiles.TREE:
			draw_rect(Rect2(origin + Vector2(13, 14), Vector2(6, 16)), Color("5b3d24"))
		Tiles.ORE:
			draw_circle(origin + Vector2(16, 19), 12.0, Color("6f7078"))
			draw_circle(origin + Vector2(12, 15), 7.0, Color("8b8d96"))
			draw_circle(origin + Vector2(19, 21), 2.5, Color("c9772e"))
			draw_circle(origin + Vector2(11, 20), 2.0, Color("c9772e"))
			draw_circle(origin + Vector2(17, 13), 2.0, Color("c9772e"))
		Tiles.STAIRS:
			for i in range(4):
				var inset: float = 3.0 + i * 3.5
				draw_rect(Rect2(origin + Vector2(inset, inset), Vector2(TILE - inset * 2.0, TILE - inset * 2.0)), Color("6b6258").darkened(i * 0.22))


func _tile_texture(tile: int, p: Vector2i):
	var base: String = TILE_NAMES[tile]
	var count: int = TILE_VARIANTS.get(tile, 1)
	if count <= 1:
		return _art.texture(base)
	if tile == Tiles.WATER:
		return _art.texture("%s_%d" % [base, (world.tick / 12) % count])
	return _art.texture("%s_%d" % [base, absi((p.x * 73856093) ^ (p.y * 19349663)) % count])


func _draw_loot(at: Vector2i, pile: Dictionary) -> void:
	var origin := Vector2(at) * TILE
	var tex = _art.texture("loot")
	if tex != null:
		draw_texture_rect(tex, Rect2(origin, Vector2(TILE, TILE)), false)
		return
	if not pile["items"].is_empty():
		draw_circle(origin + Vector2(16, 20), 7.0, Color("7a5230"))
		draw_rect(Rect2(origin + Vector2(13, 10), Vector2(6, 5)), Color("5e3d22"))
	if int(pile["gold"]) > 0:
		draw_circle(origin + Vector2(10, 24), 3.5, Color("f2c230"))
		draw_circle(origin + Vector2(16, 26), 3.5, Color("ffd84d"))
		draw_circle(origin + Vector2(22, 24), 3.5, Color("f2c230"))


func _draw_canopy(p: Vector2i) -> void:
	var leaves = _art.texture("canopy")
	if leaves != null:
		draw_texture_rect(leaves, Rect2(Vector2(p) * TILE + Vector2(-8, -34), Vector2(48, 48)), false)
		return
	if _art.texture("tile_tree") != null:
		return
	var centre := Vector2(p) * TILE + Vector2(16, 8)
	draw_circle(centre, 15.0, Color("2c5e2a"))
	draw_circle(centre + Vector2(-4, -4), 9.0, Color("3d7a38"))


func _draw_actor(e) -> void:
	var origin: Vector2 = _visual_pos(e)
	var look: String = e.template
	var dir_name: String = DIR_NAMES.get(e.heading, "d")
	var frame := 0
	if e.move_delay > 0 and world.tick - e.moved_tick < e.move_delay:
		frame = WALK_CYCLE[(world.tick / 3) % WALK_CYCLE.size()]
	var rect := Rect2(origin + Vector2(0, -TILE * 0.5), Vector2(TILE, TILE * 1.5))
	var tex = null
	# What the player holds is drawn as separate layers over a bare body, so
	# the sprite always shows the weapon and shield actually equipped.
	var layers: Array = []
	if e.kind == "player":
		look = "%s_%s" % [e.class_id, e.race_id]
		var size_tag: String = "s" if e.race_id in ["dwarf", "halfling"] else "n"
		if e.equipment.has("weapon"):
			var kind: String = Data.ITEMS[e.equipment["weapon"]].get("look", "sword")
			layers.append(_art.texture("weapon_%s_%s_%s_%d" % [kind, size_tag, dir_name, frame]))
		if e.equipment.has("shield"):
			layers.append(_art.texture("shield_%s_%s_%d" % [size_tag, dir_name, frame]))
	tex = _art.texture("actor_%s_%s_%d" % [look, dir_name, frame])
	if tex == null and e.kind == "player":
		tex = _art.texture("actor_%s_%s_%d" % [e.class_id, dir_name, frame])
		layers.clear()
	if tex != null:
		if dir_name == "u":
			for layer in layers:
				if layer != null:
					draw_texture_rect(layer, rect, false)
		draw_texture_rect(tex, rect, false)
		if dir_name != "u":
			for layer in layers:
				if layer != null:
					draw_texture_rect(layer, rect, false)
	else:
		var body := Color(e.color)
		draw_rect(Rect2(origin + Vector2(8, 28), Vector2(16, 3)), Color(0, 0, 0, 0.3))
		draw_rect(Rect2(origin + Vector2(9, 10), Vector2(14, 18)), body)
		draw_rect(Rect2(origin + Vector2(9, 10), Vector2(14, 18)), body.darkened(0.45), false, 1.0)
		draw_circle(origin + Vector2(16, 5), 6.0, Color("e9c9a0") if e.template != "wolf" else body.lightened(0.2))
		var hand: Vector2 = origin + Vector2(16, 18)
		draw_line(hand, hand + Vector2(e.heading) * 13.0, Color("e8e8ee"), 2.0)
	# A short arc in front of anyone who has just swung.
	if e.attack_cd > World.ATTACK_DELAY - 4 and e.attack_cd <= World.ATTACK_DELAY:
		var centre: Vector2 = origin + Vector2(16, 12) + Vector2(e.heading) * 14.0
		var angle: float = Vector2(e.heading).angle()
		draw_arc(centre, 9.0, angle - 1.1, angle + 1.1, 10, Color(1, 1, 1, 0.85), 1.5)
